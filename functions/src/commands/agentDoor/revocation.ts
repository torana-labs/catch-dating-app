import {AGENT_OAUTH_DOOR} from "./door";
import {organizerPageOff} from "../../organizers/pageStatus";
import {defineProjections} from "../../platform/dispatch/runtime";
import {isOrganizerManager} from "../../shared/organizerHosts";
import type {OrganizerDocument} from
  "../../shared/generated/firestoreAdminTypes";

// Ends agents' connections when the person behind them can't use the
// organizer any more: they left its team, or it was suspended or deleted. The
// door already refuses those calls at once (access.ts); this kills the tokens
// too, so rejoining the team or lifting a suspension never revives an agent.
// It runs from the organizers dispatcher and reads the organizer again, so a
// retry or a replay ends the same way.

const PAGE = 300;

export async function revokeStrandedAgents(db: FirebaseFirestore.Firestore,
  organizerId: string): Promise<number> {
  const organizerRef = db.collection("organizers").doc(organizerId);
  const live = db.collection(AGENT_OAUTH_DOOR.collections.grants)
    .where("organizerId", "==", organizerId).where("revoked", "==", false);
  let after: FirebaseFirestore.QueryDocumentSnapshot | null = null;
  let revoked = 0;
  for (;;) {
    const page: FirebaseFirestore.Query =
      after ? live.startAfter(after) : live;
    const step: {docs: FirebaseFirestore.QueryDocumentSnapshot[];
      revoked: number} = await db.runTransaction(async (tx) => {
        const organizer = (await tx.get(organizerRef)).data() as
        OrganizerDocument | undefined;
        const {docs} = await tx.get(page.limit(PAGE));
        const off = !organizer || organizerPageOff(organizer);
        const stranded = docs.filter((doc) => off ||
        !isOrganizerManager(organizer as OrganizerDocument,
          String(doc.data().memberUid)));
        for (const doc of stranded) tx.update(doc.ref, {revoked: true});
        return {docs, revoked: stranded.length};
      });
    revoked += step.revoked;
    if (step.docs.length < PAGE) return revoked;
    after = step.docs.at(-1) ?? null;
  }
}

const managers = (organizer: FirebaseFirestore.DocumentData | undefined) =>
  new Set([organizer?.hostUserId, organizer?.ownerUserId,
    ...(Array.isArray(organizer?.hostUserIds) ? organizer.hostUserIds : [])]
    .filter((uid): uid is string => typeof uid === "string" && uid !== ""));

/** Whether a write to an organizer may have stranded an agent. */
export function strandsAgents(
  before: FirebaseFirestore.DocumentData | undefined,
  after: FirebaseFirestore.DocumentData | undefined): boolean {
  if (!before) return false;
  if (!after || (organizerPageOff(after) && !organizerPageOff(before))) {
    return true;
  }
  const still = managers(after);
  return [...managers(before)].some((uid) => !still.has(uid));
}

export const agentConnectionOrganizerProjections = defineProjections(
  "organizers", [{
    id: "agentConnectionsOfFormerManagers", kind: "projection",
    when: (change) => strandsAgents(change.before, change.after),
    run: async (change, ctx) => {
      await revokeStrandedAgents(ctx.db, change.documentId);
    },
  }]);
