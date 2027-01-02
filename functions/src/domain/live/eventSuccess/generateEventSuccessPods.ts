import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import type {
  EventDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {requireAuth} from "../../../platform/access/auth";
import type {PrepareEventSuccessGroupsCallablePayload} from
  "../../../platform/generated/prepareEventSuccessGroupsCallablePayload";
import type {OverrideEventSuccessGroupsCallablePayload} from
  "../../../platform/generated/overrideEventSuccessGroupsCallablePayload";
import {
  validatePrepareEventSuccessGroupsCallablePayload,
} from "../../../platform/generated/validators/prepareEventSuccessGroupsInput";
import {
  validateOverrideEventSuccessGroupsCallablePayload,
} from
  "../../../platform/generated/validators/overrideEventSuccessGroupsInput";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {normalizeEventIdPayload} from "../../events/eventPayloadNormalization";
import {
  assignmentPairKey,
  OptimizedGroup,
  OptimizedRotationRound,
  runAssignmentEngine,
} from "./assignmentOptimizer";
import {
  AssignmentTopology,
  EventSuccessUnitKind,
  resolveAssignmentTopology,
  rotationRoundCountForDuration,
  unitLabel,
  unitSingularLabel,
  unitSubtitle,
} from "../../formats/assignmentTopology";
import {
  eventSuccessPrimitivesFor,
} from "../../formats/formatPrimitives";
import {
  AssignmentPrimitiveStructureConfig,
  engineInputsForPlan,
} from "./assignmentPrimitiveControls";
import type {EventRunSettings} from
  "../../formats/eventRunSettings";
import {GROUPS_KIND, loadGroupingContext, loadGroupingGuests,
  type GroupingGuest} from "./groupingInputs";
import type {GroupingRuleResult} from "./groupingResults";
import {describeGroupingResults, groupingAssignmentId,
  groupingEngineInputs, loadGroupingFeatures,
  rotationFairness, stampFeatureAudit, type GroupingEngineInputs,
  type GroupingFeatures, type MatchingPlan,
  type RotationFairness} from "./groupingPlan";
import {saveGroupingDraft, showGroupingNow} from "./groupingWrites";
import type {AssignmentFeatureAudit} from "./assignmentFeatureAudit";
import {
  applyEventSuccessSpatialLayout,
  loadSelectedEventSuccessLayout,
} from "./spatialLayout";
import {eventManagers} from "../../../platform/callables/policies";
import {callable} from "../../../platform/callables/callable";

const DEFAULT_TARGET_UNIT_SIZE = 5;

interface EventSuccessPodsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  checkRateLimit?: typeof defaultCheckRateLimit;
}

interface EventSuccessPlanDocument extends MatchingPlan {
  eventId?: string;
  organizerId?: string;
  selectedModuleIds?: unknown;
  runSettings?: EventRunSettings;
  entry?: EventRunSettings["entry"];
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
  } & AssignmentPrimitiveStructureConfig;
}

type GroupCompatibilitySignal =
  "mutual_interest" |
  "one_way_interest" |
  "questionnaire_match" |
  "social" |
  "mixed" |
  "host_override";

type AssignmentWhyCode =
  "host_override" |
  "mutual_interest" |
  "questionnaire_match" |
  "social_fallback" |
  "balanced_group" |
  "fresh_peer" |
  "repeat_peer" |
  "pair_slot" |
  "pod_slot" |
  "table_slot" |
  "team_slot" |
  "whole_group_slot";

interface GeneratedGroupRotationSlot {
  slotId?: string;
  roundIndex: number;
  label: string;
  unitLabel: string;
  unitKind?: EventSuccessUnitKind;
  unitIndex?: number;
  startsAt: FirebaseFirestore.Timestamp;
  endsAt: FirebaseFirestore.Timestamp;
  peerUids: string[];
  peerCount?: number;
  compatibility: GroupCompatibilitySignal;
  whySummary?: string;
  whyCodes?: AssignmentWhyCode[];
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
  unitIndex?: number;
  unitLabel?: string;
  layoutUnitId?: string;
  confirmedLayoutUnitId?: string | null;
  whySummary?: string;
  whyCodes?: AssignmentWhyCode[];
  rotationFairness?: RotationFairness;
  groupRotationSlots?: GeneratedGroupRotationSlot[];
  source: string;
  assignmentFeatureAudit?: AssignmentFeatureAudit;
  createdAt: FirebaseFirestore.FieldValue;
  updatedAt: FirebaseFirestore.FieldValue;
}

