import type {CallableRequest} from "firebase-functions/v2/https";
import {countCrowd, type CrowdLimit} from "../../platform/callables/crowdLimit";
import type {checkRateLimit, RateLimitConfig} from
  "../../platform/callables/rateLimit";
import {limiterKey, observedAddress} from
  "../../platform/callables/requestLimits";

const refusal =
  "Many people are opening this form right now. Wait a minute and try again.";

/**
 * What everyone who isn't signed in may do in a minute. A venue's guests
 * often share one network address, so an address allows a whole crowd; the
 * form's own limit is the ceiling for all of them together.
 */
const perAddress: CrowdLimit = {maxPerMinute: 300, parts: 5, refusal};
const perForm: CrowdLimit = {maxPerMinute: 1000, parts: 20, refusal};

/** Limits one call to a public form: by account, or by crowd. */
export async function limitPublicFormCall(params: {
  db: FirebaseFirestore.Firestore;
  request: CallableRequest<unknown>;
  publicFormId: string;
  action: string;
  perAccount: RateLimitConfig;
  check: typeof checkRateLimit;
}): Promise<void> {
  const {db, request, publicFormId, action, perAccount, check} = params;
  if (request.auth) {
    return check(db, request.auth.uid, action, perAccount);
  }
  // The address first: one that is refused must not use up the form's limit.
  await countCrowd(db, limiterKey("ip", observedAddress(request)), action,
    perAddress);
  await countCrowd(db, `public-form:${publicFormId}`, action, perForm);
}
