import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {assertRevision, nextRevision, requireProgramAccess, requireProgramDuty,
  requireProgramMutable}
  from "../../../platform/access/programAuthority";
import {defaultProgramDataDeps} from "../programDataDeps";
import type {ProgramDataDeps} from "../programDataDeps";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import type {ProgramTravelLegDocument, ProgramTravelPartyDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {DetachProgramTravelLegCallablePayload} from
  "../../../platform/generated/detachProgramTravelLegCallablePayload";
import type {ProgramMutationCallableResponse} from
  "../../../platform/generated/programMutationCallableResponse";
import {validateDetachProgramTravelLegCallablePayload} from
  "../../../platform/generated/validators/detachProgramTravelLegInput";
import {requireMutableTravelLeg, validateTravelPartyMembership} from
  "./travelPartyPolicy";
import {programTeam} from "../../../platform/callables/policies";
import {callableWithLimits} from "../../../platform/callables/callable";

/**
 * Removes one journey from its ride-together party, fenced by the journey's
 * revision. The party keeps its label and vehicle setting; its last journey
 * leaves it empty, as upsertProgramTravelParty allows.
 *
 * Only the detached journey must still be editable. A sibling that already
 * departed is not written: it keeps its partyId and its place in legIds, so
 * the remaining membership still validates. Detaching is how a journey left
 * behind by its departed party becomes schedulable again.
 */
export async function detachProgramTravelLegHandler(
  request: CallableRequest<unknown>,
  deps: ProgramDataDeps = defaultProgramDataDeps,
): Promise<ProgramMutationCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<DetachProgramTravelLegCallablePayload>(
    request, validateDetachProgramTravelLegCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "detachProgramTravelLeg", {
    maxRequests: 60, windowMs: 60 * 1000,
  });
  const legRef = db.collection("programTravelLegs").doc(data.legId);
  return db.runTransaction(async (tx) => {
    const access = await requireProgramAccess({db, transaction: tx,
      programId: data.programId, actorUid, now: deps.now()});
    requireProgramMutable(access.program);
    requireProgramDuty(access, "programCoordinator");
    if (!["draft", "active"].includes(access.program.status)) {
      throw new HttpsError("failed-precondition", "This program is closed.");
    }
    const organizerId = access.program.organizerId;
    const leg = (await tx.get(legRef)).data() as
      ProgramTravelLegDocument | undefined;
    if (!leg || leg.programId !== data.programId ||
        leg.organizerId !== organizerId) {
      throw new HttpsError("not-found",
        "We couldn't find that journey. It may have been removed.");
    }
    assertRevision(leg.revision, data.expectedRevision);
    requireMutableTravelLeg(leg);
    if (!leg.partyId) {
      throw new HttpsError("failed-precondition",
        "This journey is not in a party.");
    }
    const partyRef = db.collection("programTravelParties").doc(leg.partyId);
    const party = (await tx.get(partyRef)).data() as
      ProgramTravelPartyDocument | undefined;
    if (!party || party.programId !== data.programId ||
        party.organizerId !== organizerId) {
      throw new HttpsError("failed-precondition",
        "This travel party’s guest list has a mistake. Contact support.");
    }
    if (!Array.isArray(party.legIds)) {
      throw new HttpsError("failed-precondition",
        "This travel party was made in an older version. Contact support.");
    }
    if (!party.legIds.includes(data.legId)) {
      throw new HttpsError("failed-precondition",
        "This travel party’s guest list has a mistake. Contact support.");
    }
    const remainingIds = party.legIds.filter((id) => id !== data.legId);
    const snaps = await Promise.all(remainingIds.map((id) =>
      tx.get(db.collection("programTravelLegs").doc(id))));
    const remaining = new Map<string, ProgramTravelLegDocument>();
    for (const snap of snaps) {
      const doc = snap.data() as ProgramTravelLegDocument | undefined;
      if (doc) remaining.set(snap.id, doc);
    }
    const now = deps.now();
    const document: ProgramTravelPartyDocument = {
      ...party, legIds: remainingIds, updatedAt: now,
      revision: nextRevision(party.revision, now),
    };
    validateTravelPartyMembership(partyRef.id, document, remaining);
    const legRevision = nextRevision(leg.revision, now);
    tx.set(partyRef, document);
    tx.update(legRef, {partyId: null, revision: legRevision, updatedAt: now});
    return {entityId: data.legId, revision: legRevision,
      alreadyApplied: false};
  });
}

export const detachProgramTravelLeg = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "detachProgramTravelLeg",
    policy: programTeam,
    input: validateDetachProgramTravelLegCallablePayload,
    handler: (request) => detachProgramTravelLegHandler(request),
  },
);
