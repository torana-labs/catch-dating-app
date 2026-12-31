import * as logger from "firebase-functions/logger";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import type {AnswerOrganizerApplicationsCallablePayload} from
  "../../platform/generated/answerOrganizerApplicationsCallablePayload";
import type {AnswerOrganizerApplicationsCallableResponse} from
  "../../platform/generated/answerOrganizerApplicationsCallableResponse";
import type {OrganizerApplicationDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {validateAnswerOrganizerApplicationsCallablePayload} from
  "../../platform/generated/validators/answerOrganizerApplicationsInput";
import {requireAuth} from "../../platform/access/auth";
import {requireOrganizerManager} from
  "../../platform/access/organizerManagerAuthority";
import {callableWithSecrets} from "../../platform/callables/callable";
import {organizerManagers} from "../../platform/callables/policies";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {resolveOrganizerAudienceCoverage} from
  "../audience/organizerAudienceCoverage";
import {organizerContactIdentityKey} from
  "../audience/organizerAudienceSecrets";
import {openApplicationPile, waitsForAnswer} from "./applicationPile";
import {contactMissing, duplicateContacts} from
  "./organizerApplicationAdmission";
import {organizerApplicationAccess} from "./organizerApplicationAccess";
import {organizerApplicationDeps, writeApplicationAnswer} from
  "./organizerApplications";
import type {OrganizerApplicationDeps} from "./organizerApplications";

type Move = AnswerOrganizerApplicationsCallablePayload["applications"][number];
type Outcome =
  AnswerOrganizerApplicationsCallableResponse["applications"][number][
    "outcome"];

/** A full form of 500 people, sent 25 at a time, with a retry of each. */
const answerRateLimit = {maxRequests: 40, windowMs: 60 * 1000};

/** Each adds someone to the same People list, so a few at a time. */
const answersAtOnce = 5;

/**
 * Answers people as the team sorted them. Each is checked and written on
 * their own: someone a teammate moved or answered meanwhile is left as they
 * are, and one who cannot be let in yet never holds up the rest. The team's
 * note stays as it reads now.
 * @param {CallableRequest<unknown>} request The people, and the pile the
 *   manager saw each in.
 * @param {OrganizerApplicationDeps} deps What the handler reads and writes
 *   through.
 * @return {Promise<object>} What became of each person, in order.
 */
export async function answerOrganizerApplicationsHandler(
  request: CallableRequest<unknown>,
  deps: OrganizerApplicationDeps = organizerApplicationDeps,
): Promise<AnswerOrganizerApplicationsCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    AnswerOrganizerApplicationsCallablePayload
  >(request, validateAnswerOrganizerApplicationsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "answerOrganizerApplications",
    answerRateLimit);
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid,
    need: "guests"});
  const initialSourceCoverage = data.applications.some((move) =>
    move.pile === "letIn") ? await resolveOrganizerAudienceCoverage({
      db, organizerId: data.organizerId, storedCoverage: null}) : "partial";
  const answer = (move: Move) => db.runTransaction(
    async (tx): Promise<Outcome> => {
      const ref = db.collection("organizerApplications")
        .doc(move.applicationId);
      const application = (await tx.get(ref)).data() as
        OrganizerApplicationDocument | undefined;
      if (!application || application.organizerId !== data.organizerId ||
          application.reviewStatus === "withdrawn") return "unavailable";
      if (!waitsForAnswer(application)) return "answered";
      if (openApplicationPile(application) !== move.pile) return "moved";
      const access = await organizerApplicationAccess({db, application,
        applicationId: move.applicationId, transaction: tx});
      if (access.accessState === "revokedParticipantGrant") {
        return "unavailable";
      }
      await writeApplicationAnswer({db, tx, ref, application, access,
        actorUid, now: deps.timestamp(), initialSourceCoverage,
        reviewStatus: move.pile === "letIn" ? "approved" : "declined",
        reviewNote: application.reviewNote,
        identitySecret: deps.identitySecret});
      return "sent";
    }).catch((error) => refusal(error, move));
  const applications:
    AnswerOrganizerApplicationsCallableResponse["applications"] = [];
  for (let start = 0; start < data.applications.length;
    start += answersAtOnce) {
    applications.push(...await Promise.all(
      data.applications.slice(start, start + answersAtOnce)
        .map(async (move) => ({applicationId: move.applicationId,
          outcome: await answer(move)}))));
  }
  return {organizerId: data.organizerId, applications};
}

/** Why one person was not answered; the rest still are. */
function refusal(error: unknown, move: Move): Outcome {
  const reason = error instanceof HttpsError ?
    (error.details as {reason?: unknown} | undefined)?.reason : undefined;
  if (reason === contactMissing) return "noContact";
  if (reason === duplicateContacts) return "duplicate";
  logger.warn("organizer_application_answer_failed",
    {applicationId: move.applicationId, pile: move.pile,
      code: error instanceof HttpsError ? error.code : "internal"});
  return "failed";
}

export const answerOrganizerApplications = callableWithSecrets(
  [organizerContactIdentityKey],
  {timeoutSeconds: 120, maxInstances: 20},
  {
    name: "answerOrganizerApplications",
    policy: organizerManagers,
    input: validateAnswerOrganizerApplicationsCallablePayload,
    handler: (request) => answerOrganizerApplicationsHandler(request),
  },
);
