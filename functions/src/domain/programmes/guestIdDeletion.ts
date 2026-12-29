import {FieldPath} from "firebase-admin/firestore";
import {logger} from "firebase-functions";
import {staffTimestampMillis} from "../../platform/access/eventOperatorAuthority";
import type {ProgramGuestIdDocument, ProgramStayDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {ProgramBucket} from "./programAssets";

// Guests and hotels are told that IDs are deleted three days after
// checkout. This keeps that promise without anyone archiving the program:
// the archive clean-up deletes whatever is left much later.

export const GUEST_ID_KEPT_MILLIS = 3 * 24 * 60 * 60 * 1000;
const PAGE = 300;

/** When a guest's ID has to go: three days after their last checkout, or
 *  after the program ends when no hotel stay of theirs has a date. */
export function guestIdDeleteAtMillis(params: {
  stays: ReadonlyArray<Pick<ProgramStayDocument, "status" | "endsAt">>;
  programEndsAtMillis: number;
}): number {
  const checkouts = params.stays.flatMap((stay) =>
    stay.status !== "cancelled" && stay.endsAt ?
      [staffTimestampMillis(stay.endsAt)] : []);
  return (checkouts.length > 0 ? Math.max(...checkouts) :
    params.programEndsAtMillis) + GUEST_ID_KEPT_MILLIS;
}

interface ProgramDates {
  /** Null when the program is gone, so its IDs have no reason to stay. */
  endsAtMillis: number | null;
  staysByGuest: Map<string, ProgramStayDocument[]>;
}

async function loadProgramDates(db: FirebaseFirestore.Firestore,
  programId: string): Promise<ProgramDates> {
  const [program, stays] = await Promise.all([
    db.collection("organizerPrograms").doc(programId).get(),
    db.collection("programStays").where("programId", "==", programId).get(),
  ]);
  const staysByGuest = new Map<string, ProgramStayDocument[]>();
  for (const snap of stays.docs) {
    const stay = snap.data() as ProgramStayDocument;
    staysByGuest.set(stay.guestId,
      [...staysByGuest.get(stay.guestId) ?? [], stay]);
  }
  return {staysByGuest, endsAtMillis: program.exists ?
    staffTimestampMillis(program.data()!.endsAt) : null};
}

/**
 * Deletes every ID that is due: its files first, then its record, so a file
 * that could not be deleted keeps its record and is tried again next time.
 */
export async function deleteDueGuestIds(params: {
  db: FirebaseFirestore.Firestore;
  bucket: ProgramBucket;
  now: () => FirebaseFirestore.Timestamp;
  /** Stop here; the next run carries on with what is left. */
  deadlineMillis: number;
  pageLimit?: number;
}): Promise<{deleted: number; failed: number}> {
  const {db, bucket} = params;
  const pageLimit = params.pageLimit ?? PAGE;
  const summary = {deleted: 0, failed: 0};
  const programs = new Map<string, Promise<ProgramDates>>();
  let after: FirebaseFirestore.QueryDocumentSnapshot | null = null;
  for (;;) {
    let query = db.collection("programGuestIds")
      .orderBy(FieldPath.documentId()).limit(pageLimit);
    if (after) query = query.startAfter(after);
    const page: FirebaseFirestore.QuerySnapshot = await query.get();
    for (const snap of page.docs) {
      if (params.now().toMillis() >= params.deadlineMillis) return summary;
      const id = snap.data() as ProgramGuestIdDocument;
      try {
        let dates = programs.get(id.programId);
        if (!dates) {
          dates = loadProgramDates(db, id.programId);
          programs.set(id.programId, dates);
        }
        const {endsAtMillis, staysByGuest} = await dates;
        if (endsAtMillis !== null && guestIdDeleteAtMillis({
          stays: staysByGuest.get(id.guestId) ?? [],
          programEndsAtMillis: endsAtMillis,
        }) > params.now().toMillis()) {
          continue;
        }
        await Promise.all([id.frontPath, id.backPath, id.visaPath]
          .flatMap((path) => path ?
            [bucket.file(path).delete({ignoreNotFound: true})] : []));
        await db.runTransaction(async (tx) => {
          // A newer ID sent meanwhile has its own files: leave its record
          // for the next run.
          const current = (await tx.get(snap.ref)).data();
          if (current?.revision === id.revision) tx.delete(snap.ref);
        });
        summary.deleted += 1;
      } catch (error) {
        summary.failed += 1;
        logger.warn("A guest ID that is due could not be deleted",
          {programId: id.programId,
            error: error instanceof Error ? error.message : String(error)});
      }
    }
    if (page.docs.length < pageLimit) return summary;
    after = page.docs[page.docs.length - 1];
  }
}
