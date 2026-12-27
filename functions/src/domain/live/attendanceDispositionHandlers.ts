import {getFirestore} from "firebase-admin/firestore";
import {CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {EventAttendanceDispositionStore} from
  "./attendanceDispositionStore";
import {eventManagers} from "../../platform/callables/policies";
import {validateGetEventAttendanceDispositionCallablePayload} from
  "../../platform/generated/validators/getEventAttendanceDispositionInput";
import {callable} from "../../platform/callables/callable";
import {validateRecordEventNoShowCallablePayload} from
  "../../platform/generated/validators/recordEventNoShowInput";

interface Dependencies {
  db: typeof getFirestore;
  rateLimit: typeof checkRateLimit;
  store: (db: ReturnType<typeof getFirestore>) =>
    Pick<EventAttendanceDispositionStore, "get" | "recordNoShow">;
}
const defaults: Dependencies = {db: getFirestore, rateLimit: checkRateLimit,
  store: (db) => new EventAttendanceDispositionStore(db)};

export async function getEventAttendanceDispositionHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "getEventAttendanceDisposition", {
    maxRequests: 120, windowMs: 60 * 1000,
  });
  return deps.store(db).get(uid, request.data);
}

export async function recordEventNoShowHandler(
  request: CallableRequest<unknown>, deps: Dependencies = defaults
) {
  const uid = requireAuth(request);
  const db = deps.db();
  await deps.rateLimit(db, uid, "recordEventNoShow", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  return deps.store(db).recordNoShow(uid, request.data);
}

export const getEventAttendanceDisposition = callable({
  name: "getEventAttendanceDisposition",
  policy: eventManagers,
  input: validateGetEventAttendanceDispositionCallablePayload,
  handler: (request) => getEventAttendanceDispositionHandler(request),
});
export const recordEventNoShow = callable({
  name: "recordEventNoShow",
  policy: eventManagers,
  input: validateRecordEventNoShowCallablePayload,
  handler: (request) => recordEventNoShowHandler(request),
});
