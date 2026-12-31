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

/** What went wrong, in the server's words when they were written for people. */
export function errorText(error: unknown, fallback: string): string {
  if (!(error instanceof Error)) return fallback;
  const message = error.message.trim();
  if ("code" in error && failure.test(String(error.code))) return fallback;
  return message.length <= 240 && sentence.test(message) && !internalWords.test(message) && !code.test(message) ?
    message : fallback;
}
