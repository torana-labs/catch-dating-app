import * as admin from "firebase-admin";

/**
 * Removes a photo Safety blocked from the person's profile. The profile is
 * read again in the transaction, so a concurrent edit survives.
 */
export async function removeBlockedProfilePhoto(
  db: FirebaseFirestore.Firestore,
  uid: string,
  filePath: string
): Promise<void> {
  const userRef = db.collection("users").doc(uid);
  await db.runTransaction(async (tx) => {
    const userSnap = await tx.get(userRef);
    if (!userSnap.exists) return;
    const data = userSnap.data() ?? {};
    const profilePhotos = profilePhotosWithout({
      profilePhotos: data.profilePhotos,
      filePath,
    });
    if (profilePhotos) {
      tx.update(userRef, {
        profilePhotos,
      });
    }
  });
}

/**
 * Checks whether a Firebase download URL references a Storage object path.
 * @param {string} url The stored download URL.
 * @param {string} filePath The Storage object path.
 * @return {boolean} True when the URL points at that object.
 */
function downloadUrlContainsPath(url: string, filePath: string) {
  const encodedPath = encodeURIComponent(filePath);
  return url.includes(encodedPath) || url.includes(filePath);
}

/**
 * Removes a blocked profile photo from the grouped ProfilePhoto array.
 * @param {object} input Removal input.
 * @param {unknown} input.profilePhotos Stored profilePhotos value.
 * @param {number|null} input.photoIndex Legacy slot index.
 * @param {string} input.filePath Blocked Storage object path.
 * @return {unknown[] | null} Updated photos, or null when absent.
 */
function profilePhotosWithout({
  profilePhotos,
  filePath,
}: {
  profilePhotos: unknown;
  filePath: string;
}): unknown[] | null {
  if (!Array.isArray(profilePhotos)) return null;
  const remaining = profilePhotos.filter((photo) => {
    if (!isRecord(photo)) return true;
    const storagePath = typeof photo.storagePath === "string" ?
      photo.storagePath :
      undefined;
    const url = typeof photo.url === "string" ? photo.url : undefined;
    return storagePath !== filePath &&
      (url === undefined || !downloadUrlContainsPath(url, filePath));
  });
  return compactGroupedProfilePhotos(remaining);
}

/**
 * Re-densifies grouped profile photo positions after a removal.
 * @param {unknown[]} profilePhotos Remaining grouped photo records.
 * @return {unknown[]} Photos with compact positions and prompt photoIndex.
 */
function compactGroupedProfilePhotos(profilePhotos: unknown[]): unknown[] {
  return profilePhotos
    .map((photo) => isRecord(photo) ? photo : null)
    .filter((photo): photo is Record<string, unknown> => photo !== null)
    .sort((a, b) => numericPosition(a) - numericPosition(b))
    .map((photo, position) => {
      const prompt = isRecord(photo.prompt) ?
        {...photo.prompt, photoIndex: position} :
        photo.prompt;
      return {
        ...photo,
        position,
        prompt,
        updatedAt: admin.firestore.Timestamp.now(),
      };
    });
}

/**
 * Returns a sortable profile photo position.
 * @param {Record<string, unknown>} photo Grouped profile photo.
 * @return {number} Position or a high fallback.
 */
function numericPosition(photo: Record<string, unknown>): number {
  return typeof photo.position === "number" &&
    Number.isInteger(photo.position) ?
    photo.position :
    Number.MAX_SAFE_INTEGER;
}

/**
 * Checks for a plain object record.
 * @param {unknown} value Candidate value.
 * @return {boolean} True for non-array object records.
 */
function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}
