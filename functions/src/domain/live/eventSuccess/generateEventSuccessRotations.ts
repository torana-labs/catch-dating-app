import {loadOrganizerMeetingHistory} from "./organizerMeetingHistory";
import {contestProgressionFor, eventRunSettingsFor} from
  "../../formats/eventRunSettings";
import {
  DOUBLES_BENCH_NOTE,
  doublesRoundsFromPlannedRounds,
  isDoublesCourt,
} from "../../formats/doublesSlots";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import type {
  OrganizerEventSuccessLayoutDocument,
} from
  "../../../platform/generated/firestoreAdminTypes";
import {requireAuth} from "../../../platform/access/auth";
import type {PrepareEventSuccessRotationDraftCallablePayload} from
  "../../../platform/generated/prepareEventSuccessRotationDraftCallablePayload";
import type {OverrideEventSuccessRotationsCallablePayload} from
  "../../../platform/generated/overrideEventSuccessRotationsCallablePayload";
import {
  validatePrepareEventSuccessRotationDraftCallablePayload,
} from
  "../../../platform/generated/validators/prepareEventSuccessRotationDraftInput";
import {
  validateOverrideEventSuccessRotationsCallablePayload,
} from
  "../../../platform/generated/validators/overrideEventSuccessRotationsInput";
import {
  requireDoc,
  validateCallableWithAjv,
} from "../../../platform/callables/validation";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {normalizeEventIdPayload} from "../../events/eventPayloadNormalization";
import {requireScheduledEvent,
  type ScheduledEventDocument} from "../../events/configuredEvent";
import {
  assignmentPairKey,
  OptimizedPair,
  runAssignmentEngine,
  type AssignmentHistoryInput,
} from "./assignmentOptimizer";
import {normalizeAssignmentConstraints} from "./assignmentConstraints";
import {
  AssignmentTopology,
  EventSuccessResourceLabelId,
  EventSuccessUnitKind,
  assertPairRotationTopology,
  resolveAssignmentTopology,
  resolveRotationIntervalMinutes,
  resolveSequenceConcurrentUnits,
  rotationRoundCountForDuration,
} from "../../formats/assignmentTopology";
import {
  CompatibilitySignal,
  QuestionnaireScoringMode,
  scoreDatingCompatibilityPair,
  scoreQuestionnaireObjectivePair,
} from "./compatibilityPolicy";
import {
  EventSuccessCompatibilityPolicy,
  EventSuccessMatchingObjective,
  eventSuccessPrimitivesFor,
  eventSuccessVariableResolutionFor,
} from "../../formats/formatPrimitives";
import {
  AssignmentPrimitiveStructureConfig,
  engineInputsForPlan,
  type StructureConfigEngineInputs,
} from "./assignmentPrimitiveControls";
import type {EventRunSettings} from
  "../../formats/eventRunSettings";
import {ROTATIONS_KIND, loadGroupingContext, loadGroupingGuests,
  planUsesModule, type GroupingGuest} from "./groupingInputs";
import {assignmentFeaturePairAdjustment,
  buildAssignmentFeatureScoringContext} from "./assignmentFeatureScoring";
import type {GroupingRuleResult} from "./groupingResults";
import {describeGroupingResults, groupingAssignmentId,
  groupingEngineInputs, loadGroupingFeatures,
  rotationFairness, stampFeatureAudit, type GroupingEngineInputs,
  type MatchingPlan, type RotationFairness} from "./groupingPlan";
import {saveGroupingDraft} from "./groupingWrites";
import {integerOr, nonNegativeInteger,
  staleLiveGuideError} from "./liveRevision";
import type {AssignmentFeatureAudit} from "./assignmentFeatureAudit";
import {
  applyEventSuccessSpatialLayout,
  deriveEventSuccessUnitProximity,
  loadSelectedEventSuccessLayout,
  resourceUnits,
} from "./spatialLayout";
import {buildEventSuccessSequenceSchedule} from "./sequenceScheduler";
import {eventManagers} from "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";

const COMPATIBILITY_QUESTIONNAIRE_MODULE_ID = "compatibility_questionnaire";
const ROUND_LENGTH_MINUTES = 15;

interface EventSuccessRotationsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  checkRateLimit?: typeof defaultCheckRateLimit;
  nowMillis?: () => number;
}

interface EventSuccessPlanDocument extends MatchingPlan {
  eventId?: string;
  organizerId?: string;
  selectedModuleIds?: unknown;
  runSettings?: EventRunSettings;
  compatibilityAffectsRanking?: unknown;
  liveControlRevision?: unknown;
  assignmentDraftRevision?: unknown;
  publishedRotationRoundIndex?: unknown;
  layoutId?: string | null;
  affinityConstraints?: Array<{
    aUid: string;
    bUid: string;
    value: "mustPair" | "mustSplit" | "avoidRepeat" | "neutral";
    scope: "thisRound" | "pinned";
  }>;
  spatialOverrides?: Array<{
    uid: string;
    targetPeerUid: string;
    layoutUnitId: string;
    scope: "thisRound" | "pinned";
  }>;
  structureConfig?: {
    unitKind?: unknown;
    unitSize?: unknown;
    unitCount?: unknown;
    rotationIntervalMinutes?: unknown;
    topology?: unknown;
    resourceCapacity?: unknown;
  } & AssignmentPrimitiveStructureConfig;
}

interface EventSuccessCompatibilityResponseDocument {
  uid?: string;
  eventId?: string;
  answerIds?: unknown;
}

interface RotationParticipant extends GroupingGuest {
  compatibilityAnswerIds: string[];
}

interface RotationPair {
  a: RotationParticipant;
  b: RotationParticipant;
  score: number;
  compatibility: CompatibilitySignal | "host_override";
  unitIndex?: number;
  resourceUnitId?: string;
  movementCost?: number;
  meetingIndex?: number;
  /** Doubles: the partnership across the net. */
  opponents?: [RotationParticipant, RotationParticipant];
  /** Doubles: which side of the court this partnership is on. */
  side?: 0 | 1;
}

