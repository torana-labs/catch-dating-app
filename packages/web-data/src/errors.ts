/**
 * Words the server uses about its own records, which mean nothing to the
 * person reading. The apps keep the same list (packages/platform, errors/refusal_reason.dart).
 */
export const INTERNAL_WORDS =
  "reconcil\\w*|revisions?|authority|scopes?|receipts?|projections?|" +
  "canonical|identity|provenance|manifests?|payloads?|schemas?|documents?|" +
  "stored|runtime|configur\\w*|snapshots?|idempoten\\w*|cohorts?|ledgers?|" +
  "bindings?|immutable|sources?|callable|endpoints?|cursors?|evidence|ids?|" +
  "invalid|malformed|precondition|tokens?|vocabulary|atomic|actor|episodes?|" +
  "proof|generation|hash\\w*|integers?|booleans?|arrays?|objects?|fields?|" +
  "values?|null|undefined|parameters?|parsed?|webhooks?|sandbox|inventory|" +
  "constraints?|state|preflight";

const internalWords = new RegExp(`\\b(?:${INTERNAL_WORDS})\\b`, "iu");
/** Code rather than prose: `someName`, `some_name`, braces. */
const code = /\b[a-z]+[A-Z]|[_{}<>[\]`]/u;
const sentence = /^[A-Z0-9"“'].*[.!?]["”]?$/su;
/** The server broke, or the sign-in service answered in its own words. */
const failure = /^(?:auth\/|functions\/(?:internal|unknown|data-loss|cancelled)$)/u;

/** The code a Firebase or callable refusal carries, or "". */
export function errorCode(error: unknown): string {
  if (typeof error !== "object" || error === null || !("code" in error)) return "";
  return typeof error.code === "string" ? error.code : "";
}

/** What went wrong for the public: the server's words only when they were written for people. */
export function publicErrorText(error: unknown, fallback: string): string {
  if (!(error instanceof Error)) return fallback;
  const message = error.message.trim();
  if (failure.test(errorCode(error))) return fallback;
  return message.length <= 240 && sentence.test(message) && !internalWords.test(message) && !code.test(message) ?
    message : fallback;
}

/**
 * What went wrong, for staff: the server's own sentence when it wrote one,
 * otherwise [fallback]. A crash, a sign-in service's code or a bare status
 * word ("internal") never reaches the page. Staff may read record words such
 * as "revision", which the public's version hides.
 */
export function staffErrorText(error: unknown, fallback: string): string {
  if (typeof error !== "object" || error === null) return fallback;
  const {message, name} = error as {message?: unknown; name?: unknown};
  if (failure.test(errorCode(error))) return fallback;
  if (typeof name === "string" && /^(?:Type|Reference|Range|Syntax)Error$/u.test(name)) return fallback;
  const words = typeof message === "string" ? message.trim() : "";
  return /\s/u.test(words) ? words : fallback;
}

/** What can stop a phone code: the number, the code, its age, or too many tries. */
export type PhoneCodeProblem = "invalidPhone" | "invalidCode" | "verificationExpired" | "tooManyRequests";

/** Which of the four a refusal is; null for anything else. Sign-in answers have codes, not sentences. */
export function phoneCodeProblem(error: unknown): PhoneCodeProblem | null {
  switch (errorCode(error)) {
    case "auth/invalid-phone-number":
    case "auth/missing-phone-number":
      return "invalidPhone";
    case "auth/invalid-verification-code":
    case "auth/missing-verification-code":
      return "invalidCode";
    case "auth/code-expired":
    case "auth/session-expired":
      return "verificationExpired";
    case "auth/too-many-requests":
    case "auth/quota-exceeded":
    case "functions/resource-exhausted":
      return "tooManyRequests";
    default:
      return null;
  }
}

/** A page's own words for what can stop a guest, from the phone code to the event itself. */
export interface GuestErrorCopy extends Readonly<Record<PhoneCodeProblem, string>> {
  /** The server refused, but not in words written for people. */
  readonly unavailable: string;
  readonly generic: string;
}

/**
 * What stopped a guest: the server's own reason when it was written for
 * people ("Finish or cancel your current checkout…"), else the page's words.
 */
export function guestErrorText(error: unknown, copy: GuestErrorCopy): string {
  const problem = phoneCodeProblem(error);
  if (problem) return copy[problem];
  const refused = ["functions/failed-precondition", "functions/not-found"].includes(errorCode(error));
  return publicErrorText(error, refused ? copy.unavailable : copy.generic);
}
