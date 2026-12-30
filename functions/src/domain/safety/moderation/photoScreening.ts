import type {ImageAnnotatorClient} from "@google-cloud/vision";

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
let client: ImageAnnotatorClient | null = null;

/** Throws when the check can't run; it never calls an unchecked photo safe. */
export const screenPhoto: ScreenPhoto = async (image) => {
  // Loaded on first use, so Vision stays out of every other cold start.
  const vision = await import("@google-cloud/vision");
  client ??= new vision.ImageAnnotatorClient();
  const [answer] = await client.safeSearchDetection(
    {image: {content: image}});
  const found = answer.safeSearchAnnotation;
  if (!found) throw new Error("The photo check gave no answer.");
  const results = Object.fromEntries(CATEGORIES.map((name) =>
    [name, String(found[name])]));
  return {severity: severityOf(Object.values(results)), results};
};

export function severityOf(likelihoods: readonly string[]): PhotoSeverity {
  return likelihoods.includes("VERY_LIKELY") ? "block" :
    likelihoods.includes("LIKELY") ? "flag" : "allow";
}