interface RotationRound {
  roundIndex: number;
  pairs: RotationPair[];
}

type AssignmentWhyCode =
  "host_override" |
  "mutual_interest" |
  "one_way_interest" |
  "questionnaire_match" |
  "social_fallback" |
  "fresh_peer" |
  "repeat_peer" |
  "sit_out" |
  "pair_slot";

interface CourtTimeFairness extends RotationFairness {
  /** Minutes on court (or in a pair), for the court-time tally. */
  assignedMinutes: number;
  /** Minutes sitting out. */
  benchMinutes: number;
}

interface GeneratedRotationSlot {
  slotId?: string;
  roundIndex: number;
  label: string;
  startsAt: FirebaseFirestore.Timestamp;
  endsAt: FirebaseFirestore.Timestamp;
  peerUid: string;
  /** Doubles: the partner (same as peerUid, for older clients). */
  partnerUid?: string;
  /** Doubles: the two players across the net. */
  opponentUids?: string[];
  /** Doubles: the court, zero-based. */
  courtIndex?: number;
  unitKind?: EventSuccessUnitKind;
  unitIndex?: number;
  peerCount?: number;
  resourceUnitId?: string;
  compatibility: RotationPair["compatibility"];
  whySummary?: string;
  whyCodes?: AssignmentWhyCode[];
}

interface GeneratedSitOutSlot {
  roundIndex: number;
  label: string;
  startsAt: FirebaseFirestore.Timestamp;
  endsAt: FirebaseFirestore.Timestamp;
  /** Doubles: where the bench goes while sitting out. */
  benchNote?: typeof DOUBLES_BENCH_NOTE;
  whySummary: string;
  whyCodes: AssignmentWhyCode[];
}

interface GeneratedAssignment {
  eventId: string;
  organizerId: string;
  uid: string;
  moduleId: string;
  label: string;
  displayTitle: string;
  displaySubtitle: string;
  peerUids: string[];
  unitKind?: EventSuccessUnitKind;
  unitLabel?: string;
  layoutUnitId?: string;
  confirmedLayoutUnitId?: string | null;
  whySummary?: string;
  whyCodes?: AssignmentWhyCode[];
  rotationFairness?: CourtTimeFairness;
  rotationSlots: GeneratedRotationSlot[];
  sitOutSlots?: GeneratedSitOutSlot[];
  source: string;
  assignmentFeatureAudit?: AssignmentFeatureAudit;
  createdAt: FirebaseFirestore.FieldValue;
  updatedAt: FirebaseFirestore.FieldValue;
}

interface PreparedRotations {
  assignmentCount: number;
  roundCount: number;
  /** How each rule turned out; absent when the event has no rules. */
  ruleResults?: GroupingRuleResult[];
}

const defaultDeps: EventSuccessRotationsDeps = {
  firestore: () => admin.firestore(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit: defaultCheckRateLimit,
  nowMillis: () => Date.now(),
};

/**
 * Generates guided one-to-one rotation schedules for a hosted event.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {EventSuccessRotationsDeps} deps Injectable dependencies for tests.
 * @return {Promise<{assignmentCount: number, roundCount: number}>} Summary.
 */
export async function generateEventSuccessRotationsHandler(
  request: CallableRequest<unknown>,
  deps: EventSuccessRotationsDeps = defaultDeps
): Promise<PreparedRotations> {
  const uid = requireAuth(request);
  const payload =
    validateCallableWithAjv<PrepareEventSuccessRotationDraftCallablePayload>(
      request,
      validatePrepareEventSuccessRotationDraftCallablePayload,
      normalizeEventIdPayload
    );

  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "generateEventSuccessRotations", {
    maxRequests: 30, windowMs: 60 * 1000,
  });

  return prepareEventSuccessRotationDraft({
    eventId: payload.eventId,
    expectedRevision: payload.expectedRevision,
    managerUid: uid,
  }, deps);
}

/**
 * Pre-computes the next unpublished round and stores it in the Host-only
 * draft collection. This function is also used by the asynchronous plan
 * trigger after a publish; beat transitions never import or invoke it.
 * @param {object} input Preparation fence and optional manager authorization.
 * @param {EventSuccessRotationsDeps} deps Injectable dependencies for tests.
 * @return {Promise<object>} Prepared round summary.
 */
