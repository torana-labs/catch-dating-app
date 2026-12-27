import {Timestamp} from "firebase-admin/firestore";
import {AGENT_OAUTH_DOOR} from "./door";
import {organizerPageOff} from "../../../../domain/organizers/pageStatus";
import {defineProjections} from "../../../../platform/dispatch/runtime";

// Ends agents' connections when the person behind them can't use the
// organizer any more: they left its team, or it was suspended or deleted. The
// door already refuses those calls at once (access.ts); this kills the tokens
// too, so rejoining the team or lifting a suspension never revives an agent.
// It runs from the organizers dispatcher and goes by the change itself, not
// by the organizer as it is now: they may have rejoined before it ran. An
// agent connected after the change is left alone, so a retry or a replay ends
// the same way.

const PAGE = 300;

/** Whose agents a change to an organizer strands: everyone's, or some. */
export type Stranded = "everyone" | ReadonlySet<string>;

const managers = (organizer: FirebaseFirestore.DocumentData | undefined) =>
  new Set([organizer?.hostUserId, organizer?.ownerUserId,
    ...(Array.isArray(organizer?.hostUserIds) ? organizer.hostUserIds : [])]
    .filter((uid): uid is string => typeof uid === "string" && uid !== ""));

export function strandedAgents(
  before: FirebaseFirestore.DocumentData | undefined,
  after: FirebaseFirestore.DocumentData | undefined): Stranded | null {
  if (!before) return null;
  if (!after || (organizerPageOff(after) && !organizerPageOff(before))) {
    return "everyone";
  }
  const still = managers(after);
  const left = [...managers(before)].filter((uid) => !still.has(uid));
  return left.length > 0 ? new Set(left) : null;
}

/** One pass over the organizer's live tokens; how many it revoked. */
async function revokePass(db: FirebaseFirestore.Firestore,
  organizerId: string, strands: (grant: FirebaseFirestore.DocumentData) =>
    boolean): Promise<number> {
  const live = db.collection(AGENT_OAUTH_DOOR.collections.grants)
    .where("organizerId", "==", organizerId).where("revoked", "==", false);
  let after: FirebaseFirestore.QueryDocumentSnapshot | null = null;
  let revoked = 0;
  for (;;) {
    const page: FirebaseFirestore.Query =
      after ? live.startAfter(after) : live;
    const {docs} = await page.limit(PAGE).get();
    const stranded = docs.filter((doc) => strands(doc.data()));
    if (stranded.length > 0) {
      const batch = db.batch();
      for (const doc of stranded) batch.update(doc.ref, {revoked: true});
      await batch.commit();
    }
    revoked += stranded.length;
    if (docs.length < PAGE) return revoked;
    after = docs.at(-1) ?? null;
  }
}

export async function revokeStrandedAgents(db: FirebaseFirestore.Firestore,
  organizerId: string, stranded: Stranded, changedAt: Date): Promise<number> {
  const strands = (grant: FirebaseFirestore.DocumentData) =>
    (stranded === "everyone" || stranded.has(String(grant.memberUid))) &&
    !(grant.connectedAt instanceof Timestamp &&
      grant.connectedAt.toMillis() > changedAt.getTime());
  let revoked = 0;
  // An agent may swap its tokens during a pass, so go on until one is clean.
  for (;;) {
    const pass = await revokePass(db, organizerId, strands);
    if (pass === 0) return revoked;
    revoked += pass;
  }
}

export const agentConnectionOrganizerProjections = defineProjections(
  "organizers", [{
    id: "agentConnectionsOfFormerManagers", kind: "projection",
    when: (change) => strandedAgents(change.before, change.after) !== null,
    run: async (change, ctx) => {
      const stranded = strandedAgents(change.before, change.after);
      if (!stranded) return;
      await revokeStrandedAgents(ctx.db, change.documentId, stranded,
        ctx.eventTime);
    },
  }]);
