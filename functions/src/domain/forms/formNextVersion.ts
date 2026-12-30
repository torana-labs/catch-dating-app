import type {OrganizerFormDocument, OrganizerFormVersionDocument} from "../../platform/generated/firestoreAdminTypes";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateOrganizerFormDocument} from
  "../../platform/generated/validators/organizerFormDocument";
import {validateOrganizerFormDraftDocument} from
  "../../platform/generated/validators/organizerFormDraftDocument";

/** The id the form's next publication gives its version. */
export function nextFormVersionId(formId: string,
  form: Pick<OrganizerFormDocument, "publishedVersion"> | undefined): string {
  return `${formId}_v${(form?.publishedVersion ?? 0) + 1}`;
}

/**
 * The version a form's next publication would make, read from its draft, or
 * null when [versionId] is not that one. An event planned before anything is
 * public has rules about questions no guest has seen yet, so there is no
 * published version to read them from.
 */
export async function draftFormVersion(params: {
  db: FirebaseFirestore.Firestore;
  get: (ref: FirebaseFirestore.DocumentReference) =>
    Promise<FirebaseFirestore.DocumentSnapshot>;
  formId: string;
  versionId: string;
}): Promise<OrganizerFormVersionDocument | null> {
  const {db, get, formId, versionId} = params;
  const [formSnap, draftSnap] = await Promise.all([
    get(db.collection("organizerForms").doc(formId)),
    get(db.collection("organizerFormDrafts").doc(formId))]);
  if (!formSnap.exists || !draftSnap.exists) return null;
  const form = readRecord(formSnap, validateOrganizerFormDocument);
  const draft = readRecord(draftSnap,
    validateOrganizerFormDraftDocument);
  if (form.status === "archived" || draft.organizerId !== form.organizerId ||
      nextFormVersionId(formId, form) !== versionId) return null;
  return {organizerId: form.organizerId, formId,
    version: form.publishedVersion + 1, sourceDraftRevision: draft.revision,
    definition: draft.definition, createdByUid: draft.updatedByUid,
    createdAt: draft.updatedAt, publishedAt: draft.updatedAt};
}
