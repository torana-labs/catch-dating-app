import * as logger from "firebase-functions/logger";
import {errorFacts} from "./errorFacts";

/**
 * Notes why something failed when the person is only told that it did.
 * @param {string} what What was being done, in plain words.
 * @param {unknown} error What was caught.
 */
export function logHiddenCause(what: string, error: unknown): void {
  logger.error(`Hidden failure: ${what}`, errorFacts(error));
}
