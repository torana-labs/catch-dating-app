import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {validateListParticipantActivityCallablePayload} from
  "../../platform/generated/validators/listParticipantActivityInput";
import type {ListParticipantActivityCallableResponse as Page} from
  "../../platform/generated/listParticipantActivityCallableResponse";
import {ParticipantActivityInputError,
  readParticipantFormActivityPageSource,
  type ParticipantFormActivitySource} from "./participantFormActivitySource";
import {signedIn} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";

interface Deps {
  db: () => FirebaseFirestore.Firestore;
  rateLimit: typeof checkRateLimit;
  nowMillis: () => number;
}
const defaults: Deps = {db: () => admin.firestore(), rateLimit: checkRateLimit,
  nowMillis: Date.now};

function metadata(source: ParticipantFormActivitySource):
  Page["items"][number] {
  return {sourceKind: "formResponse", sourceId: source.responseId,
    organizerId: source.organizerId, formId: source.formId,
    versionId: source.versionId, formTitle: source.formTitle,
    purpose: source.purpose, eventId: source.eventId,
    submittedAtMillis: Math.trunc(source.submittedAtMillis)};
}

export async function listParticipantActivityHandler(
  request: CallableRequest<unknown>, deps: Deps = defaults): Promise<Page> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv(request,
    validateListParticipantActivityCallablePayload);
  const db = deps.db();
  await deps.rateLimit(db, uid, "listParticipantActivity", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  let page;
  try {
    page = await readParticipantFormActivityPageSource({db, uid,
      limit: data.limit, cursor: data.cursor, nowMillis: deps.nowMillis()});
  } catch (error) {
    if (error instanceof ParticipantActivityInputError) {
      throw new HttpsError("invalid-argument", "Invalid activity cursor.");
    }
    throw error;
  }
  if (!page) {
    throw new HttpsError("not-found", "Your form activity is unavailable.");
  }
  return {items: page.sources.map(metadata), nextCursor: page.nextCursor};
}

const limits = {timeoutSeconds: 30, maxInstances: 20};
export const listParticipantActivity = callableWithLimits(limits, {
  name: "listParticipantActivity",
  policy: signedIn,
  input: validateListParticipantActivityCallablePayload,
  handler: (request) => listParticipantActivityHandler(request),
});