interface AssignmentGroup extends OptimizedGroup<GroupingGuest> {
  label?: string;
}

interface AssignmentGroupRound {
  roundIndex: number;
  groups: AssignmentGroup[];
}

interface BuiltPods {
  groups: AssignmentGroup[];
  groupRounds: AssignmentGroupRound[];
  podCount: number;
}

interface EventTiming {
  startMillis: number;
  endMillis: number;
}

const defaultDeps: EventSuccessPodsDeps = {
  firestore: () => admin.firestore(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  checkRateLimit: defaultCheckRateLimit,
};

/**
 * Generates deterministic V1 micro-pod assignment docs for a hosted event.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {EventSuccessPodsDeps} deps Injectable dependencies for tests.
 * @return {Promise<{assignmentCount: number, podCount: number}>} Summary.
 */
export async function generateEventSuccessPodsHandler(
  request: CallableRequest<unknown>,
  deps: EventSuccessPodsDeps = defaultDeps
): Promise<{
  assignmentCount: number;
  podCount: number;
  /** How each rule turned out; absent when the event has no rules. */
  ruleResults?: GroupingRuleResult[];
}> {
  const uid = requireAuth(request);
  const {eventId, expectedRevision} =
    validateCallableWithAjv<PrepareEventSuccessGroupsCallablePayload>(
      request,
      validatePrepareEventSuccessGroupsCallablePayload,
      normalizeEventIdPayload
    );

  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "generateEventSuccessPods", {
    maxRequests: 30, windowMs: 60 * 1000,
  });

  const {event, plan} = await loadGroupingContext<EventSuccessPlanDocument>({
    db, eventId, kind: GROUPS_KIND, managerUid: uid,
  });

  const structure = engineInputsForPlan(plan, event.eventFormat);
  const {assignmentAlgorithm, assignmentResolution} =
    eventSuccessPrimitivesFor(event.eventFormat);
  // People who enter as pairs or teams get them, whatever kind of event it is.
  const entersInGroups = assignmentAlgorithm === "none" &&
    structure.entry.kind !== "person";
  if (assignmentResolution.status === "unsupported" && !entersInGroups) {
    throw new HttpsError("failed-precondition", assignmentResolution.reason);
  }

  const {guests, blockedPairs} = await loadGroupingGuests({
    db,
    eventId,
    kind: GROUPS_KIND,
    nowMillis: Date.now(),
    maxEntries: plan.assignmentFeatureRules?.length ? 1000 : undefined,
    maxMembers: structure.entry.kind === "person" ? undefined :
      structure.entry.maxMembers,
    attributes: {
      inputs: structure,
      atMillis: optionalTimestampMillis(event.startTime) ?? Date.now(),
    },
  });

  const topology = groupsTopology(plan, guests);
  const features = await loadGroupingFeatures({
    db, eventId, organizerId: event.organizerId, plan, guests, topology,
    structure,
    eventStartMillis: optionalTimestampMillis(event.startTime) ?? Date.now(),
  });
  const timing = topology.rotationsEnabled ? eventTimingFor(event) : undefined;
  const builtPods = buildPods({
    engine: groupingEngineInputs({
      event, plan, structure, guests, blockedPairs, topology, features,
    }),
    timing,
    seed: eventId,
  });
  const now = deps.serverTimestamp();
  const assignments = buildAssignments({
    eventId,
    organizerId: event.organizerId,
    unitKind: topology.unitKind,
    groups: builtPods.groups,
    groupRounds: builtPods.groupRounds,
    rotationIntervalMinutes: topology.rotationIntervalMinutes,
    eventStartMillis: timing?.startMillis,
    source: "server_v1",
    now,
  });
  const layout = await loadSelectedEventSuccessLayout(
    db,
    event.organizerId,
    plan
  );
  applyEventSuccessSpatialLayout(assignments, layout, plan, 0);
  stampFeatureAudit(assignments, features);
  await saveGroups({
    db, eventId, assignments, features, expectedRevision, now,
  });

  return {
    assignmentCount: assignments.size,
    podCount: builtPods.podCount,
    ...await describeGroupingResults({
      db, features, guests,
      groups: [...builtPods.groups,
        ...builtPods.groupRounds.flatMap((round) => round.groups)]
        .map((group) => group.participants.map(({uid}) => uid)),
      noun: {one: "group", many: "groups"},
    }),
  };
}