export async function prepareEventSuccessRotationDraft(
  input: {
    eventId: string;
    expectedRevision: number;
    managerUid?: string;
  },
  deps: EventSuccessRotationsDeps = defaultDeps
): Promise<PreparedRotations> {
  const db = deps.firestore();

  const {
    event,
    plan,
    rotationIntervalMinutes,
    questionnaireMode,
    structureInputs,
  } =
    await loadRotationEventContext(db, input.eventId, input.managerUid);
  const liveControlRevision = nonNegativeInteger(plan.liveControlRevision);
  if (liveControlRevision !== input.expectedRevision) {
    throw staleLiveGuideError();
  }
  const {participants, blockedPairs} =
    await loadEligibleRotationParticipants(
      db,
      input.eventId,
      questionnaireMode !== "icebreaker",
      deps.nowMillis?.() ?? Date.now(),
      plan.assignmentFeatureRules?.length ? 1000 : undefined,
      {inputs: structureInputs, atMillis: event.startTime.toMillis()}
    );
  const topology =
    rotationsTopology(plan, participants.length, rotationIntervalMinutes);
  const features = await loadGroupingFeatures({
    db, eventId: input.eventId, organizerId: event.organizerId, plan,
    guests: participants, topology, structure: structureInputs,
    eventStartMillis: event.startTime.toMillis(),
  });
  requireSupportedRotations(event, topology);
  const layout = await loadSelectedEventSuccessLayout(
    db,
    event.organizerId,
    plan
  );
  const history = await loadOrganizerMeetingHistory(
    db,
    event.organizerId,
    participants.map((participant) => participant.uid),
    deps.nowMillis?.() ?? Date.now()
  );
  const rounds = buildRotationRounds({
    ...groupingEngineInputs({
      event, plan, structure: structureInputs, guests: participants,
      blockedPairs, topology, features,
    }),
    history,
    eventStartMillis: event.startTime.toMillis(),
    eventEndMillis: event.endTime.toMillis(),
    rotationIntervalMinutes,
    questionnaireMode,
    layout,
  });
  const publishedRoundIndex = integerOr(
    plan.publishedRotationRoundIndex,
    -1
  );
  const targetRoundIndex = publishedRoundIndex + 1;
  const hasTargetRound = rounds.some(
    (round) => round.roundIndex === targetRoundIndex
  );
  const assignments = hasTargetRound ? buildAssignments({
    eventId: input.eventId,
    organizerId: event.organizerId,
    participants,
    rounds,
    eventStartMillis: event.startTime.toMillis(),
    rotationIntervalMinutes,
    resourceLabelId: topology.resourceCapacity?.resourceLabelId,
    source: "server_v1",
    now: deps.serverTimestamp(),
  }) : new Map<string, GeneratedAssignment>();
  applyEventSuccessSpatialLayout(
    assignments,
    layout,
    plan,
    targetRoundIndex
  );
  stampFeatureAudit(assignments, features);
  await saveGroupingDraft({
    db,
    eventId: input.eventId,
    kind: ROTATIONS_KIND,
    assignments,
    features,
    expectedRevision: input.expectedRevision,
    round: {published: publishedRoundIndex, target: targetRoundIndex},
    now: deps.serverTimestamp(),
  });

  return {
    assignmentCount: assignments.size,
    roundCount: rounds.length,
    ...await describeGroupingResults({
      db, features, guests: participants,
      groups: rounds.flatMap((round) =>
        round.pairs.map((pair) => [pair.a.uid, pair.b.uid])),
      noun: {one: "pair", many: "pairs"},
    }),
  };
}

export const generateEventSuccessRotations = callable({
  name: "generateEventSuccessRotations",
  policy: eventManagers,
  input: validatePrepareEventSuccessRotationDraftCallablePayload,
  handler: (request) => generateEventSuccessRotationsHandler(request),
});

/**
 * Applies host-authored guided rotation pairings for a hosted event.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {EventSuccessRotationsDeps} deps Injectable dependencies for tests.
 * @return {Promise<{assignmentCount: number, roundCount: number}>} Summary.
 */
export async function overrideEventSuccessRotationsHandler(
  request: CallableRequest<unknown>,
  deps: EventSuccessRotationsDeps = defaultDeps
): Promise<{assignmentCount: number; roundCount: number}> {
  const uid = requireAuth(request);
  const payload =
    validateCallableWithAjv<OverrideEventSuccessRotationsCallablePayload>(
      request,
      validateOverrideEventSuccessRotationsCallablePayload
    );

  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "overrideEventSuccessRotations", {
    maxRequests: 30, windowMs: 60 * 1000,
  });

  const {event, plan, rotationIntervalMinutes} =
    await loadRotationEventContext(db, payload.eventId, uid);
  const liveControlRevision = nonNegativeInteger(plan.liveControlRevision);
  if (liveControlRevision !== payload.expectedRevision) {
    throw staleLiveGuideError();
  }
  const {participants, blockedPairs} =
    await loadEligibleRotationParticipants(
      db,
      payload.eventId,
      false,
      deps.nowMillis?.() ?? Date.now()
    );
  const topology =
    rotationsTopology(plan, participants.length, rotationIntervalMinutes);
  requireSupportedRotations(event, topology);
  const layout = await loadSelectedEventSuccessLayout(
    db,
    event.organizerId,
    plan
  );
  const rounds = buildOverrideRounds({
    inputRounds: payload.rounds,
    participants,
    blockedPairs,
    eventStartMillis: event.startTime.toMillis(),
    eventEndMillis: event.endTime.toMillis(),
    rotationIntervalMinutes,
    concurrentUnits: topology.topology === "sequence" ?
      resolveSequenceConcurrentUnits(
        plan,
        participants.length,
        layout?.units.length ?? null
      ) :
      null,
    resourceUnitIds: sequenceResourceUnitIds({
      topology,
      layout,
      participantCount: participants.length,
    }),
  });
  const assignments = buildAssignments({
    eventId: payload.eventId,
    organizerId: event.organizerId,
    participants,
    rounds,
    eventStartMillis: event.startTime.toMillis(),
    rotationIntervalMinutes,
    resourceLabelId: topology.resourceCapacity?.resourceLabelId,
    source: "host_override_v1",
    now: deps.serverTimestamp(),
  });
  const publishedRoundIndex = integerOr(
    plan.publishedRotationRoundIndex,
    -1
  );
  const targetRoundIndex = publishedRoundIndex + 1;
  if (!rounds.some((round) => round.roundIndex === targetRoundIndex)) {
    throw new HttpsError("failed-precondition",
      "The override must include the next unpublished round.");
  }
  applyEventSuccessSpatialLayout(
    assignments,
    layout,
    plan,
    targetRoundIndex
  );
  await saveGroupingDraft({
    db,
    eventId: payload.eventId,
    kind: ROTATIONS_KIND,
    assignments,
    expectedRevision: payload.expectedRevision,
    round: {published: publishedRoundIndex, target: targetRoundIndex},
    now: deps.serverTimestamp(),
  });

  return {
    assignmentCount: assignments.size,
    roundCount: rounds.length,
  };
}

export const overrideEventSuccessRotations = callable({
  name: "overrideEventSuccessRotations",
  policy: eventManagers,
  input: validateOverrideEventSuccessRotationsCallablePayload,
  handler: (request) => overrideEventSuccessRotationsHandler(request),
});

