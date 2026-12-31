import {inboxItemId} from "../inbox/model";
import type {TestRecordSet} from "../../../platform/records/testRecords";

const inPages = 30;
const perPage = 200;

/**
 * The inbox items that belong to a marked test: those marked themselves,
 * enquiries and walkthroughs from a marked phone, a marked account's access
 * application, and claims and imported events of a marked organizer.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {TestRecordSet} tests The marks.
 * @return {Promise<Set<string>>} Inbox item ids.
 */
export async function testInboxItemIds(db: FirebaseFirestore.Firestore,
  tests: TestRecordSet): Promise<Set<string>> {
  const ids = new Set(tests.inboxItemIds);
  for (const uid of tests.uids) ids.add(inboxItemId("accessApplication", uid));
  const phones = [...tests.phones];
  const organizerIds = [...tests.organizerIds];
  await Promise.all([
    collect(db, ids, "salesInboundIntents", "phone", phones, (id) =>
      inboxItemId("salesInboundIntent", id)),
    collect(db, ids, "walkthroughBookings", "phone", phones, (id) =>
      inboxItemId("walkthroughBooking", id)),
    collect(db, ids, "organizerClaimRequests", "organizerId", organizerIds,
      (id) => inboxItemId("organizerClaimRequest", id)),
    collect(db, ids, "externalEvents", "canonicalHostId", organizerIds,
      (id) => inboxItemId("externalEvent", id)),
  ]);
  return ids;
}

async function collect(db: FirebaseFirestore.Firestore, into: Set<string>,
  collection: string, field: string, values: string[],
  itemId: (id: string) => string): Promise<void> {
  for (let index = 0; index < values.length; index += inPages) {
    const snapshot = await db.collection(collection)
      .where(field, "in", values.slice(index, index + inPages))
      .limit(perPage).get();
    for (const doc of snapshot.docs) into.add(itemId(doc.id));
  }
}
