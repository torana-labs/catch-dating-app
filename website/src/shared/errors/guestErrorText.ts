import {errorText} from "./errorText";

/** A page's own words for what can stop a guest, from the phone code to the event itself. */
export interface GuestErrorCopy {
  readonly invalidPhone: string;
  readonly invalidCode: string;
  readonly verificationExpired: string;
  readonly tooManyRequests: string;
  /** The server refused, but not in words written for people. */
  readonly unavailable: string;
  readonly generic: string;
}

/**
 * What stopped a guest: the server's own reason when it was written for
 * people ("Finish or cancel your current checkout…"), else the page's words.
 * Sign-in answers have codes, not sentences, so each has its own line here.
 */
export function guestErrorText(error: unknown, copy: GuestErrorCopy): string {
  switch (errorCode(error)) {
    case "auth/invalid-phone-number":
    case "auth/missing-phone-number":
      return copy.invalidPhone;
    case "auth/invalid-verification-code":
    case "auth/missing-verification-code":
      return copy.invalidCode;
    case "auth/code-expired":
    case "auth/session-expired":
      return copy.verificationExpired;
    case "auth/too-many-requests":
    case "auth/quota-exceeded":
    case "functions/resource-exhausted":
      return copy.tooManyRequests;
    case "functions/failed-precondition":
    case "functions/not-found":
      return errorText(error, copy.unavailable);
    default:
      return errorText(error, copy.generic);
  }
}

export function errorCode(error: unknown): string {
  if (typeof error !== "object" || error === null || !("code" in error)) return "";
  return typeof error.code === "string" ? error.code : "";
}
