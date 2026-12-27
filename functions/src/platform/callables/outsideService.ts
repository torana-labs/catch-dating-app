import {HttpsError} from "firebase-functions/v2/https";
import {logHiddenCause} from "./hiddenCause";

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
    logHiddenCause(`${who} didn't answer`, error);
    throw new HttpsError("unavailable",
      `${who} isn't answering right now. Try again in a few minutes.`);
  }
}
