import {FieldPath} from "firebase-admin/firestore";
import type {PrepareNewEventPlan} from "./newEventPlan";
import {publishedRuntimeAccessPatch} from "./runtimeAccess";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";
import {validateOrganizerDocument} from
  "../../platform/generated/validators/organizerDocument";

export interface EventPlanBackfillRow {
  eventId: string;
  plan: boolean;
  page: boolean;
  error?: string;
}

/** Every published event's id, read a page at a time. */
async function* publishedEventIds(db: FirebaseFirestore.Firestore) {
  let cursor: FirebaseFirestore.QueryDocumentSnapshot | undefined;
  for (;;) {
    let query = db.collection("events")
      .where("publicationState", "==", "published")
      .orderBy(FieldPath.documentId()).limit(200);
    if (cursor) query = query.startAfter(cursor);
    const page = await query.get();
    for (const doc of page.docs) yield doc.id;
    if (page.docs.length < 200) return;
    cursor = page.docs[page.docs.length - 1];
  }
}

/**
 * Gives upcoming events published before publishing made the live plan what
 * a first publish gives now: the plan, and the guest event-day page. Each
 * event is read again in its own transaction, so a rerun changes nothing.
 * @param {object} params Firestore, the plan builder, the clock and whether
 * to write.
 * @return {Promise<object[]>} What each event was missing.
 */
export async function backfillPublishedEventPlans(params: {
  db: FirebaseFirestore.Firestore;
  prepareNewPlan: PrepareNewEventPlan;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  nowMillis: number;
  apply: boolean;
}): Promise<EventPlanBackfillRow[]> {
  const {db, prepareNewPlan, serverTimestamp, nowMillis, apply} = params;
  const rows: EventPlanBackfillRow[] = [];
  for await (const eventId of publishedEventIds(db)) {
    try {
      const row = await db.runTransaction(async (tx) => {
        const ref = db.collection("events").doc(eventId);
        const event = readRecordIfAny((await tx.get(ref)),
          validateEventDocument);
        if (!event || event.publicationState !== "published" ||
            event.status !== "active" || !event.organizerId ||
            (event.endTime ?? event.startTime).toMillis() <= nowMillis) {
          return null;
        }
        const organizer = readRecordIfAny((await tx.get(db.collection("organizers")
          .doc(event.organizerId))),
        validateOrganizerDocument);
        const plan = await prepareNewPlan({db, tx,
          savedGuide: {hostDefaults: organizer?.hostDefaults}, eventId, event,
          organizerId: event.organizerId, serverTimestamp});
        const page = publishedRuntimeAccessPatch(event);
        const missing = {eventId, plan: plan?.exists === false,
          page: page.runtimeAccess !== undefined};
        if (!missing.plan && !missing.page) return null;
        if (apply) {
          if (missing.plan) plan!.create();
          if (missing.page) tx.update(ref, page);
        }
        return missing;
      });
      if (row) rows.push(row);
    } catch (error) {
      rows.push({eventId, plan: false, page: false,
        error: error instanceof Error ? error.message : String(error)});
    }
  }
  return rows;
}
