import * as logger from "firebase-functions/logger";
import {HttpsError} from "firebase-functions/v2/https";

/**
 * What a log may say about an error. Logged as it is, an error comes out as
 * an empty object, so the log would only say that something failed.
 * The error's own words stay out, since a provider or a stored record may
 * have put private text or a credential in them; a refusal's words are ours.
 * @param {unknown} error What was caught.
 * @return {object} Its kind, code and where it came from.
 */
export function errorFacts(error: unknown): {name: string;
  code: string | number | null; message?: string; at: string[]} {
  const {name, code, stack} = (error ?? {}) as
    {name?: unknown; code?: unknown; stack?: unknown};
  return {
    name: typeof name === "string" ? name : typeof error,
    code: typeof code === "string" || typeof code === "number" ? code : null,
    ...(error instanceof HttpsError ? {message: error.message} : {}),
    at: typeof stack === "string" ? stack.split("\n")
      .filter((line) => /^\s+at /u.test(line)).slice(0, 4)
      .map((line) => line.trim()) : [],
  };
}

/**
 * Notes why something failed when the person is only told that it did.
 * @param {string} what What was being done, in plain words.
 * @param {unknown} error What was caught.
 */
export function logHiddenCause(what: string, error: unknown): void {
  logger.error(`Hidden failure: ${what}`, errorFacts(error));
}