export const generateEventSuccessPods = callable({
  name: "generateEventSuccessPods",
  policy: eventManagers,
  input: validatePrepareEventSuccessGroupsCallablePayload,
  handler: (request) => generateEventSuccessPodsHandler(request),
});

/**
 * Applies host-authored group, table, team, or pod assignments.
 * @param {CallableRequest<unknown>} request Callable request.
 * @param {EventSuccessPodsDeps} deps Injectable dependencies for tests.
 * @return {Promise<{assignmentCount: number, roundCount: number}>} Summary.
 */
export async function overrideEventSuccessGroupsHandler(
  request: CallableRequest<unknown>,
  deps: EventSuccessPodsDeps = defaultDeps
): Promise<{
  assignmentCount: number;
  roundCount: number;
  groupCount: number;
}> {
  const uid = requireAuth(request);
  const payload =
    validateCallableWithAjv<OverrideEventSuccessGroupsCallablePayload>(
      request,
      validateOverrideEventSuccessGroupsCallablePayload
    );

  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "overrideEventSuccessGroups", {
    maxRequests: 30, windowMs: 60 * 1000,
  });

  const {event, plan} = await loadGroupingContext<
    EventSuccessPlanDocument
  >({
    db, eventId: payload.eventId, kind: GROUPS_KIND, managerUid: uid,
  });
  const {guests: eligibleParticipants, blockedPairs} =
    await loadGroupingGuests({
      db,
      eventId: payload.eventId,
      kind: GROUPS_KIND,
      nowMillis: Date.now(),
    });
  const topology = groupsTopology(plan, eligibleParticipants);
  const timing = topology.rotationsEnabled ? eventTimingFor(event) : undefined;
  const rounds = buildOverrideGroupRounds({
    inputRounds: payload.rounds,
    participants: eligibleParticipants,
    blockedPairs,
    topology,
    timing,
  });
  const now = deps.serverTimestamp();
  const assignments = buildAssignments({
    eventId: payload.eventId,
    organizerId: event.organizerId,
    unitKind: topology.unitKind,
    groups: topology.rotationsEnabled ? [] : rounds[0].groups,
    groupRounds: topology.rotationsEnabled ? rounds : [],
    rotationIntervalMinutes: topology.rotationIntervalMinutes,
    eventStartMillis: timing?.startMillis,
    source: "host_override_v1",
    now,
  });
  await saveGroups({
    db, eventId: payload.eventId, assignments,
    expectedRevision: payload.expectedRevision, now,
  });

  return {
    assignmentCount: assignments.size,
    roundCount: rounds.length,
    groupCount: rounds.reduce((count, round) => count + round.groups.length, 0),
  };
}

export const overrideEventSuccessGroups = callable({
  name: "overrideEventSuccessGroups",
  policy: eventManagers,
  input: validateOverrideEventSuccessGroupsCallablePayload,
  handler: (request) => overrideEventSuccessGroupsHandler(request),
});

/** How this event's tables, teams or pods are sized for its guests. */
function groupsTopology(
  plan: EventSuccessPlanDocument,
  guests: GroupingGuest[]
): AssignmentTopology {
  return resolveAssignmentTopology(plan, guests.length, {
    defaultUnitKind: "pods",
    defaultUnitSize: DEFAULT_TARGET_UNIT_SIZE,
  });
}

/**
 * Saves a draft when the Host app names the plan revision it is working from.
 * Older Host apps do not, and have no draft to publish: their groups show at
 * once, as they always have.
 */
async function saveGroups(params: {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  assignments: Map<string, GeneratedAssignment>;
  features?: GroupingFeatures;
  expectedRevision?: number;
  now: FirebaseFirestore.FieldValue;
}): Promise<void> {
  const {expectedRevision, now, ...save} = params;
  if (expectedRevision === undefined) {
    await showGroupingNow({...save, kind: GROUPS_KIND});
  } else {
    await saveGroupingDraft({
      ...save, kind: GROUPS_KIND, expectedRevision, now,
    });
  }
}

/**
 * Reads event timing for rotating group assignments.
 * @param {EventDocument} event Firestore event document.
 * @return {EventTiming} Event start and end in millis.
 */