/** Pairs always rotate, whatever unit the plan names. */
function rotationsTopology(
  plan: EventSuccessPlanDocument,
  guestCount: number,
  rotationIntervalMinutes: number
): AssignmentTopology {
  return {
    ...resolveAssignmentTopology(plan, guestCount, {
      defaultUnitKind: "pairs",
      defaultUnitSize: 2,
    }),
    rotationIntervalMinutes,
    rotationsEnabled: true,
  };
}

/** Refuses a format that cannot be played in this arrangement. */
function requireSupportedRotations(
  event: ScheduledEventDocument,
  topology: AssignmentTopology
): void {
  const {assignmentAlgorithm, compatibilityPolicy, matchingObjective} =
    eventSuccessPrimitivesFor(event.eventFormat);
  const resolution = eventSuccessVariableResolutionFor({
    assignmentAlgorithm,
    compatibilityPolicy,
    matchingObjective,
    topology: topology.topology ?? "set",
  });
  if (resolution.status === "unsupported") {
    throw new HttpsError("failed-precondition", resolution.reason);
  }
}

/**
 * Loads and authorizes the event-success guided rotation context.
 * @param {FirebaseFirestore.Firestore} db Firestore instance.
 * @param {string} eventId Event id.
 * @param {string} uid Requesting user id.
 * @return {Promise<object>} Authorized event context.
 */
async function loadRotationEventContext(
  db: FirebaseFirestore.Firestore,
  eventId: string,
  uid?: string
): Promise<{
  event: ScheduledEventDocument;
  plan: EventSuccessPlanDocument;
  rotationIntervalMinutes: number;
  questionnaireMode: QuestionnaireScoringMode;
  structureInputs: StructureConfigEngineInputs;
}> {
  const context = await loadGroupingContext<EventSuccessPlanDocument>({
    db, eventId, kind: ROTATIONS_KIND, managerUid: uid,
  });
  const event = requireScheduledEvent(context.event);
  const {plan} = context;
  assertPairRotationTopology(plan);
  const structureInputs = engineInputsForPlan(plan, event.eventFormat);
  if (contestProgressionFor(eventRunSettingsFor(plan, event.eventFormat))) {
    throw new HttpsError("failed-precondition",
      "This event runs as matches or stage turns, so it has no rounds.");
  }

  return {
    event,
    plan,
    rotationIntervalMinutes:
      resolveRotationIntervalMinutes(plan) ?? ROUND_LENGTH_MINUTES,
    questionnaireMode:
      planUsesModule(
        plan.selectedModuleIds,
        COMPATIBILITY_QUESTIONNAIRE_MODULE_ID
      ) && plan.compatibilityAffectsRanking === true ?
        "light" :
        "icebreaker",
    structureInputs,
  };
}

/**
 * Loads eligible, opt-in participants and current safety block edges.
 * @param {FirebaseFirestore.Firestore} db Firestore instance.
 * @param {string} eventId Event id.
 * @param {boolean} compatibilityAffectsRanking Whether answers can rank pairs.
 * @param {number} nowMillis Current time for presence checks.
 * @param {number} maxEntries Optional roster cap.
 * @param {object} attributeProjection Structure inputs that may opt gender or
 * age band into the engine attributes; absent for host overrides, which never
 * run the engine.
 * @return {Promise<object>} Eligible participants and blocked pair keys.
 */
async function loadEligibleRotationParticipants(
  db: FirebaseFirestore.Firestore,
  eventId: string,
  compatibilityAffectsRanking: boolean,
  nowMillis: number,
  maxEntries?: number,
  attributeProjection?: {
    inputs: StructureConfigEngineInputs;
    atMillis: number;
  }
): Promise<{
  participants: RotationParticipant[];
  blockedPairs: Set<string>;
}> {
  const {guests, blockedPairs} = await loadGroupingGuests({
    db,
    eventId,
    kind: ROTATIONS_KIND,
    nowMillis,
    maxEntries,
    attributes: attributeProjection,
  });
  let participants = guests.map((guest): RotationParticipant => ({
    ...guest,
    compatibilityAnswerIds: [],
  }));
  if (compatibilityAffectsRanking) {
    const answerIdsByUid = await fetchCompatibilityAnswerIdsByUid(db, eventId);
    participants = participants.map((participant) => ({
      ...participant,
      compatibilityAnswerIds: answerIdsByUid.get(participant.uid) ?? [],
    }));
  }
  return {participants, blockedPairs};
}

/**
 * Loads attendee questionnaire answers for optional ranking boosts.
 * @param {FirebaseFirestore.Firestore} db Firestore instance.
 * @param {string} eventId Event id.
 * @return {Promise<Map<string, string[]>>} Answer ids keyed by uid.
 */
async function fetchCompatibilityAnswerIdsByUid(
  db: FirebaseFirestore.Firestore,
  eventId: string
): Promise<Map<string, string[]>> {
  const snap = await db
    .collection("eventSuccessCompatibilityResponses")
    .where("eventId", "==", eventId)
    .get();
  const answerIdsByUid = new Map<string, string[]>();
  for (const doc of snap.docs) {
    const response = requireDoc<EventSuccessCompatibilityResponseDocument>(doc,
      "EventSuccessCompatibilityResponseDocument");
    if (
      typeof response.uid !== "string" ||
      response.uid.length === 0 ||
      !Array.isArray(response.answerIds)
    ) {
      continue;
    }
    answerIdsByUid.set(
      response.uid,
      response.answerIds.filter((answerId) => typeof answerId === "string")
    );
  }
  return answerIdsByUid;
}

