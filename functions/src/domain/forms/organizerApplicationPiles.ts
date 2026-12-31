import * as admin from "firebase-admin";
import {CallableRequest} from "firebase-functions/v2/https";
import type {OrganizerApplicationDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {SortOrganizerApplicationsCallablePayload} from
  "../../platform/generated/sortOrganizerApplicationsCallablePayload";
import type {SortOrganizerApplicationsCallableResponse} from
  "../../platform/generated/sortOrganizerApplicationsCallableResponse";
import {validateSortOrganizerApplicationsCallablePayload} from
  "../../platform/generated/validators/sortOrganizerApplicationsInput";
import {requireAuth} from "../../platform/access/auth";
import {requireOrganizerManager} from
  "../../platform/access/organizerManagerAuthority";
import {callableWithLimits} from "../../platform/callables/callable";
import {organizerManagers} from "../../platform/callables/policies";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {openApplicationPile, waitsForAnswer} from "./applicationPile";

type Sorted = SortOrganizerApplicationsCallableResponse["applications"][number];

interface SortDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  timestamp: () => FirebaseFirestore.Timestamp;
}

const defaultDeps: SortDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  timestamp: () => admin.firestore.Timestamp.now(),
};

/** One tap a second on a phone, with room for a teammate's. */
const sortRateLimit = {maxRequests: 120, windowMs: 60 * 1000};

/**
 * Moves waiting applications between the team's piles and keeps the team's
 * note on one, without telling anyone or answering an application. The last
 * move wins, so a pile never fails a review that is under way: only a note
 * takes a new revision.
 * @param {CallableRequest<unknown>} request The manager's moves.
 * @param {SortDeps} deps What the handler reads and writes through.
 * @return {Promise<object>} What became of each application, in order.
 */
export async function sortOrganizerApplicationsHandler(
  request: CallableRequest<unknown>, deps: SortDeps = defaultDeps,
): Promise<SortOrganizerApplicationsCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    SortOrganizerApplicationsCallablePayload
  >(request, validateSortOrganizerApplicationsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "sortOrganizerApplications",
    sortRateLimit);
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid,
    need: "guests"});
  const now = deps.timestamp();
  const applications = await db.runTransaction(async (tx) => {
    // One application sent twice is read once and takes its last move.
    const ids = [...new Set(data.applications.map((row) => row.applicationId))];
    const refs = ids.map((id) =>
      db.collection("organizerApplications").doc(id));
    const found = new Map((await tx.getAll(...refs)).map((snapshot) =>
      [snapshot.id, snapshot.data() as
        OrganizerApplicationDocument | undefined]));
    const writes = new Map<string, Partial<OrganizerApplicationDocument>>();
    const results = data.applications.map((move): Sorted => {
      const {applicationId} = move;
      const application = found.get(applicationId);
      if (!application || application.organizerId !== data.organizerId ||
          application.reviewStatus === "withdrawn") {
        return {applicationId, outcome: "unavailable"};
      }
      if (move.pile !== undefined && !waitsForAnswer(application)) {
        return {applicationId, outcome: "decided"};
      }
      const current = {...application, ...writes.get(applicationId)};
      const write = writes.get(applicationId) ?? {};
      if (move.reviewNote !== undefined) {
        const reviewNote = move.reviewNote?.trim() || null;
        if (reviewNote !== current.reviewNote) {
          if (move.expectedRevision !== current.revision) {
            return {applicationId, outcome: "changed"};
          }
          Object.assign(write, {reviewNote, updatedAt: now,
            revision: current.revision + 1});
        }
      }
      if (move.pile !== undefined &&
          move.pile !== openApplicationPile(current)) {
        write.pile = move.pile;
      }
      if (Object.keys(write).length > 0) writes.set(applicationId, write);
      return {applicationId, outcome: "saved"};
    });
    for (const [id, write] of writes) {
      tx.update(db.collection("organizerApplications").doc(id), write);
    }
    return results;
  });
  return {organizerId: data.organizerId, applications};
}

export const sortOrganizerApplications = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "sortOrganizerApplications",
    policy: organizerManagers,
    input: validateSortOrganizerApplicationsCallablePayload,
    handler: (request) => sortOrganizerApplicationsHandler(request),
  },
);
