/**
 * A try-it form is disposable while it is still an unpublished draft of the
 * workspace's own organizer.
 * @return {boolean} Whether the form can go with the workspace.
 */
export function isTryItFormDraft(form: Record<string, unknown>,
  organizerId: string): boolean {
  return form.status === "draft" && form.organizerId === organizerId;
}

/**
 * Pass 1, forms: deletes each try-it draft form with its draft definition,
 * each in a transaction that checks it is still an unpublished draft.
 * @return {Promise<number>} How many documents were deleted.
 */
export async function deleteTryItForms(db: FirebaseFirestore.Firestore,
  organizerId: string, formIds: string[]): Promise<number> {
  let deleted = 0;
  for (const formId of formIds) {
    deleted += await db.runTransaction(async (tx) => {
      const formRef = db.collection("organizerForms").doc(formId);
      const form = (await tx.get(formRef)).data();
      // A form published since the sweep looked keeps the workspace on the
      // next run.
      if (form && !isTryItFormDraft(form, organizerId)) return 0;
      tx.delete(formRef);
      tx.delete(db.collection("organizerFormDrafts").doc(formId));
      return 2;
    });
  }
  return deleted;
}