/** Returns stable physical resource ids in traversal order. */
function sequenceResourceUnitIds(params: {
  topology: AssignmentTopology;
  layout: OrganizerEventSuccessLayoutDocument | null;
  participantCount: number;
}): string[] {
  if (params.topology.topology !== "sequence") return [];
  const concurrentUnits = resolveSequenceConcurrentUnits({
    structureConfig: {
      resourceCapacity: params.topology.resourceCapacity,
    },
  }, params.participantCount, params.layout?.units.length ?? null);
  return resourceUnits(params.layout, concurrentUnits,
    params.topology.resourceCapacity?.resourceLabelId).map(({id}) => id);
}

/** Scores explainability metadata without changing round-robin ordering. */
function sequencePairCompatibility(params: {
  a: RotationParticipant;
  b: RotationParticipant;
  questionnaireMode: QuestionnaireScoringMode;
  compatibilityPolicy: EventSuccessCompatibilityPolicy;
  matchingObjective: EventSuccessMatchingObjective;
}): Pick<RotationPair, "score" | "compatibility"> {
  if (params.compatibilityPolicy === "mutualInterestOnly") {
    const result = scoreDatingCompatibilityPair(params.a, params.b, {
      questionnaireMode: "off",
      allowOrientationFallback: true,
    });
    return {score: result.score, compatibility: result.compatibility};
  }
  if (
    params.compatibilityPolicy === "questionnaireClueOnly" &&
    (params.questionnaireMode === "light" ||
      params.questionnaireMode === "strong") &&
    (params.matchingObjective === "affinity" ||
      params.matchingObjective === "novelty")
  ) {
    const result = scoreQuestionnaireObjectivePair(
      params.a,
      params.b,
      params.matchingObjective
    );
    return {score: result.score, compatibility: result.compatibility};
  }
  return {score: 0, compatibility: "social"};
}

/**
 * Builds scored, non-repeating rotation rounds.
 * @param {object} params The engine request, plus the event's timing.
 * @return {RotationRound[]} Pairings by round.
 */
function buildRotationRounds(params: GroupingEngineInputs<
  RotationParticipant
> & {
  eventStartMillis: number;
  eventEndMillis: number;
  rotationIntervalMinutes: number;
  questionnaireMode: QuestionnaireScoringMode;
  layout: OrganizerEventSuccessLayoutDocument | null;
  /** Prior meetings (e.g. this organiser's recent events) to avoid. */
  history?: AssignmentHistoryInput;
}): RotationRound[] {
  if (params.participants.length < 2) return [];
  const requestedRounds = rotationRoundCountForDuration({
    eventStartMillis: params.eventStartMillis,
    eventEndMillis: params.eventEndMillis,
    rotationIntervalMinutes: params.rotationIntervalMinutes,
  });
  if (isDoublesCourt(params.topology.resourceCapacity?.seatsPerUnit)) {
    return buildDoublesRotationRounds(params, requestedRounds);
  }
  if (params.topology.topology === "sequence") {
    const constraints = normalizeAssignmentConstraints(
      params.constraints,
      params.rotationIntervalMinutes
    );
    const resourceUnitIds = sequenceResourceUnitIds({
      topology: params.topology,
      layout: params.layout,
      participantCount: params.participants.length,
    });
    const blockedPairKeys = new Set([
      ...params.blockedPairs,
      ...constraints.keepApartPairs,
    ]);
    const priorityPairKeys = new Set([
      ...constraints.keepTogetherPairs,
      ...constraints.requestedRepeatPairs,
    ]);
    const answers = params.softFeatures === undefined ? undefined :
      buildAssignmentFeatureScoringContext({...params.softFeatures,
        eligibleUids: params.participants.map(({uid}) => uid)});
    const schedule = buildEventSuccessSequenceSchedule({
      participants: params.participants,
      roundLimit: requestedRounds,
      concurrentUnits: resourceUnitIds.length,
      resourceUnitIds,
      unitProximity: params.layout === null ?
        [] :
        deriveEventSuccessUnitProximity(params.layout.units),
      blockedPairKeys,
      priorityPairKeys,
      pairScore: (a, b) =>
        assignmentFeaturePairAdjustment(answers, a.uid, b.uid),
      exclusionMinutesByUid: constraints.exclusionMinutesByUid,
      exclusionIntervalMinutes: constraints.exclusionIntervalMinutes,
      maxPairMeetings: params.rotationPolicy?.repeatStrategy ===
        "allowWhenExhausted" ?
        params.rotationPolicy.maxPairMeetings :
        1,
    });
    return schedule.rounds.map((round) => ({
      roundIndex: round.roundIndex,
      pairs: round.matches.map((match) => ({
        a: match.a,
        b: match.b,
        ...sequencePairCompatibility({
          a: match.a,
          b: match.b,
          questionnaireMode: params.questionnaireMode,
          compatibilityPolicy: params.compatibilityPolicy,
          matchingObjective: params.matchingObjective,
        }),
        unitIndex: match.unitIndex,
        resourceUnitId: match.resourceUnitId,
        movementCost: match.movementCost,
        meetingIndex: match.meetingIndex,
      })),
    }));
  }
  const maxRounds = params.participants.length % 2 === 0 ?
    params.participants.length - 1 :
    params.participants.length;
  const roundCount = params.rotationPolicy?.repeatStrategy ===
    "allowWhenExhausted" ?
    requestedRounds :
    Math.min(requestedRounds, maxRounds);
  return runAssignmentEngine({
    participants: params.participants,
    blockedPairs: params.blockedPairs,
    topology: {
      ...params.topology,
      topology: params.topology.topology ?? "set",
    },
    assignmentAlgorithm: params.assignmentAlgorithm,
    compatibilityPolicy: params.compatibilityPolicy,
    matchingObjective: params.matchingObjective,
    questionnaireMode: params.questionnaireMode,
    rotationRoundCount: roundCount,
    allowOrientationFallback: true,
    constraints: params.constraints,
    rotationPolicy: params.rotationPolicy,
    softFeatures: params.softFeatures,
    // Cover objectives are withheld here: any objective routes the request
    // to the shape planner, whose count-based pair units leave an odd roster
    // with a solo unit and no pair rounds. Balance and cluster still apply
    // through `constraints`; the arrival-group policy applies whenever the
    // planner runs (docs/assignment_engine.md, Structure controls).
    arrivalGroupPolicy: params.arrivalGroupPolicy,
    // Only when someone here met before at this organiser's events; the
    // engine routes a request with history to the shape planner.
    ...(params.history === undefined ? {} : {history: params.history}),
  }).rotationRounds.map((round) => ({
    roundIndex: round.roundIndex,
    pairs: round.pairs.map(toRotationPair),
  }));
}

