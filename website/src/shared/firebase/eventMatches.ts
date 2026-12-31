import type {GetEventScreenCallablePayload} from "../../../../functions/src/platform/generated/getEventScreenCallablePayload";
import type {GetEventScreenCallableResponse} from "../../../../functions/src/platform/generated/getEventScreenCallableResponse";
import type {ReportEventContestResultCallablePayload} from "../../../../functions/src/platform/generated/reportEventContestResultCallablePayload";
import type {SaveEventContestMarkCallablePayload} from "../../../../functions/src/platform/generated/saveEventContestMarkCallablePayload";
import {claimFirebaseConfigured} from "./firebaseConfig";
import {getSignedInFirestore, invokeWebsiteCallable, isRecord} from "./runtime";

/**
 * An event's matches or stage turns: the guest's and judge's live reads, what
 * they send back, and the big screen's read through its private link.
 */
export type EventScreen = GetEventScreenCallableResponse;
export type EventBoard = NonNullable<EventScreen["board"]>;
/** The board as saved, which also says whether the judges' marks are out. */
export type EventBoardRecord = EventBoard & {revealedAt: unknown};
export type EventContestReport = ReportEventContestResultCallablePayload;
export type EventContestMarkInput = SaveEventContestMarkCallablePayload;
/** One judge's saved marks, by entry. */
export type EventContestMarks = Readonly<Record<string, {mark: number; note: string | null}>>;

async function signedInFirestore() {
  const [firestore, sdk] = await Promise.all([getSignedInFirestore(), import("firebase/firestore")]);
  if (!firestore) throw new Error("Event matches are not configured for this build.");
  return {firestore, ...sdk};
}

/** The event's matches or stage turns; null until the host has made them. Guests are refused until the host shows them. */
export async function watchEventBoard(
  eventId: string,
  onValue: (board: EventBoardRecord | null) => void,
  onError: (error: Error) => void
): Promise<() => void> {
  const {firestore, doc, onSnapshot} = await signedInFirestore();
  return onSnapshot(doc(firestore, "eventContests", eventId),
    (snapshot) => onValue((snapshot.data() as EventBoardRecord | undefined) ?? null), onError);
}

/** How the host set the event to move on, or null when the guest may not see the plan. */
export async function watchEventProgressionKind(
  eventId: string,
  onValue: (kind: EventBoard["progression"]["kind"] | null) => void,
  onError: (error: Error) => void
): Promise<() => void> {
  const {firestore, doc, onSnapshot} = await signedInFirestore();
  return onSnapshot(doc(firestore, "eventSuccessPlans", eventId), (snapshot) => {
    const progression: unknown = snapshot.data()?.progression;
    onValue(isRecord(progression) ? progression.kind as EventBoard["progression"]["kind"] : null);
  }, onError);
}

/** The marks this judge has given at this event. Rules refuse everyone else's. */
export async function watchOwnEventMarks(
  eventId: string,
  uid: string,
  onValue: (marks: EventContestMarks) => void,
  onError: (error: Error) => void
): Promise<() => void> {
  const {firestore, collection, onSnapshot, query, where} = await signedInFirestore();
  return onSnapshot(query(collection(firestore, "eventContestMarks"),
    where("eventId", "==", eventId), where("scorerUid", "==", uid)), (snapshot) =>
    onValue(Object.fromEntries(snapshot.docs.map((row) => {
      const {entryId, mark, note} = row.data() as {entryId: string; mark: number; note: string | null};
      return [entryId, {mark, note}];
    }))), onError);
}

export function reportEventContestResult(payload: EventContestReport): Promise<unknown> {
  return invokeWebsiteCallable("reportEventContestResult", payload, claimFirebaseConfigured, "Event matches");
}

export function saveEventContestMark(payload: EventContestMarkInput): Promise<unknown> {
  return invokeWebsiteCallable("saveEventContestMark", payload, claimFirebaseConfigured, "Event matches");
}

export function getEventScreen(payload: GetEventScreenCallablePayload): Promise<EventScreen> {
  return invokeWebsiteCallable("getEventScreen", payload, claimFirebaseConfigured, "Event matches", "public");
}