function eventTimingFor(event: EventDocument): EventTiming {
  const startMillis = timestampMillis(event.startTime, "startTime");
  const endMillis = timestampMillis(event.endTime, "endTime");
  if (endMillis <= startMillis) {
    throw new HttpsError("failed-precondition",
      "Event end time must be after the start time.");
  }
  return {startMillis, endMillis};
}

/** Reads a timestamp-like value without throwing; null when unusable. */
function optionalTimestampMillis(value: unknown): number | null {
  if (
    value !== null &&
    typeof value === "object" &&
    "toMillis" in value &&
    typeof value.toMillis === "function"
  ) {
    const millis = value.toMillis();
    if (typeof millis === "number" && Number.isFinite(millis)) return millis;
  }
  return null;
}

/**
 * Converts a Firestore timestamp-like value to millis.
 * @param {unknown} value Raw timestamp-like value.
 * @param {string} field Field name for error copy.
 * @return {number} Milliseconds since epoch.
 */
function timestampMillis(value: unknown, field: string): number {
  if (
    value !== null &&
    typeof value === "object" &&
    "toMillis" in value &&
    typeof value.toMillis === "function"
  ) {
    const millis = value.toMillis();
    if (typeof millis === "number" && Number.isFinite(millis)) return millis;
  }
  throw new HttpsError("failed-precondition",
    `Event is missing ${field} for rotating groups.`);
}

/**
 * Splits active participants into deterministic topology-driven units.
 * @param {object} params Pod-build inputs.
 * @return {BuiltPods} Assignment groups and optional group rounds.
 */
function buildPods(params: {
  engine: GroupingEngineInputs<GroupingGuest>;
  timing?: EventTiming;
  seed: string;
}): BuiltPods {
  if (params.engine.participants.length === 0) {
    return {groups: [], groupRounds: [], podCount: 0};
  }
  const {rotationIntervalMinutes} = params.engine.topology;
  const rotationRoundCount = rotationIntervalMinutes === null ?
    0 :
    rotationRoundCountForDuration({
      eventStartMillis: params.timing?.startMillis ?? 0,
      eventEndMillis: params.timing?.endMillis ?? 0,
      rotationIntervalMinutes,
    });
  const plan = runAssignmentEngine({
    ...params.engine,
    questionnaireMode: "icebreaker",
    rotationRoundCount,
    seed: params.seed,
  });
  const groupRounds = [
    ...plan.groupRounds,
    ...plan.rotationRounds.map(pairRoundToGroupRound),
  ];
  if (groupRounds.length > 0) {
    return {
      groups: [],
      groupRounds,
      podCount: groupRounds[0]?.groups.length ?? 0,
    };
  }
  const groups = plan.groups.map((group) => ({
    ...group,
    label: unitLabel(params.engine.topology.unitKind, group.groupIndex),
  }));
  return {groups, groupRounds: [], podCount: groups.length};
}

/**
 * Adapts pair-sized optimizer rounds into the group-slot payload shape.
 * @param {OptimizedRotationRound<GroupingGuest>} round Pair round.
 * @return {AssignmentGroupRound} Group-compatible round.
 */
function pairRoundToGroupRound(
  round: OptimizedRotationRound<GroupingGuest>
): AssignmentGroupRound {
  return {
    roundIndex: round.roundIndex,
    groups: round.pairs.map((pair, index) => ({
      groupIndex: index,
      participants: [pair.a, pair.b],
      score: pair.score,
      mutualDyadCount: pair.mutualInterest ? 1 : 0,
      plausibleDyadCount: pair.compatibility === "social" ? 0 : 1,
    })),
  };
}

/**
 * Builds host-authored group rounds after safety and eligibility checks.
 * @param {object} params Override inputs.
 * @return {AssignmentGroupRound[]} Validated host-authored group rounds.
 */