/**
 * Builds host-authored rotation rounds after safety and eligibility checks.
 * @param {object} params Override inputs.
 * @param {Array<object>} params.inputRounds Host-authored rounds.
 * @param {RotationParticipant[]} params.participants Eligible participants.
 * @param {Set<string>} params.blockedPairs Blocked pair keys.
 * @param {number} params.eventStartMillis Event start time in millis.
 * @param {number} params.eventEndMillis Event end time in millis.
 * @param {number} params.rotationIntervalMinutes Round length in minutes.
 * @return {RotationRound[]} Validated host-authored rounds.
 */
function buildOverrideRounds(params: {
  inputRounds: OverrideEventSuccessRotationsCallablePayload["rounds"];
  participants: RotationParticipant[];
  blockedPairs: Set<string>;
  eventStartMillis: number;
  eventEndMillis: number;
  rotationIntervalMinutes: number;
  concurrentUnits: number | null;
  resourceUnitIds: string[];
}): RotationRound[] {
  const maxRoundCount = rotationRoundCountForDuration({
    eventStartMillis: params.eventStartMillis,
    eventEndMillis: params.eventEndMillis,
    rotationIntervalMinutes: params.rotationIntervalMinutes,
  });
  const participantsByUid = new Map(
    params.participants.map((participant) => [participant.uid, participant])
  );
  const seenRoundIndexes = new Set<number>();
  const rounds: RotationRound[] = [];

  for (const inputRound of params.inputRounds) {
    if (seenRoundIndexes.has(inputRound.roundIndex)) {
      throw new HttpsError("invalid-argument",
        "Each rotation round can be overridden only once.");
    }
    seenRoundIndexes.add(inputRound.roundIndex);
    if (inputRound.roundIndex >= maxRoundCount) {
      throw new HttpsError("invalid-argument",
        "Rotation round is outside the event duration.");
    }

    const usedInRound = new Set<string>();
    const pairs: RotationPair[] = [];
    for (const pairing of inputRound.pairings) {
      if (pairing.uidA === pairing.uidB) {
        throw new HttpsError("invalid-argument",
          "A participant cannot be paired with themselves.");
      }
      const participantA = participantsByUid.get(pairing.uidA);
      const participantB = participantsByUid.get(pairing.uidB);
      if (participantA === undefined || participantB === undefined) {
        throw new HttpsError("failed-precondition",
          "One or more attendees are no longer eligible for rotations.");
      }
      if (usedInRound.has(pairing.uidA) || usedInRound.has(pairing.uidB)) {
        throw new HttpsError("invalid-argument",
          "A participant can have only one partner per round.");
      }
      const pairKey = assignmentPairKey(pairing.uidA, pairing.uidB);
      if (params.blockedPairs.has(pairKey)) {
        throw new HttpsError("failed-precondition",
          "Blocked attendees cannot be paired.");
      }
      usedInRound.add(pairing.uidA);
      usedInRound.add(pairing.uidB);
      const unitIndex = pairs.length;
      pairs.push({
        a: participantA,
        b: participantB,
        score: 0,
        compatibility: "host_override",
        ...(params.concurrentUnits === null ? {} : {
          unitIndex,
          resourceUnitId: params.resourceUnitIds[unitIndex],
        }),
      });
    }
    if (
      params.concurrentUnits !== null &&
      pairs.length > params.concurrentUnits
    ) {
      throw new HttpsError(
        "failed-precondition",
        "This round exceeds the configured simultaneous resource capacity."
      );
    }
    if (pairs.length > 0) {
      rounds.push({roundIndex: inputRound.roundIndex, pairs});
    }
  }

  if (rounds.length === 0) {
    throw new HttpsError("invalid-argument",
      "Add at least one rotation pair.");
  }

  return rounds.sort((a, b) => a.roundIndex - b.roundIndex);
}

/**
 * Converts optimizer pair metadata into persisted rotation pair shape.
 * @param {OptimizedPair<RotationParticipant>} pair Optimizer pair.
 * @return {RotationPair} Scored pair.
 */
function toRotationPair(
  pair: OptimizedPair<RotationParticipant>
): RotationPair {
  return {
    a: pair.a,
    b: pair.b,
    score: pair.score,
    compatibility: pair.compatibility,
  };
}

/**
 * Plans doubles courts with the assignment engine: two partnerships per
 * court, a fair bench, and no repeated partner until every pairing is used.
 * Each partnership becomes one rotation pair that names its opponents.
 * @param {object} params Rotation inputs (see buildRotationRounds).
 * @param {number} requestedRounds Rounds that fit the event.
 * @return {RotationRound[]} Partnerships by round.
 */
