import {HttpsError} from "firebase-functions/v2/https";

/** The live guide moved on since the caller last read it. */
export function staleLiveGuideError(): HttpsError {
  return new HttpsError("aborted",
    "The live event guide changed on another device. Refresh and retry.");
}

/** The next live-control revision, bounded like the stored field. */
export function nextRevision(current: number): number {
  if (current >= 2147483647) {
    throw new HttpsError("resource-exhausted",
      "This event has reached its limit of live changes. Contact support.");
  }
  return current + 1;
}

/** A stored count or revision; anything unusable counts as zero. */
export function nonNegativeInteger(value: unknown): number {
  return Number.isInteger(value) && (value as number) >= 0 ?
    value as number : 0;
}

export function integerOr(value: unknown, fallback: number): number {
  return Number.isInteger(value) ? value as number : fallback;
}
