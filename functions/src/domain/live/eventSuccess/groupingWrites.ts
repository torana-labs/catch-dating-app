import {HttpsError} from "firebase-functions/v2/https";
import type {GroupingKind} from "./groupingInputs";
import {recheckGroupingFeatures, type GroupingFeatures,
  type MatchingPlan} from "./groupingPlan";
import {integerOr, nextRevision, nonNegativeInteger,
  staleLiveGuideError} from "./liveRevision";
import {persistentSpatialPlanFields} from "./spatialLayout";
import {requireDoc} from "../../../platform/callables/validation";

/** The most records one save may touch when guest answers must be rechecked. */
const MAX_CHECKED_WRITES = 400;

/** Twice the most guests an event can hold; each has one record per kind. */
const MAX_RECORDS = 2000;

interface SavedAssignment {
  organizerId: string;
  uid: string;
}

type LiveGroupingPlan = MatchingPlan &
  Parameters<typeof persistentSpatialPlanFields>[0] & {
    liveControlRevision?: unknown;
    assignmentDraftRevision?: unknown;
    publishedRotationRoundIndex?: unknown;
  };

interface GroupingSave<T extends SavedAssignment> {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  kind: GroupingKind;
  assignments: Map<string, T>;
  /** Left out for groups the host made by hand. */
  features?: GroupingFeatures;
}

/**
 * One kind of grouping's saved records for an event. Pass what comes back
 * through `wholeGrouping` wherever a missing record would do harm.
 */
export function groupingRecords(
  db: FirebaseFirestore.Firestore,
  collection: "eventSuccessAssignments" | "eventSuccessAssignmentDrafts",
  eventId: string,
  kind: GroupingKind
): FirebaseFirestore.Query {
  return db.collection(collection)
    .where("eventId", "==", eventId)
    .where("moduleId", "==", kind.moduleId)
    .limit(MAX_RECORDS + 1);
}

/** The records read, or a refusal when there were too many to read them all. */
export function wholeGrouping(
  snap: FirebaseFirestore.QuerySnapshot
): FirebaseFirestore.QueryDocumentSnapshot[] {
  if (snap.docs.length > MAX_RECORDS) {
    throw new HttpsError("failed-precondition",
      "This event has too many saved groups to change at once.");
  }
  return snap.docs;
}

/** Replaces the groups guests can see. */
export async function showGroupingNow<T extends SavedAssignment>(
  params: GroupingSave<T>
): Promise<void> {
  const {db, eventId, kind, assignments} = params;
  const shown = db.collection("eventSuccessAssignments");
  const existing =
    groupingRecords(db, "eventSuccessAssignments", eventId, kind);
  const features = checkedFeatures(params);
  if (features === undefined) {
    const batch = db.batch();
    for (const doc of wholeGrouping(await existing.get())) {
      if (!assignments.has(doc.id)) batch.delete(doc.ref);
    }
    for (const [id, assignment] of assignments) {
      batch.set(shown.doc(id), assignment);
    }
    await batch.commit();
    return;
  }
  await db.runTransaction(async (tx) => {
    const [planSnap, existingSnap] = await Promise.all([
      tx.get(db.collection("eventSuccessPlans").doc(eventId)),
      tx.get(existing.limit(MAX_CHECKED_WRITES + 1)),
    ]);
    const stale = requireCheckableSize(existingSnap, assignments);
    if (!planSnap.exists) {
      throw new HttpsError("aborted", "Assignment feature setup changed.");
    }
    await recheckGroupingFeatures({
      tx, db, features, plan: requireDoc<LiveGroupingPlan>(planSnap,
        "LiveGroupingPlan"),
    });
    for (const doc of stale) tx.delete(doc.ref);
    for (const [id, assignment] of assignments) {
      tx.set(shown.doc(id), assignment);
    }
  });
}

