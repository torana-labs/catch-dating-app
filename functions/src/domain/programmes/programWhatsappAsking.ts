import {FieldPath, type Firestore, type Timestamp} from
  "firebase-admin/firestore";
import type {OrganizerProgramDocument} from
  "../../platform/generated/firestoreAdminTypes";

type Confirmation = NonNullable<
  OrganizerProgramDocument["whatsappConfirmation"]>;

/** A program whose messages wait until a host confirms. */
export const unconfirmedProgram: Confirmation = {required: true,
  confirmedAt: null, confirmedByUid: null, termsVersion: null, copyHash: null};

/** Nothing already arranged may stop this close to the first day. */
const LEAVE_ALONE_MILLIS = 7 * 24 * 60 * 60 * 1000;
const PAGE = 200;

/**
 * Asks the hosts of programs made before this question existed. A program
 * that starts within a week, or has started, is left as it is: its messages
 * go on without a wait nobody there expects. Safe to run again; a
 * confirmation already given stays.
 */
export async function askExistingProgramsToConfirm(db: Firestore,
  now: () => Timestamp): Promise<number> {
  let asked = 0;
  for (const status of ["draft", "active"] as const) {
    let after: string | null = null;
    for (;;) {
      let query = db.collection("organizerPrograms")
        .where("status", "==", status).orderBy(FieldPath.documentId())
        .limit(PAGE);
      if (after) query = query.startAfter(after);
      const page = await query.get();
      for (const doc of page.docs) {
        if (!waitsFrom(doc.data() as OrganizerProgramDocument, now())) continue;
        asked += await db.runTransaction(async (tx) => {
          const program = (await tx.get(doc.ref)).data() as
            OrganizerProgramDocument | undefined;
          if (!program || !waitsFrom(program, now())) return 0;
          tx.update(doc.ref, {updatedAt: now(), whatsappConfirmation: {
            ...unconfirmedProgram, ...program.whatsappConfirmation,
            required: true}});
          return 1;
        });
      }
      if (page.size < PAGE) break;
      after = page.docs[page.size - 1].id;
    }
  }
  return asked;
}

/** Whether a program should start asking now. */
function waitsFrom(program: OrganizerProgramDocument, now: Timestamp):
  boolean {
  return (program.status === "draft" || program.status === "active") &&
    program.whatsappConfirmation?.required !== true &&
    program.startsAt.toMillis() > now.toMillis() + LEAVE_ALONE_MILLIS;
}
