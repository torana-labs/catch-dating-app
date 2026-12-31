/** The writes an account deletion step may queue on the shared batches. */
export interface DeletionWriter {
  set(
    ref: FirebaseFirestore.DocumentReference,
    data: FirebaseFirestore.DocumentData,
    options?: FirebaseFirestore.SetOptions
  ): void;
  update(
    ref: FirebaseFirestore.DocumentReference,
    data: FirebaseFirestore.UpdateData<FirebaseFirestore.DocumentData>
  ): void;
  delete(ref: FirebaseFirestore.DocumentReference): void;
}