/** Replaces the draft only the event's hosts can see. */
export async function saveGroupingDraft<T extends SavedAssignment>(
  params: GroupingSave<T> & {
    expectedRevision: number;
    /** The next round, for groupings that are shown one round at a time. */
    round?: {published: number; target: number};
    now: FirebaseFirestore.FieldValue;
  }
): Promise<void> {
  const {db, eventId, kind, assignments, round, now} = params;
  const planRef = db.collection("eventSuccessPlans").doc(eventId);
  const drafts = db.collection("eventSuccessAssignmentDrafts");
  const existing =
    groupingRecords(db, "eventSuccessAssignmentDrafts", eventId, kind);
  const features = checkedFeatures(params);
  await db.runTransaction(async (tx) => {
    const [planSnap, existingSnap] = await Promise.all([
      tx.get(planRef),
      tx.get(features === undefined ? existing :
        existing.limit(MAX_CHECKED_WRITES + 1)),
    ]);
    const stale = features === undefined ?
      wholeGrouping(existingSnap)
        .filter((doc) => !assignments.has(doc.id)) :
      requireCheckableSize(existingSnap, assignments);
    if (!planSnap.exists) {
      throw new HttpsError("failed-precondition",
        "Event-success setup has not been saved.");
    }
    const plan = requireDoc<LiveGroupingPlan>(planSnap,
      "LiveGroupingPlan");
    if (features !== undefined) {
      await recheckGroupingFeatures({tx, db, plan, features});
    }
    const revision = nonNegativeInteger(plan.liveControlRevision);
    if (revision !== params.expectedRevision || (round !== undefined &&
        integerOr(plan.publishedRotationRoundIndex, -1) !== round.published)) {
      throw staleLiveGuideError();
    }
    // Only drafts made round by round are tied to a draft revision: late
    // arrivals and publishing use it to ignore an older round's drafts.
    const saved = nonNegativeInteger(plan.assignmentDraftRevision);
    const draftRevision = round === undefined ? saved : nextRevision(saved);
    for (const doc of stale) tx.delete(doc.ref);
    for (const [id, assignment] of assignments) {
      tx.set(drafts.doc(id), {
        eventId,
        organizerId: assignment.organizerId,
        uid: assignment.uid,
        moduleId: kind.moduleId,
        roundIndex: round?.target ?? 0,
        baseAssignmentRevision: draftRevision,
        assignment,
        ...(features === undefined ? {} : {assignmentFeatureGuard: {
          revision: features.revision,
          configHash: features.configHash,
          snapshots: features.snapshots.filter((snapshot) =>
            snapshot.uid === assignment.uid),
        }}),
        createdAt: now,
        updatedAt: now,
      });
    }
    tx.update(planRef, {
      ...(round === undefined ? {} : {
        ...persistentSpatialPlanFields(plan),
        assignmentDraftRevision: draftRevision,
      }),
      liveControlRevision: nextRevision(revision),
      updatedAt: now,
    });
  });
}

/** The answers to recheck while saving, when the groups used any. */
function checkedFeatures(
  params: GroupingSave<SavedAssignment>
): GroupingFeatures | undefined {
  const {features} = params;
  if (!features?.rules.length) return undefined;
  if (params.assignments.size > MAX_CHECKED_WRITES || !features.configHash) {
    throw tooManyToCheck();
  }
  return features;
}

/** The records to remove, once the whole save is known to be small enough. */
function requireCheckableSize(
  existing: FirebaseFirestore.QuerySnapshot,
  assignments: Map<string, SavedAssignment>
): FirebaseFirestore.QueryDocumentSnapshot[] {
  const stale = existing.docs.filter((doc) => !assignments.has(doc.id));
  if (existing.size > MAX_CHECKED_WRITES ||
      stale.length + assignments.size > MAX_CHECKED_WRITES) {
    throw tooManyToCheck();
  }
  return stale;
}

function tooManyToCheck(): HttpsError {
  return new HttpsError("failed-precondition",
    "This event has too many guests for structured matching.");
}
