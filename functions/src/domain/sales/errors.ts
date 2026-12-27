import {HttpsError, type FunctionsErrorCode} from
  "firebase-functions/v2/https";

/**
 * A refusal the caller can act on: a stable code to branch on, and what to
 * do next. The assistant door passes both on; Admin shows the message.
 */
export function salesError(status: FunctionsErrorCode, code: string,
  message: string, remedy: string): HttpsError {
  return new HttpsError(status, message, {code, remedy});
}

/** The code and remedy a refusal carries, if it carries them. */
export function salesErrorDetails(error: HttpsError):
  {code: string; remedy: string} | null {
  const details = error.details as {code?: unknown; remedy?: unknown} |
    undefined;
  return typeof details?.code === "string" &&
    typeof details.remedy === "string" ?
    {code: details.code, remedy: details.remedy} : null;
}
