import {logger} from "firebase-functions";
import {HttpsError} from "firebase-functions/v2/https";
import {MetaProviderError} from
  "../../platform/delivery/organizerWhatsappProvider";

/**
 * What to tell an organizer when WhatsApp says no or nothing at all. Anything
 * else is returned as it is, so a fault of ours still shows up as one.
 * @param {unknown} error What the call to WhatsApp threw.
 * @param {string} refused What to say when WhatsApp answered with a refusal.
 * @return {unknown} The error to throw instead.
 */
export function whatsappRefusal(error: unknown, refused: string): unknown {
  if (!(error instanceof MetaProviderError)) return error;
  logger.warn("WhatsApp did not do what an organizer asked.", {
    message: error.message,
    providerCode: error.providerCode,
    httpStatus: error.httpStatus,
  });
  const answered = error.disposition === "requestNotSent" ||
    (error.httpStatus !== null && error.httpStatus < 500);
  return answered ? new HttpsError("failed-precondition", refused) :
    new HttpsError("unavailable",
      "WhatsApp didn’t answer. Try again in a few minutes.");
}