function buildDoublesRotationRounds(
  params: Parameters<typeof buildRotationRounds>[0],
  requestedRounds: number
): RotationRound[] {
  if (requestedRounds <= 0) return [];
  const result = runAssignmentEngine({
    participants: params.participants,
    blockedPairs: params.blockedPairs,
    topology: {...params.topology, topology: "set"},
    assignmentAlgorithm: params.assignmentAlgorithm,
    compatibilityPolicy: params.compatibilityPolicy,
    matchingObjective: params.matchingObjective,
    questionnaireMode: params.questionnaireMode,
    rotationRoundCount: requestedRounds,
    allowOrientationFallback: true,
    constraints: params.constraints,
    rotationPolicy: params.rotationPolicy,
    softFeatures: params.softFeatures,
    attributeObjectives: params.attributeObjectives,
    arrivalGroupPolicy: params.arrivalGroupPolicy,
    history: params.history,
    seed: params.softFeatures?.eventId,
  });
  return doublesRoundsFromPlannedRounds(result.plannedRounds)
    .filter((round) => round.partnerships.length > 0)
    .map((round) => ({
      roundIndex: round.roundIndex,
      pairs: round.partnerships.map((partnership) => ({
        a: partnership.a,
        b: partnership.b,
        score: 0,
        compatibility: "social" as const,
        unitIndex: partnership.unitIndex,
        opponents: partnership.opponents,
        side: partnership.side,
      })),
    }));
}

/**
 * Builds assignment documents from rotation rounds.
 * @param {object} params Assignment inputs.
 * @param {string} params.eventId Event id.
 * @param {string} params.organizerId Club id.
 * @param {Array<object>} params.participants Participants.
 * @param {Array<object>} params.rounds Rotation rounds.
 * @param {number} params.eventStartMillis Event start time in millis.
 * @param {number} params.rotationIntervalMinutes Round length in minutes.
 * @param {string} params.source Assignment source.
 * @param {FirebaseFirestore.FieldValue} params.now Server timestamp.
 * @return {Map<string, GeneratedAssignment>} Assignment docs by id.
 */
function buildAssignments(params: {
  eventId: string;
  organizerId: string;
  participants: RotationParticipant[];
  rounds: RotationRound[];
  eventStartMillis: number;
  rotationIntervalMinutes: number;
  resourceLabelId?: EventSuccessResourceLabelId;
  source: string;
  now: FirebaseFirestore.FieldValue;
}): Map<string, GeneratedAssignment> {
  const slotsByUid = new Map<string, GeneratedRotationSlot[]>(
    params.participants.map((participant) => [participant.uid, []])
  );
  const sitOutSlotsByUid = new Map<string, GeneratedSitOutSlot[]>(
    params.participants.map((participant) => [participant.uid, []])
  );
  const seenPeersByUid = new Map<string, Set<string>>(
    params.participants.map((participant) => [participant.uid, new Set()])
  );
  params.rounds.forEach((round) => {
    const startsAt = admin.firestore.Timestamp.fromMillis(
      params.eventStartMillis +
        round.roundIndex * params.rotationIntervalMinutes * 60000
    );
    const endsAt = admin.firestore.Timestamp.fromMillis(
      startsAt.toMillis() + params.rotationIntervalMinutes * 60000
    );
    const usedUids = new Set<string>();
    for (const [pairIndex, pair] of round.pairs.entries()) {
      const unitIndex = pair.unitIndex ?? pairIndex;
      const label = rotationSlotLabel(
        round.roundIndex,
        params.resourceLabelId,
        unitIndex
      );
      const repeatedForA =
        seenPeersByUid.get(pair.a.uid)?.has(pair.b.uid) === true;
      const repeatedForB =
        seenPeersByUid.get(pair.b.uid)?.has(pair.a.uid) === true;
      const slotA: GeneratedRotationSlot = {
        slotId: rotationSlotId(round.roundIndex, unitIndex, pair.side),
        roundIndex: round.roundIndex,
        label,
        startsAt,
        endsAt,
        peerUid: pair.b.uid,
        ...doublesSlotFields(pair, pair.b.uid),
        unitKind: "pairs" as const,
        unitIndex,
        peerCount: pair.opponents === undefined ? 1 : 3,
        ...(pair.resourceUnitId === undefined ? {} : {
          resourceUnitId: pair.resourceUnitId,
        }),
        compatibility: pair.compatibility,
        whySummary: rotationWhySummary({
          compatibility: pair.compatibility,
          peerLabel: "partner",
          source: params.source,
          repeatedPeer: repeatedForA,
        }),
        whyCodes: rotationWhyCodes({
          compatibility: pair.compatibility,
          source: params.source,
          repeatedPeer: repeatedForA,
        }),
      };
      const slotB: GeneratedRotationSlot = {
        slotId: rotationSlotId(round.roundIndex, unitIndex, pair.side),
        roundIndex: round.roundIndex,
        label,
        startsAt,
        endsAt,
        peerUid: pair.a.uid,
        ...doublesSlotFields(pair, pair.a.uid),
        unitKind: "pairs" as const,
        unitIndex,
        peerCount: pair.opponents === undefined ? 1 : 3,
        ...(pair.resourceUnitId === undefined ? {} : {
          resourceUnitId: pair.resourceUnitId,
        }),
        compatibility: pair.compatibility,
        whySummary: rotationWhySummary({
          compatibility: pair.compatibility,
          peerLabel: "partner",
          source: params.source,
          repeatedPeer: repeatedForB,
        }),
        whyCodes: rotationWhyCodes({
          compatibility: pair.compatibility,
          source: params.source,
          repeatedPeer: repeatedForB,
        }),
      };
      slotsByUid.get(pair.a.uid)?.push(slotA);
      slotsByUid.get(pair.b.uid)?.push(slotB);
      seenPeersByUid.get(pair.a.uid)?.add(pair.b.uid);
      seenPeersByUid.get(pair.b.uid)?.add(pair.a.uid);
      usedUids.add(pair.a.uid);
      usedUids.add(pair.b.uid);
    }
    const doubles = round.pairs.some((pair) => pair.opponents !== undefined);
    for (const participant of params.participants) {
      if (usedUids.has(participant.uid)) continue;
      sitOutSlotsByUid.get(participant.uid)?.push({
        roundIndex: round.roundIndex,
        label: `Round ${round.roundIndex + 1}`,
        startsAt,
        endsAt,
        ...(doubles ? {benchNote: DOUBLES_BENCH_NOTE} : {}),
        whySummary: doubles ?
          "Sitting out this round to share court time. Mix in the " +
            "common area." :
          "Planned break to keep rotation counts fair.",
        whyCodes: ["sit_out"],
      });
    }
  });

  const assignments = new Map<string, GeneratedAssignment>();
  for (const [uid, slots] of slotsByUid.entries()) {
    const sitOutSlots = sitOutSlotsByUid.get(uid) ?? [];
    if (slots.length === 0 && sitOutSlots.length === 0) continue;
    const peerUids = [...new Set(slots.flatMap((slot) => [
      slot.peerUid,
      ...(slot.opponentUids ?? []),
    ]))].sort();
    const fairness: CourtTimeFairness = {
      ...rotationFairness(
        slots.map((slot) => [slot.peerUid]), sitOutSlots.length),
      assignedMinutes: slots.length * params.rotationIntervalMinutes,
      benchMinutes: sitOutSlots.length * params.rotationIntervalMinutes,
    };
    const breakLabel = sitOutSlots.length === 0 ?
      "" :
      ` · ${sitOutSlots.length} ` +
        `break${sitOutSlots.length === 1 ? "" : "s"}`;
    const docId = groupingAssignmentId(ROTATIONS_KIND, params.eventId, uid);
    assignments.set(docId, {
      eventId: params.eventId,
      organizerId: params.organizerId,
      uid,
      moduleId: ROTATIONS_KIND.moduleId,
      label: "Guided rotations",
      displayTitle: `${slots.length} guided rotations`,
      displaySubtitle: `${params.rotationIntervalMinutes} min each · ` +
        `${peerUids.length} ${peerUids.length === 1 ? "person" : "people"}` +
        breakLabel,
      peerUids,
      unitKind: "pairs",
      unitLabel: "Guided rotations",
      whySummary: `${slots.length} partner rounds with ` +
        `${peerUids.length} unique ${peerUids.length === 1 ?
          "person" :
          "people"}.`,
      whyCodes: [...new Set([
        ...slots.flatMap((slot) => slot.whyCodes ?? []),
        ...sitOutSlots.flatMap((slot) => slot.whyCodes),
      ])],
      rotationFairness: fairness,
      rotationSlots: slots,
      ...(sitOutSlots.length > 0 ? {sitOutSlots} : {}),
      source: params.source,
      createdAt: params.now,
      updatedAt: params.now,
    });
  }
  return assignments;
}

