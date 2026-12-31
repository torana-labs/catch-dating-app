import type {ImageAnnotatorClient} from "@google-cloud/vision";
import type {ModerationFlagDocument} from
  "../../../platform/generated/firestoreAdminTypes";

/**
 * The automatic check of a photo's content, by Google Cloud Vision
 * SafeSearch: the one place that decides what is refused and what a person
 * should look at. Costs are in moderatePhoto.ts.
 */
export type PhotoSeverity = "block" | "flag" | "allow";

export interface PhotoScreening {
  severity: PhotoSeverity;
  /** The likelihood of each category, as SafeSearch names them. */
  results: Record<string, string>;
}

export type ScreenPhoto = (image: Buffer) => Promise<PhotoScreening>;

const CATEGORIES = ["adult", "violence", "racy", "medical"] as const;
/** Someone waits while their photo is checked. Left alone, it tries for
 *  minutes. */
const ANSWER_WITHIN_MILLIS = 10_000;
/**
 * The client only looks at the time once a pause between tries is over, and
 * its pauses grow to a minute. With them kept short, the wait ends on time.
 */
const RETRIES = {
  initialRetryDelayMillis: 100,
  retryDelayMultiplier: 1.3,
  maxRetryDelayMillis: 500,
  initialRpcTimeoutMillis: ANSWER_WITHIN_MILLIS,
  rpcTimeoutMultiplier: 1,
  maxRpcTimeoutMillis: ANSWER_WITHIN_MILLIS,
  totalTimeoutMillis: ANSWER_WITHIN_MILLIS,
};
let client: ImageAnnotatorClient | null = null;

/** Throws when the check can't run; it never calls an unchecked photo safe. */
export const screenPhoto: ScreenPhoto = async (image) => {
  // Loaded on first use, so Vision stays out of every other cold start.
  const vision = await import("@google-cloud/vision");
  client ??= new vision.ImageAnnotatorClient();
  const [{responses}] = await client.batchAnnotateImages({requests: [{
    image: {content: image}, features: [{type: "SAFE_SEARCH_DETECTION"}],
  }]}, {timeout: ANSWER_WITHIN_MILLIS,
    retry: {backoffSettings: {...RETRIES}}});
  const found = responses?.[0]?.safeSearchAnnotation;
  if (!found) throw new Error("The photo check gave no answer.");
  const results = Object.fromEntries(CATEGORIES.map((name) =>
    [name, String(found[name])]));
  return {severity: severityOf(Object.values(results)), results};
};

export function severityOf(likelihoods: readonly string[]): PhotoSeverity {
  return likelihoods.includes("VERY_LIKELY") ? "block" :
    likelihoods.includes("LIKELY") ? "flag" : "allow";
}

/**
 * Asks staff to look at a photo. The id comes from the photo's path, so
 * checking the same one again leaves one flag.
 */
export async function flagPhoto(db: FirebaseFirestore.Firestore,
  {targetUserId, source, path, results, createdAt}:
    Pick<ModerationFlagDocument, "targetUserId" | "source" | "createdAt"> &
    Pick<PhotoScreening, "results"> & {path: string}): Promise<void> {
  try {
    await db.collection("moderationFlags")
      .doc(`photo_${path.replace(/[^A-Za-z0-9_-]/gu, "_")}`).create({
        targetUserId, flagType: "explicit_photo", source, status: "pending",
        createdAt, contextId: path, safeSearchResults: results,
      } satisfies ModerationFlagDocument);
  } catch (error) {
    if ((error as {code?: number} | null)?.code !== ALREADY_EXISTS) throw error;
  }
}

const ALREADY_EXISTS = 6;
