import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from
  "firebase-functions/v2/https";
import {requireAuth} from "../../../../platform/access/auth";
import {checkRateLimit} from "../../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../../platform/callables/validation";
import {validateListEventSmsPreferencesCallablePayload} from
  "../../../../platform/generated/validators/listEventSmsPreferencesInput";
import {validateListEventSmsPreferencesCallableResponse} from
  "../../../../platform/generated/validators/listEventSmsPreferencesOutput";
import {SmsPreferenceOptionsStore} from "./smsPreferenceOptionsStore";

interface Dependencies {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => number;
}
const defaults: Dependencies = {
  firestore: () => admin.firestore(), checkRateLimit, now: Date.now,
};

export async function listEventSmsPreferencesHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults) {
  const uid = requireAuth(request);
  const input = validateCallableWithAjv(request,
    validateListEventSmsPreferencesCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "listEventSmsPreferences", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const output = await new SmsPreferenceOptionsStore(db, deps.now)
    .list(uid, input);
  if (!validateListEventSmsPreferencesCallableResponse(output)) {
    throw new HttpsError("internal", "Event SMS preferences unavailable.");
  }
  return output;
}