function buildOverrideGroupRounds(params: {
  inputRounds: OverrideEventSuccessGroupsCallablePayload["rounds"];
  participants: GroupingGuest[];
  blockedPairs: Set<string>;
  topology: AssignmentTopology;
  timing?: EventTiming;
}): AssignmentGroupRound[] {
  const participantsByUid = new Map(
    params.participants.map((participant) => [participant.uid, participant])
  );
  const maxRoundCount = overrideMaxRoundCount({
    topology: params.topology,
    timing: params.timing,
  });
  const seenRoundIndexes = new Set<number>();
  const rounds: AssignmentGroupRound[] = [];

  for (const inputRound of params.inputRounds) {
    if (seenRoundIndexes.has(inputRound.roundIndex)) {
      throw new HttpsError("invalid-argument",
        "Each group round can be overridden only once.");
    }
    seenRoundIndexes.add(inputRound.roundIndex);
    if (inputRound.roundIndex >= maxRoundCount) {
      throw new HttpsError("invalid-argument",
        "Group round is outside the event format.");
    }

    const usedInRound = new Set<string>();
    const groups: AssignmentGroup[] = [];
    for (const [groupIndex, inputGroup] of inputRound.groups.entries()) {
      const participants = inputGroup.participantUids.map((memberUid) => {
        const participant = participantsByUid.get(memberUid);
        if (participant === undefined) {
          throw new HttpsError("failed-precondition",
            "One or more attendees are no longer eligible for groups.");
        }
        if (!usedInRound.add(memberUid)) {
          throw new HttpsError("invalid-argument",
            "Each attendee can appear once per group round.");
        }
        return participant;
      });
      assertGroupHasNoBlockedPair(participants, params.blockedPairs);
      groups.push({
        groupIndex,
        label: inputGroup.label.trim() ||
          unitLabel(params.topology.unitKind, groupIndex),
        participants,
        score: 0,
        mutualDyadCount: 0,
        plausibleDyadCount: 0,
      });
    }
    if (groups.length > 0) {
      rounds.push({roundIndex: inputRound.roundIndex, groups});
    }
  }

  if (rounds.length === 0) {
    throw new HttpsError("invalid-argument", "Add at least one group.");
  }

  return rounds.sort((a, b) => a.roundIndex - b.roundIndex);
}

/**
 * Computes the maximum number of override rounds for this topology.
 * @param {object} params Topology and timing inputs.
 * @return {number} Maximum override round count.
 */
function overrideMaxRoundCount(params: {
  topology: AssignmentTopology;
  timing?: EventTiming;
}): number {
  const rotationIntervalMinutes = params.topology.rotationIntervalMinutes;
  if (!params.topology.rotationsEnabled || rotationIntervalMinutes === null) {
    return 1;
  }
  if (params.timing === undefined) return 0;
  return rotationRoundCountForDuration({
    eventStartMillis: params.timing.startMillis,
    eventEndMillis: params.timing.endMillis,
    rotationIntervalMinutes,
  });
}

/**
 * Rejects a host group that contains a blocked pair.
 * @param {GroupingGuest[]} participants Participants in one group.
 * @param {Set<string>} blockedPairs Undirected blocked pair keys.
 */
function assertGroupHasNoBlockedPair(
  participants: GroupingGuest[],
  blockedPairs: Set<string>
): void {
  for (let i = 0; i < participants.length; i++) {
    for (let j = i + 1; j < participants.length; j++) {
      if (blockedPairs.has(assignmentPairKey(
        participants[i].uid,
        participants[j].uid
      ))) {
        throw new HttpsError("failed-precondition",
          "Blocked attendees cannot share a group.");
      }
    }
  }
}

/**
 * Builds assignment documents for each participant in each generated pod.
 * @param {object} params Assignment build params.
 * @param {string} params.eventId Event id.
 * @param {string} params.organizerId Club id.
 * @param {AssignmentGroup[]} params.groups Pod groups.
 * @param {AssignmentGroupRound[]} params.groupRounds Rotations.
 * @param {FirebaseFirestore.FieldValue} params.now Server timestamp field.
 * @return {Map<string, GeneratedAssignment>} Assignment docs by id.
 */
