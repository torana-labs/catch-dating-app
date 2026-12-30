import {HttpsError} from "firebase-functions/v2/https";
import type {ParticipantFormProfileProposalDocument as Proposal} from "../../platform/generated/firestoreAdminTypes";
import type {OrganizerFormDraftDocument} from
  "../../platform/generated/organizerFormDraftDocument";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateOrganizerFormResponseDocument} from
  "../../platform/generated/validators/organizerFormResponseDocument";
import {validateOrganizerFormVersionDocument} from
  "../../platform/generated/validators/organizerFormVersionDocument";
import {validateParticipantFormProfileProposalDocument} from
  "../../platform/generated/validators/participantFormProfileProposalDocument";

/** One owner-only projection for claim and organizer-card review callers. */
export async function readParticipantFormProfileProposal(params: {
  db: FirebaseFirestore.Firestore; uid: string; responseId: string;
  tx?: FirebaseFirestore.Transaction;
}) {
  const {db, uid, responseId} = params;
  // Take one consistent snapshot so withdrawal/deletion cannot combine with
  // an earlier source read to yield a new authorized projection.
  const read = async (tx: FirebaseFirestore.Transaction) => {
    const [proposalSnap, responseSnap, deleted] = await Promise.all([
      tx.get(db.collection("participantFormProfileProposals").doc(responseId)),
      tx.get(db.collection("organizerFormResponses").doc(responseId)),
      tx.get(db.collection("deletedUsers").doc(uid)),
    ]);
    const unavailable = () => new HttpsError("not-found",
      "This private form profile is unavailable.");
    if (!proposalSnap.exists || !responseSnap.exists || deleted.exists) {
      throw unavailable();
    }
    const proposal = readRecord(proposalSnap,
      validateParticipantFormProfileProposalDocument);
    const response = readRecord(responseSnap,
      validateOrganizerFormResponseDocument);
    if (proposal.uid !== uid || response.respondentUid !== uid ||
        proposal.responseId !== responseId || response.status !== "submitted" ||
        response.withdrawnAt !== null ||
        response.identityKind !== "phoneVerified" ||
        response.organizerId !== proposal.organizerId ||
        response.formId !== proposal.formId ||
        response.versionId !== proposal.versionId) throw unavailable();
    const versionSnap = await tx.get(db.collection("organizerFormVersions")
      .doc(proposal.versionId));
    if (!versionSnap.exists) throw unavailable();
    const version = readRecord(versionSnap,
      validateOrganizerFormVersionDocument);
    if (version.organizerId !== proposal.organizerId ||
        version.formId !== proposal.formId ||
        version.definition.identityPolicy !== "phoneVerified" ||
        version.definition.consent.consentVersion !== response.consentVersion) {
      throw unavailable();
    }
    const questions = new Map(version.definition.sections.flatMap((section) =>
      section.questions.map((question) => [question.questionId, question])));
    const fields = proposal.fields.map((field) => {
      const question = questions.get(field.questionId);
      const value = response.answers[field.questionId];
      if (!question || formAnswerDestination(question) !== field.destination ||
          (field.destination === "catchProfile" &&
            field.canonicalFieldId !== question.canonicalFieldId) ||
          (field.destination === "organizerCard" &&
            field.canonicalFieldId !== null) || value === undefined) {
        throw unavailable();
      }
      return {...field, label: question.label, kind: question.kind, value,
        options: question.options,
        eventProfileEligible: field.destination === "organizerCard" &&
          question.kind !== "file" &&
          question.answerAudience?.mode === "eventMembersWithConsent" &&
          question.answerAudience.eventProfileSlot === "customRow" &&
          version.definition.eventProfile?.enabled === true &&
          version.definition.eventProfile.allowedSlots.includes("customRow")};
    });
    // Deliberately exclude the complete response, identity contact snapshot,
    // draft token, review notes and all organizer-only answers.
    return {responseId, organizerId: proposal.organizerId,
      formId: proposal.formId, formTitle: version.definition.title,
      submittedAtMillis: response.submittedAt.toMillis(),
      claimedAtMillis: proposal.claimedAt?.toMillis() ?? null, fields};
  };
  return params.tx ? read(params.tx) : db.runTransaction(read);
}

type Definition = Pick<OrganizerFormDraftDocument["definition"],
  "identityPolicy" | "sections" | "payment" | "messagingConsent" |
  "eventProfile" | "logicRules">;

type Question = Definition["sections"][number]["questions"][number];

/** Legacy mappings are classification only, never a sharing instruction. */
export function formAnswerDestination(question: Question):
  NonNullable<Question["answerDestination"]> {
  return question.answerDestination ?? "organizerOnly";
}

/** Queues a submission's proposal in the caller's transaction. */
export function createFormProfileProposal(
  db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction,
  proposal: Proposal
): void {
  tx.create(db.collection("participantFormProfileProposals")
    .doc(proposal.responseId), proposal);
}