function rotationSlotLabel(
  roundIndex: number,
  resourceLabelId: EventSuccessResourceLabelId | undefined,
  unitIndex: number
): string {
  const round = `Round ${roundIndex + 1}`;
  if (resourceLabelId === undefined) return round;
  const resource = resourceLabelId.charAt(0).toUpperCase() +
    resourceLabelId.slice(1);
  return `${round} · ${resource} ${unitIndex + 1}`;
}

/**
 * Builds a short reason summary for a rotation slot.
 * @param {object} params Slot metadata inputs.
 * @return {string} Human-readable slot reason.
 */
function rotationWhySummary(params: {
  compatibility: RotationPair["compatibility"];
  peerLabel: string;
  source: string;
  repeatedPeer: boolean;
}): string {
  if (params.source === "host_override_v1") {
    return `Host override selected this ${params.peerLabel}.`;
  }
  const freshness = params.repeatedPeer ? "repeat" : "new";
  switch (params.compatibility) {
  case "mutual_interest":
    return `Matched with a ${freshness} ${params.peerLabel}.`;
  case "questionnaire_match":
    return `Matched with a ${freshness} ${params.peerLabel} by answers.`;
  case "one_way_interest":
    return `Fallback ${params.peerLabel} with one-way interest.`;
  case "social":
  default:
    return `Social fallback with a ${freshness} ${params.peerLabel}.`;
  }
}

/**
 * Builds machine-safe reason codes for a rotation slot.
 * @param {object} params Slot metadata inputs.
 * @return {AssignmentWhyCode[]} Stable reason codes.
 */
function rotationWhyCodes(params: {
  compatibility: RotationPair["compatibility"];
  source: string;
  repeatedPeer: boolean;
}): AssignmentWhyCode[] {
  const codes: AssignmentWhyCode[] = [
    "pair_slot",
    params.repeatedPeer ? "repeat_peer" : "fresh_peer",
  ];
  if (params.source === "host_override_v1") {
    codes.push("host_override");
  } else {
    switch (params.compatibility) {
    case "mutual_interest":
      codes.push("mutual_interest");
      break;
    case "questionnaire_match":
      codes.push("questionnaire_match");
      break;
    case "one_way_interest":
      codes.push("one_way_interest");
      break;
    case "social":
    default:
      codes.push("social_fallback");
      break;
    }
  }
  return [...new Set(codes)];
}

/**
 * The stable slot id: one per pair, or one per side of a doubles court.
 * @param {number} roundIndex Round.
 * @param {number} unitIndex Pair or court index.
 * @param {0 | 1 | undefined} side Doubles side, when doubles.
 * @return {string} Slot id.
 */
function rotationSlotId(
  roundIndex: number,
  unitIndex: number,
  side: 0 | 1 | undefined
): string {
  return side === undefined ?
    `round-${roundIndex}-pair-${unitIndex}` :
    `round-${roundIndex}-court-${unitIndex}-side-${side}`;
}

/**
 * Doubles fields for one player's slot: partner, opponents and court.
 * @param {RotationPair} pair The player's partnership.
 * @param {string} partnerUid The player's partner.
 * @return {object} Fields to spread into the slot; empty for one-on-one games.
 */
function doublesSlotFields(
  pair: RotationPair,
  partnerUid: string
): Pick<GeneratedRotationSlot, "partnerUid" | "opponentUids" |
  "courtIndex"> {
  if (pair.opponents === undefined) return {};
  return {
    partnerUid,
    opponentUids: pair.opponents.map((opponent) => opponent.uid),
    courtIndex: pair.unitIndex,
  };
}