function buildAssignments(params: {
  eventId: string;
  organizerId: string;
  unitKind: EventSuccessUnitKind;
  groups: AssignmentGroup[];
  groupRounds: AssignmentGroupRound[];
  rotationIntervalMinutes: number | null;
  eventStartMillis?: number;
  source: string;
  now: FirebaseFirestore.FieldValue;
}): Map<string, GeneratedAssignment> {
  if (
    params.groupRounds.length > 0 &&
    params.rotationIntervalMinutes !== null &&
    params.eventStartMillis !== undefined
  ) {
    return buildGroupRotationAssignments({
      eventId: params.eventId,
      organizerId: params.organizerId,
      unitKind: params.unitKind,
      groupRounds: params.groupRounds,
      rotationIntervalMinutes: params.rotationIntervalMinutes,
      eventStartMillis: params.eventStartMillis,
      source: params.source,
      now: params.now,
    });
  }
  const assignments = new Map<string, GeneratedAssignment>();
  params.groups.forEach((group, index) => {
    const label = group.label ?? unitLabel(params.unitKind, index);
    const groupUids = group.participants.map((participant) => participant.uid);
    const whyCodes = groupWhyCodes({
      group,
      unitKind: params.unitKind,
      source: params.source,
    });
    for (const participant of group.participants) {
      const docId = groupingAssignmentId(
        GROUPS_KIND, params.eventId, participant.uid);
      assignments.set(docId, {
        eventId: params.eventId,
        organizerId: params.organizerId,
        uid: participant.uid,
        moduleId: GROUPS_KIND.moduleId,
        label,
        displayTitle: label,
        displaySubtitle: unitSubtitle(
          params.unitKind,
          group.participants.length
        ),
        peerUids: groupUids.filter((peerUid) => peerUid !== participant.uid),
        unitKind: params.unitKind,
        unitIndex: group.groupIndex,
        unitLabel: label,
        whySummary: groupWhySummary({
          group,
          unitKind: params.unitKind,
          unitLabel: label,
          source: params.source,
        }),
        whyCodes,
        source: params.source,
        createdAt: params.now,
        updatedAt: params.now,
      });
    }
  });
  return assignments;
}

/**
 * Builds attendee assignment docs for rotating group units.
 * @param {object} params Assignment build params.
 * @return {Map<string, GeneratedAssignment>} Assignment docs by id.
 */
function buildGroupRotationAssignments(params: {
  eventId: string;
  organizerId: string;
  unitKind: EventSuccessUnitKind;
  groupRounds: AssignmentGroupRound[];
  rotationIntervalMinutes: number;
  eventStartMillis: number;
  source: string;
  now: FirebaseFirestore.FieldValue;
}): Map<string, GeneratedAssignment> {
  const slotsByUid = new Map<string, GeneratedGroupRotationSlot[]>();
  const participantUids = new Set<string>();
  for (const round of params.groupRounds) {
    for (const group of round.groups) {
      const groupUids = group.participants.map((participant) => {
        participantUids.add(participant.uid);
        return participant.uid;
      });
      const slotStartsAtMillis = params.eventStartMillis +
        round.roundIndex * params.rotationIntervalMinutes * 60000;
      const slotEndsAtMillis = slotStartsAtMillis +
        params.rotationIntervalMinutes * 60000;
      const compatibility = params.source === "host_override_v1" ?
        "host_override" :
        groupCompatibilitySignal(group);
      const whyCodes = groupWhyCodes({
        group,
        unitKind: params.unitKind,
        source: params.source,
      });
      const unitDisplayLabel = group.label ??
        unitLabel(params.unitKind, group.groupIndex);
      for (const participant of group.participants) {
        const slot: GeneratedGroupRotationSlot = {
          slotId: `round-${round.roundIndex}-unit-${group.groupIndex}`,
          roundIndex: round.roundIndex,
          label: `Round ${round.roundIndex + 1}`,
          unitLabel: unitDisplayLabel,
          unitKind: params.unitKind,
          unitIndex: group.groupIndex,
          startsAt: admin.firestore.Timestamp.fromMillis(slotStartsAtMillis),
          endsAt: admin.firestore.Timestamp.fromMillis(slotEndsAtMillis),
          peerUids: groupUids.filter((uid) => uid !== participant.uid),
          peerCount: Math.max(0, group.participants.length - 1),
          compatibility,
          whySummary: groupWhySummary({
            group,
            unitKind: params.unitKind,
            unitLabel: unitDisplayLabel,
            source: params.source,
          }),
          whyCodes,
        };
        const slotsForUid = slotsByUid.get(participant.uid);
        if (slotsForUid === undefined) {
          slotsByUid.set(participant.uid, [slot]);
        } else {
          slotsForUid.push(slot);
        }
      }
    }
  }

  const assignments = new Map<string, GeneratedAssignment>();
  for (const uid of [...participantUids].sort()) {
    const slots = (slotsByUid.get(uid) ?? [])
      .sort((a, b) => a.roundIndex - b.roundIndex);
    const peerUids = [...new Set(
      slots.flatMap((slot) => slot.peerUids)
    )].sort();
    const rotationNoun = unitSingularLabel(params.unitKind).toLowerCase();
    const title =
      `${slots.length} ${rotationNoun} ` +
      `rotation${slots.length === 1 ? "" : "s"}`;
    const intervalLabel =
      `${params.rotationIntervalMinutes}-minute ${rotationNoun}s`;
    const peerCountLabel =
      `${peerUids.length} ${peerUids.length === 1 ? "person" : "people"}`;
    const docId = groupingAssignmentId(GROUPS_KIND, params.eventId, uid);
    assignments.set(docId, {
      eventId: params.eventId,
      organizerId: params.organizerId,
      uid,
      moduleId: GROUPS_KIND.moduleId,
      label: `${unitSingularLabel(params.unitKind)} rotations`,
      displayTitle: title,
      displaySubtitle:
        `${intervalLabel} with ${peerCountLabel} across the event.`,
      peerUids,
      unitKind: params.unitKind,
      unitLabel: `${unitSingularLabel(params.unitKind)} rotations`,
      whySummary: `${title} with ${peerCountLabel}.`,
      whyCodes: [...new Set(slots.flatMap((slot) => slot.whyCodes ?? []))],
      rotationFairness: rotationFairness(slots.map((slot) => slot.peerUids), 0),
      groupRotationSlots: slots,
      source: params.source,
      createdAt: params.now,
      updatedAt: params.now,
    });
  }
  return assignments;
}

