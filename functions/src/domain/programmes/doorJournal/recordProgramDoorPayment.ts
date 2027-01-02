import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import {
  prepareDoorPaymentIn,
} from "../../payments/attestedPayments/doorPaymentStore";
import {callable, type CallableSpec} from "../../../platform/callables/callable";
import {programTeam, type SignedInActor} from "../../../platform/callables/policies";
import type {ProgramFunctionGuestDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {RecordDoorPaymentCallableResponse} from
  "../../../platform/generated/recordDoorPaymentCallableResponse";
import type {RecordProgramDoorPaymentCallablePayload} from
  "../../../platform/generated/recordProgramDoorPaymentCallablePayload";
import {validateRecordProgramDoorPaymentCallablePayload} from
  "../../../platform/generated/validators/recordProgramDoorPaymentInput";
import {requireProgramAccess, requireProgramMutable} from
  "../../../platform/access/programAuthority";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {invitedWithoutRow, requireDoorAuthority} from "./recordProgramDoorJournal";
import {programFunctionOf} from "../../../platform/records/programEvents";

export interface ProgramDoorPaymentDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: ProgramDoorPaymentDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

/**
 * Records cash or a transfer taken from a guest at a program function's
 * door. Anyone who may check guests in at that function may record it, for
 * a guest on that function's list, which is every guest of the programme where
 * everyone is invited; a walk-in joins the list when they are checked in. A
 * function cancelled before an offline device sent the entry still takes it:
 * the money changed hands either way.
 */
export function programDoorPaymentSpec(
  deps: ProgramDoorPaymentDeps = defaultDeps,
): CallableSpec<RecordProgramDoorPaymentCallablePayload, SignedInActor,
  RecordDoorPaymentCallableResponse> {
  return {
    name: "recordProgramDoorPayment",
    policy: programTeam,
    input: validateRecordProgramDoorPaymentCallablePayload,
    handle: async ({data, actor}) => {
      const db = deps.firestore();
      await deps.checkRateLimit(db, actor.uid, "recordProgramDoorPayment", {
        maxRequests: 60, windowMs: 60 * 1000,
      });
      const now = deps.now();
      return db.runTransaction(async (tx) => {
        const access = await requireProgramAccess({db,
          programId: data.programId, actorUid: actor.uid, now,
          transaction: tx});
        requireProgramMutable(access.program);
        requireDoorAuthority(access, data.functionId);
        const [functionSnap, rowSnap] = await Promise.all([
          tx.get(db.collection("events").doc(data.functionId)),
          tx.get(db.collection("programFunctionGuests")
            .doc(`${data.functionId}_${data.guestId}`)),
        ]);
        const fn = programFunctionOf(functionSnap.data());
        if (fn?.programId !== data.programId) {
          throw new HttpsError("not-found",
            "We couldn't find that function. It may have been removed.");
        }
        const row = rowSnap.data() as
          ProgramFunctionGuestDocument | undefined;
        const onList = row ? row.programId === data.programId :
          invitedWithoutRow(fn, (await tx.get(
            db.collection("programGuests").doc(data.guestId))).data());
        if (!onList) {
          throw new HttpsError("not-found",
            "Check this guest in before recording their payment.");
        }
        const prepared = await prepareDoorPaymentIn({db, tx,
          subject: {kind: "programDoor", programId: data.programId,
            functionId: data.functionId, guestId: data.guestId,
            operationId: data.clientOperationId},
          organizerId: access.program.organizerId,
          organizer: access.organizer, eventId: null, priceCurrency: null,
          entry: data, actorUid: actor.uid, now});
        prepared.apply();
        return prepared.result;
      });
    },
  };
}

export const recordProgramDoorPayment = callable(programDoorPaymentSpec());
