/** The longest side the server keeps, so nothing larger is worth sending. */
const longestSide = 2048;

/**
 * A picked photo as a JPEG no larger than the server needs. Drawing it again
 * turns it the right way up and leaves its location behind on the phone.
 */
export async function preparePhoto(file: File): Promise<Blob> {
  const image = await createImageBitmap(file);
  try {
    const scale = Math.min(1, longestSide / Math.max(image.width, image.height));
    const canvas = document.createElement("canvas");
    canvas.width = Math.round(image.width * scale);
    canvas.height = Math.round(image.height * scale);
    const context = canvas.getContext("2d");
    if (!context) throw new Error("This browser can't prepare photos.");
    context.drawImage(image, 0, 0, canvas.width, canvas.height);
    const photo = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, "image/jpeg", 0.88));
    if (!photo) throw new Error("This browser can't prepare photos.");
    return photo;
  } finally {
    image.close();
  }
}

/** Matches the ids the apps make: 24 letters and digits. */
export function newPhotoId(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(12));
  return [...bytes].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}
