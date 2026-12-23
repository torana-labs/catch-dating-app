import {HttpsError} from "firebase-functions/v2/https";
import {OAuthError} from "./oauth";

/** A door's refusal as the signed-in screen that asked should see it. */
export function rethrow(error: unknown): never {
  if (error instanceof OAuthError) {
    if (error.status === 409) {
      throw new HttpsError("failed-precondition", error.message,
        {reason: "connection_closed"});
    }
    throw new HttpsError(error.status === 404 ? "not-found" :
      error.status === 400 ? "invalid-argument" :
        error.status === 403 ? "permission-denied" :
          error.status === 429 ? "resource-exhausted" :
            "failed-precondition", error.message);
  }
  throw error;
}
