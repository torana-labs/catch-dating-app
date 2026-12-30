import * as logger from "firebase-functions/logger";

/**
 * Notes why something failed when the person is only told that it did.
 * The error's own words stay out of the log, since a provider or a stored
 * record may have put private text or a credential in them.
 * @param {string} what What was being done, in plain words.
 * @param {unknown} error What was caught.
 */
export function logHiddenCause(what: string, error: unknown): void {
  const {name, code, stack} = (error ?? {}) as
    {name?: unknown; code?: unknown; stack?: unknown};
  logger.error(`Hidden failure: ${what}`, {
    name: typeof name === "string" ? name : typeof error,
    code: typeof code === "string" || typeof code === "number" ? code : null,
    at: typeof stack === "string" ? stack.split("\n")
      .filter((line) => /^\s+at /u.test(line)).slice(0, 4)
      .map((line) => line.trim()) : [],
  });
}