/**
 * Builds a short reason summary for a generated group.
 * @param {object} params Group metadata inputs.
 * @return {string} Human-readable assignment reason.
 */
function groupWhySummary(params: {
  group: OptimizedGroup<GroupingGuest>;
  unitKind: EventSuccessUnitKind;
  unitLabel: string;
  source: string;
}): string {
  const peerCount = Math.max(0, params.group.participants.length - 1);
  const peerLabel = `${peerCount} ${peerCount === 1 ? "peer" : "peers"}`;
  if (params.source === "host_override_v1") {
    return `Host override for ${params.unitLabel} with ${peerLabel}.`;
  }
  if (params.group.mutualDyadCount > 0) {
    return `${params.unitLabel} balances ${peerLabel} with compatible dyads.`;
  }
  if (params.group.plausibleDyadCount > 0) {
    return `${params.unitLabel} creates a social fallback with ${peerLabel}.`;
  }
  const unitName = unitSingularLabel(params.unitKind).toLowerCase();
  return `${params.unitLabel} keeps this ${unitName} assignment available.`;
}

/**
 * Builds machine-safe reason codes for a generated group.
 * @param {object} params Group metadata inputs.
 * @return {AssignmentWhyCode[]} Stable reason codes.
 */
function groupWhyCodes(params: {
  group: OptimizedGroup<GroupingGuest>;
  unitKind: EventSuccessUnitKind;
  source: string;
}): AssignmentWhyCode[] {
  const codes: AssignmentWhyCode[] = [unitWhyCode(params.unitKind)];
  if (params.source === "host_override_v1") {
    codes.push("host_override");
  } else if (params.group.mutualDyadCount > 0) {
    codes.push("mutual_interest");
  } else if (params.group.plausibleDyadCount > 0) {
    codes.push("social_fallback");
  }
  if (params.group.participants.length > 1) {
    codes.push("balanced_group");
  }
  return [...new Set(codes)];
}

/**
 * Maps unit kinds to stable reason codes.
 * @param {EventSuccessUnitKind} unitKind Assignment unit kind.
 * @return {AssignmentWhyCode} Unit reason code.
 */
function unitWhyCode(unitKind: EventSuccessUnitKind): AssignmentWhyCode {
  switch (unitKind) {
  case "pairs":
    return "pair_slot";
  case "teams":
    return "team_slot";
  case "tables":
    return "table_slot";
  case "wholeGroup":
    return "whole_group_slot";
  case "pods":
  default:
    return "pod_slot";
  }
}

/**
 * Summarizes group compatibility into the assignment contract enum.
 * @param {OptimizedGroup<GroupingGuest>} group Optimized group summary.
 * @return {GroupCompatibilitySignal} Group compatibility label.
 */
function groupCompatibilitySignal(
  group: OptimizedGroup<GroupingGuest>
): GroupCompatibilitySignal {
  if (group.mutualDyadCount > 0 && group.plausibleDyadCount > 1) {
    return "mixed";
  }
  if (group.mutualDyadCount > 0) return "mutual_interest";
  if (group.plausibleDyadCount > 0) return "social";
  return "mixed";
}

