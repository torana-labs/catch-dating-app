import {HttpsError} from "firebase-functions/v2/https";
import type {ProgramMutationCallableResponse} from
  "../../platform/generated/programMutationCallableResponse";
import {commandReceiptRef, commandRequestHash, readCommandReceipt,
  writeCommandReceipt} from "../../platform/records/commandReceipts";

type Saved = Pick<ProgramMutationCallableResponse, "entityId" | "revision">;

/** One save of a new record that the app may send again. */
export interface SaveOnce {
  /** What the same request saved before, or null. Call it before writing. */
  saved: (tx: FirebaseFirestore.Transaction) =>
    Promise<ProgramMutationCallableResponse | null>;
  /** Remembers what this request saved, in the same transaction. */
  remember: (tx: FirebaseFirestore.Transaction, saved: Saved) => void;
}

/**
 * Keeps something new in the wedding planner from being saved twice when
 * the answer got lost and the app sends the same request again. Apps that
 * send no `requestId` save as they always did.
 */
export function programSaveOnce(params: {
  db: FirebaseFirestore.Firestore;
  command: string;
  actorUid: string;
  data: {requestId?: string} & ({programId: string} | {organizerId: string});
  /** The record being edited; only a new one takes a request id. */
  existingId: string | undefined;
  now: () => FirebaseFirestore.Timestamp;
}): SaveOnce {
  const {db, command, actorUid, data, existingId, now} = params;
  const {requestId} = data;
  if (requestId === undefined) {
    return {saved: async () => null, remember: () => undefined};
  }
  if (existingId) {
    throw new HttpsError("invalid-argument",
      "A request id is only for saving something new.");
  }
  const ref = commandReceiptRef(db, command,
    JSON.stringify([actorUid, "programId" in data ? data.programId :
      data.organizerId, requestId]));
  const requestHash = commandRequestHash(actorUid, data);
  return {
    saved: async (tx) => {
      const found = await readCommandReceipt<Saved>(tx, ref,
        {command, requestHash, nowMillis: now().toMillis()});
      if (found.kind === "conflict") {
        throw new HttpsError("failed-precondition",
          "This was already saved with different details. Refresh and try " +
            "again.");
      }
      if (found.kind === "none" || !found.result) return null;
      const {entityId, revision} = found.result;
      return {entityId, revision, alreadyApplied: true};
    },
    remember: (tx, {entityId, revision}) => writeCommandReceipt(tx, ref,
      {command, requestHash, retention: "request",
        nowMillis: now().toMillis(), result: {entityId, revision}}),
  };
}
