import {HttpsError} from "firebase-functions/v2/https";
import type {
  OrganizerFormResponseDraftDocument as Draft,
  OrganizerFormVersionDocument as Version,
  ParticipantFormProfileProposalDocument as Proposal,
} from "../shared/generated/firestoreAdminTypes";
import {validateFormCapabilities} from "./organizerFormCapabilities";
import {createFormProfileProposal, formAnswerDestination} from
  "../domain/profiles/formProfileProposals";

/**
 * Submission only queues exact private answer pointers for later review.
 * It never changes users, publicProfiles, portable intake or room membership.
 * Values stay in the immutable response and private upload store; claim reads
 * must recheck response ownership/status before dereferencing these pointers.
 */
export async function prepareFormProfileProposal(params: {
  tx: FirebaseFirestore.Transaction; db: FirebaseFirestore.Firestore;
  draft: Draft; definition: Version["definition"];
  answers: Draft["answers"]; responseId: string;
  now: FirebaseFirestore.Timestamp;
}): Promise<() => void> {
  const {tx, db, draft, definition, answers, responseId, now} = params;
  const fields: Proposal["fields"] = [];
  for (const section of definition.sections) {
    for (const question of section.questions) {
      const destination = formAnswerDestination(question);
      if (destination === "organizerOnly") continue;
      // Only visible, submitted, nonempty answers prepare a profile. A hidden
      // field's stale draft value must never enter the claim experience.
      const value = answers[question.questionId];
      if (value === undefined || value === null || value === "" ||
          (Array.isArray(value) && value.length === 0)) continue;
      fields.push({questionId: question.questionId, destination,
        canonicalFieldId: destination === "catchProfile" ?
          question.canonicalFieldId : null});
    }
  }
  if (fields.length === 0) return () => undefined;
  const uid = draft.respondentUid;
  if (!uid || draft.identityKind !== "phoneVerified" ||
      !draft.consentAccepted ||
      draft.consentVersion !== definition.consent.consentVersion) {
    throw new HttpsError("failed-precondition",
      "Review the form disclosure with your verified phone first.");
  }
  // Fail closed for an invalid version rather than promote an ambiguous field.
  validateFormCapabilities(definition, (_code, _path, message) => {
    throw new HttpsError("failed-precondition", message);
  });
  const deleted = await tx.get(db.collection("deletedUsers").doc(uid));
  if (deleted.exists) return () => undefined;
  const proposal: Proposal = {uid, organizerId: draft.organizerId,
    formId: draft.formId, versionId: draft.versionId, responseId, fields,
    createdAt: now};
  return () => createFormProfileProposal(db, tx, proposal);
}
