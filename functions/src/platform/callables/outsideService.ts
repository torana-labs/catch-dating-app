import {HttpsError} from "firebase-functions/v2/https";
import {logHiddenCause} from "./hiddenCause";

/**
 * A service we don't run let us down. Code that must know more, such as
 * whether money may have moved, throws its own kind of this. If it gets as far
 * as the person who asked, `runCallable` puts it in words they can use.
 */
export class OutsideServiceError extends Error {
  /**
   * @param {string} message What happened, for us.
   * @param {string} who The service, as the person knows it.
   * @param {boolean} saidNo Whether it answered, and refused.
   */
  constructor(message: string, readonly who: string,
    readonly saidNo = false) {
    super(message);
    this.name = "OutsideServiceError";
  }
}

/**
 * What to tell the person who asked.
 * @param {unknown} error What stopped the work.
 * @return {unknown} The same error, unless a service outside caused it.
 */
export function inPlainWords(error: unknown): unknown {
  if (!(error instanceof OutsideServiceError)) return error;
  if (error.saidNo) {
    logHiddenCause(`${error.who} said no`, error);
    return new HttpsError("failed-precondition",
      `${error.who} turned this request down.`);
  }
  return notAnswering(error.who, error);
}

function notAnswering(who: string, error: unknown): HttpsError {
  logHiddenCause(`${who} didn't answer`, error);
  return new HttpsError("unavailable",
    `${who} isn't answering right now. Try again in a few minutes.`);
}

/**
 * Asks a service we don't run for something. When it is down, or answers in a
 * way nobody planned for, the person is told who isn't answering and to try
 * again, and our logs get the cause. Left alone, they'd be told "internal".
 * @param {string} who The service, as the person knows it.
 * @param {Function} work The request. An HttpsError from it passes through.
 * @param {Function} [refusal] The service's own reason, when it said no to
 *   what the person sent; null when it didn't.
 * @return {Promise<T>} What the work returned.
 */
export async function fromOutside<T>(
  who: string,
  work: () => Promise<T>,
  refusal: (error: unknown) => string | null = () => null,
): Promise<T> {
  try {
    return await work();
  } catch (error) {
    if (error instanceof HttpsError) throw error;
    const reason = refusal(error);
    if (reason) throw new HttpsError("failed-precondition", reason);
    throw notAnswering(who, error);
  }
}
