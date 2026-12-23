import {FieldPath, Timestamp} from "firebase-admin/firestore";
import {OAuthError, type OAuthDeps, type OAuthDoor} from "./oauth";

// What each connected agent did, shared by every agent door (README.md,
// Activity). One entry per call: which tool, how many people it covered and
// how it ended, never the input or the answer. Entries are kept a year; a
// connection's screen shows its last 30 days.

export const AGENT_ACTIVITY = "agentDoorActivity";
const KEEP_MS = 365 * 24 * 60 * 60 * 1000;
const SHOWN_MS = 30 * 24 * 60 * 60 * 1000;
const PAGE = 25;

/** How a call ended. The last four are about something a person approves. */
export type ActivityOutcome = "done" | "previewed" | "saved" | "refused" |
  "failed" | "asked" | "approved" | "declined";

export interface ActivityEntry {
  connectionId: string;
  /** Null for a staff member's agent, which acts across organizers. */
  organizerId: string | null;
  memberUid: string;
  /** The catalog id, such as people.search or message.event-update. */
  action: string;
  scope: string;
  outcome: ActivityOutcome;
  /** People whose records the answer held. */
  people: number;
  /** Export files made. */
  files: number;
}

export async function recordDoorActivity(deps: OAuthDeps, door: OAuthDoor,
  entry: ActivityEntry): Promise<void> {
  const now = deps.now();
  const ref = deps.db.collection(AGENT_ACTIVITY).doc();
  await ref.create({schemaVersion: 1,
    classification: door.classification, activityId: ref.id,
    ...entry, at: Timestamp.fromDate(now),
    expiresAt: Timestamp.fromMillis(now.getTime() + KEEP_MS)});
}

export interface ActivityPage {
  entries: Array<{activityId: string; action: string;
    outcome: ActivityOutcome; people: number; files: number; at: string}>;
  nextCursor: string | null;
}

function decodeCursor(value: string | undefined):
  {millis: number; id: string} | null {
  if (value === undefined) return null;
  const parts = /^(\d{1,16})_([A-Za-z0-9_-]{1,120})$/u.exec(value);
  if (!parts) {
    throw new OAuthError(400, "invalid_request", "Start from the first page.");
  }
  return {millis: Number(parts[1]), id: parts[2]};
}

/** One connection's last 30 days. The door checks who is asking. */
export async function activityPage(deps: OAuthDeps, input: {
  connectionId: string; cursor?: string}): Promise<ActivityPage> {
  const cursor = decodeCursor(input.cursor);
  /* firestore-index: agentDoorActivity (
    connectionId:ASCENDING, at:DESCENDING, __name__:DESCENDING) */
  const recent = deps.db.collection(AGENT_ACTIVITY)
    .where("connectionId", "==", input.connectionId)
    .where("at", ">", Timestamp.fromMillis(deps.now().getTime() - SHOWN_MS))
    .orderBy("at", "desc").orderBy(FieldPath.documentId(), "desc");
  const from = cursor ?
    recent.startAfter(Timestamp.fromMillis(cursor.millis), cursor.id) : recent;
  const found = await from.limit(PAGE + 1).get();
  const page = found.docs.slice(0, PAGE);
  const last = page.at(-1);
  const millis = (doc: FirebaseFirestore.QueryDocumentSnapshot) =>
    (doc.data().at as Timestamp).toMillis();
  return {
    entries: page.map((doc) => {
      const data = doc.data();
      return {activityId: doc.id, action: String(data.action),
        outcome: data.outcome as ActivityOutcome,
        people: Number(data.people), files: Number(data.files),
        at: new Date(millis(doc)).toISOString()};
    }),
    nextCursor: found.docs.length > PAGE && last ?
      `${millis(last)}_${last.id}` : null};
}
