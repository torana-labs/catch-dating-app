import type {
  OrganizerAudienceSummaryDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {readListed, readRecord} from
  "../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../platform/generated/validators/eventAttendeeDocument";
import {validateOrganizerAudienceSummaryDocument} from
  "../../platform/generated/validators/organizerAudienceSummaryDocument";
import {validateOrganizerContactEventEdgeDocument} from
  "../../platform/generated/validators/organizerContactEventEdgeDocument";

export type OrganizerAudienceSourceCoverage =
  OrganizerAudienceSummaryDocument["sourceCoverage"];

/**
 * Missing projection state is complete only when there is no canonical roster
 * history to migrate. This keeps new and manual-only organizers out of a
 * permanent migration warning without hiding genuinely unprojected history.
 */
export function effectiveOrganizerAudienceCoverage(
  storedCoverage: OrganizerAudienceSourceCoverage | null | undefined,
  hasCanonicalAttendeeHistory: boolean,
): OrganizerAudienceSourceCoverage {
  if (storedCoverage === "exact") return "exact";
  return hasCanonicalAttendeeHistory ? "partial" : "exact";
}

/** Resolves coverage with the smallest possible canonical-history read. */
export async function resolveOrganizerAudienceCoverage(params: {
  db: FirebaseFirestore.Firestore;
  organizerId: string;
  storedCoverage: OrganizerAudienceSourceCoverage | null | undefined;
}): Promise<OrganizerAudienceSourceCoverage> {
  if (params.storedCoverage === "exact") return "exact";
  const attendeeSnap = await params.db.collection("eventAttendees")
    .where("organizerId", "==", params.organizerId)
    .limit(1)
    .get();
  return effectiveOrganizerAudienceCoverage(
    params.storedCoverage,
    attendeeSnap.size > 0,
  );
}

const filedCheckPageSize = 250;

/**
 * Whether every guest of the organizer has been filed under a contact, at the
 * guest's current version. The two counts rule out most incomplete audiences
 * without reading the guests.
 */
async function everyGuestIsFiled(db: FirebaseFirestore.Firestore,
  organizerId: string): Promise<boolean> {
  const guests = db.collection("eventAttendees")
    .where("organizerId", "==", organizerId);
  const edges = db.collection("organizerContactEventEdges");
  const [guestCount, edgeCount] = await Promise.all([
    guests.count().get(),
    edges.where("organizerId", "==", organizerId).count().get(),
  ]);
  if (edgeCount.data().count < guestCount.data().count) return false;
  let page = guests.orderBy("__name__").limit(filedCheckPageSize);
  for (;;) {
    const {docs} = await page.get();
    if (docs.length === 0) return true;
    const filed = await db.getAll(...docs.map((doc) => edges.doc(doc.id)));
    for (const [index, doc] of docs.entries()) {
      const edge = readListed(filed[index],
        validateOrganizerContactEventEdgeDocument);
      const guest = readListed(doc, validateEventAttendeeDocument);
      if (!guest) continue;
      if (edge?.sourceUpdatedAt.toMillis() !== guest.updatedAt.toMillis()) {
        return false;
      }
    }
    if (docs.length < filedCheckPageSize) return true;
    page = guests.orderBy("__name__").startAfter(docs[docs.length - 1])
      .limit(filedCheckPageSize);
  }
}

/**
 * Marks an organizer's audience complete once every guest is filed. A summary
 * first written by a booking or an import starts out partial, which holds back
 * campaigns and saved audiences, so each filed guest asks again until the last
 * one settles it. The counts are already right: every contact rebuild moves
 * them in its own transaction.
 */
export async function settleOrganizerAudienceCoverage(params: {
  db: FirebaseFirestore.Firestore;
  organizerId: string;
  now: FirebaseFirestore.Timestamp;
}): Promise<boolean> {
  const {db, organizerId, now} = params;
  const ref = db.collection("organizerAudienceSummaries").doc(organizerId);
  const isPartial = (snap: FirebaseFirestore.DocumentSnapshot) =>
    snap.exists && readRecord(snap, validateOrganizerAudienceSummaryDocument)
      .sourceCoverage !== "exact";
  if (!isPartial(await ref.get())) return false;
  if (!await everyGuestIsFiled(db, organizerId)) return false;
  return db.runTransaction(async (tx) => {
    if (!isPartial(await tx.get(ref))) return false;
    tx.update(ref, {sourceCoverage: "exact", computedAt: now});
    return true;
  });
}
