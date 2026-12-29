import {Timestamp} from "firebase-admin/firestore";
import type {AssignmentFeatureRule} from "./assignmentFeatureScoring";
import type {TypedAnswerGroup} from "./typedAnswerGroups";

// What the organizer said typed answers mean, kept apart from the event's
// plan: guests can read the plan, and these are other guests' words. No
// client reads this record; the preview hands it to hosts who may read
// guests' answers.

const COLLECTION = "eventTypedAnswerSortings";
/** Groups are made before the event, so its answers aren't needed for long. */
const KEEP_AFTER_EVENT_MS = 90 * 24 * 60 * 60 * 1000;

/** One rule's typed answers, sorted. */
export interface TypedAnswerSorting {
  featureId: string;
  groups: TypedAnswerGroup[];
}

type Read = (ref: FirebaseFirestore.DocumentReference) =>
  Promise<FirebaseFirestore.DocumentSnapshot>;

/** The event's sorted answers; pass a transaction's read to join it. */
export async function loadTypedAnswerSortings(
  db: FirebaseFirestore.Firestore, eventId: string,
  read: Read = (ref) => ref.get()
): Promise<TypedAnswerSorting[]> {
  const data = (await read(db.collection(COLLECTION).doc(eventId))).data();
  return (data?.sortings ?? []) as TypedAnswerSorting[];
}

/** Rules as the engine needs them: each new group is one more choice. */
export function withTypedAnswerSortings(
  rules: AssignmentFeatureRule[], sortings: readonly TypedAnswerSorting[]
): AssignmentFeatureRule[] {
  const groupsOf = new Map(sortings.map((item) =>
    [item.featureId, item.groups]));
  return rules.map((rule) => {
    const groups = groupsOf.get(rule.featureId) ?? [];
    return groups.length === 0 || rule.kind !== "category" ? rule : {...rule,
      typedAnswerGroups: groups, optionIds: [...new Set([
        ...rule.optionIds ?? [], ...groups.map((group) => group.groupId)])]};
  });
}

/** Only what these rules can use, in their order, so two can be compared. */
export function sortingsFor(
  rules: AssignmentFeatureRule[], sortings: readonly TypedAnswerSorting[]
): TypedAnswerSorting[] {
  return rules.flatMap((rule) => {
    const groups = sortings.find((item) =>
      item.featureId === rule.featureId)?.groups ?? [];
    return groups.length > 0 && rule.kind === "category" ?
      [{featureId: rule.featureId, groups: groups.map(
        ({groupId, label, answers}) => ({groupId, label, answers}))}] : [];
  });
}

/** Saves the event's sorted answers, or removes the record when none are. */
export function writeTypedAnswerSortings(
  tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore,
  params: {eventId: string; organizerId: string;
    sortings: TypedAnswerSorting[]; eventEndMillis: number;
    now: FirebaseFirestore.Timestamp}
): void {
  const {eventId, organizerId, sortings, eventEndMillis, now} = params;
  const ref = db.collection(COLLECTION).doc(eventId);
  if (sortings.length === 0) {
    tx.delete(ref);
    return;
  }
  tx.set(ref, {eventId, organizerId, sortings, updatedAt: now,
    expiresAt: Timestamp.fromMillis(eventEndMillis + KEEP_AFTER_EVENT_MS)});
}
