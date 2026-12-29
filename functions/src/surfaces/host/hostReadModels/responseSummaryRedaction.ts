import {redactResponseSummary} from "../../../domain/forms/responseSummaryRedaction";
import {responseSummaryId} from "../../../domain/forms/responseSummaryIds";
import type {PrepareResponseSummaryRedaction} from
  "../../../domain/forms/organizerFormResponses";
import {stageWithReducedCopies} from "./reducedCopies";

/**
 * Reads Catch Host's row for a response that is being withdrawn. The returned
 * step redacts the row, or deletes one that cannot be redacted safely, in the
 * withdrawal's own transaction.
 */
export const prepareResponseSummaryRedaction:
PrepareResponseSummaryRedaction = async (tx, db, responseId) => {
  const ref = db.collection("hostResponseSummaries")
    .doc(responseSummaryId("response", responseId));
  const snap = await tx.get(ref);
  return ({organizerId, withdrawnAtMillis}) => {
    const redacted = redactResponseSummary(snap.data(), organizerId,
      "response", responseId, withdrawnAtMillis);
    stageWithReducedCopies(tx, db, "hostResponseSummaries", ref.id, redacted);
  };
};
