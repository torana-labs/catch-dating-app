import {HttpsError} from "firebase-functions/v2/https";
import type {
  EventDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {AssignmentTopology} from "../../formats/assignmentTopology";
import {eventSuccessPrimitivesFor} from "../../formats/formatPrimitives";
import type {
  AssignmentEngineContext,
  AssignmentParticipant,
} from "./assignmentOptimizer";
import type {StructureConfigEngineInputs} from "./assignmentPrimitiveControls";
import {loadAuthorizedAssignmentFeatures,
  recheckAssignmentFeatureSnapshots} from "./assignmentFeatureConsent";
import type {AssignmentFeatureMode, AssignmentFeatureRule,
  EventAssignmentFeatureSnapshot} from "./assignmentFeatureScoring";
import {buildAssignmentFeatureAudit,
  type AssignmentFeatureAudit} from "./assignmentFeatureAudit";
import {buildAssignmentFeatureScoringContext} from
  "./assignmentFeatureScoring";
import {loadTypedAnswerSortings, withTypedAnswerSortings} from
  "./typedAnswerSortings";
import {engineRuleFor, loadGroupingFacts, type LabelledFact} from
  "./groupingFacts";
import {groupingRuleResults, type GroupingRuleResult} from
  "./groupingResults";
import {isDoublesCourt} from "../../formats/doublesSlots";
import {assignmentConstraintsForSpatialPlan} from "./spatialLayout";
import {planEntryGroups} from "./entryGroups";
import type {GroupingKind} from "./groupingInputs";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateOrganizerFormVersionDocument} from
  "../../../platform/generated/validators/organizerFormVersionDocument";

/** The plan fields that say which guest answers may shape the groups. */
export interface MatchingPlan {
  runSettings?: unknown;
  assignmentFeatureRules?: AssignmentFeatureRule[];
  assignmentFeatureRevision?: number;
  assignmentFeatureConfigHash?: string;
}

/** The guest answers an event's groups may use, and their setup. */
export interface GroupingFeatures {
  eventId: string;
  organizerId: string;
  rules: AssignmentFeatureRule[];
  snapshots: EventAssignmentFeatureSnapshot[];
  revision: number;
  configHash: string;
  /** Every other rule's fact about each guest. */
  facts: LabelledFact[];
}

function isOneOnOne(
  topology: unknown, seatsPerUnit: number | null | undefined
): boolean {
  return topology === "sequence" && !isDoublesCourt(seatsPerUnit);
}

/** One-on-one rounds compare two people, so only two modes mean anything. */
export function requireOneOnOneModes(
  topology: unknown,
  seatsPerUnit: number | null | undefined,
  modes: AssignmentFeatureMode[]
): void {
  if (!isOneOnOne(topology, seatsPerUnit)) return;
  if (modes.every((mode) => mode === "preferSimilar" ||
      mode === "preferDifferent")) return;
  throw new HttpsError("failed-precondition",
    "One-on-one rounds can pair people who are alike or people who are " +
    "different. Choose one of those for each rule.");
}

/** Loads what the event's rules may use about these guests. */
export async function loadGroupingFeatures(params: {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  organizerId: string;
  plan: MatchingPlan;
  guests: AssignmentParticipant[];
  topology: AssignmentTopology;
  structure: StructureConfigEngineInputs;
  eventStartMillis: number;
}): Promise<GroupingFeatures> {
  const {db, eventId, organizerId, plan, guests, structure} = params;
  const mapped = formRules(plan, structure.rules);
  const rules = mapped.length === 0 ? mapped : withTypedAnswerSortings(
    mapped, await loadTypedAnswerSortings(db, eventId));
  const seatsPerUnit = params.topology.resourceCapacity?.seatsPerUnit;
  const [snapshots, facts] = await Promise.all([
    loadAuthorizedAssignmentFeatures({
      db, eventId, organizerId, rules,
      eligibleUids: guests.map((guest) => guest.uid),
    }),
    loadGroupingFacts({db, organizerId, guests, rules: structure.rules,
      eventStartMillis: params.eventStartMillis,
      // One-on-one rounds never read the activity lists. Events that still
      // save lists keep that; saved rules are all scored here instead.
      activityListsApply: plan.runSettings === undefined ||
        !isOneOnOne(params.topology.topology, seatsPerUnit)}),
  ]);
  requireOneOnOneModes(params.topology.topology, seatsPerUnit,
    [...rules, ...facts.filter((fact) => fact.scored)]
      .map((rule) => rule.mode));
  return {
    eventId, organizerId, rules, snapshots, facts,
    revision: plan.assignmentFeatureRevision ?? 0,
    configHash: plan.assignmentFeatureConfigHash ?? "",
  };
}

/**
 * The questions the event groups by. Saved run settings choose which of them
 * count and how; the mapping to the form stays with the question.
 */
function formRules(
  plan: MatchingPlan, settings: StructureConfigEngineInputs["rules"]
): AssignmentFeatureRule[] {
  const mapped = plan.assignmentFeatureRules ?? [];
  if (plan.runSettings === undefined) return mapped;
  return settings.flatMap((setting) => {
    const rule = setting.fact.source !== "form" ? undefined :
      mapped.find((item) => item.featureId === setting.fact.key);
    return rule ? [{...rule, ...engineRuleFor(setting)}] : [];
  });
}

/** How the finished groups turned out against each rule, in words. */
export async function describeGroupingResults(params: {
  db: FirebaseFirestore.Firestore;
  features: GroupingFeatures;
  guests: AssignmentParticipant[];
  groups: string[][];
  noun: {one: string; many: string};
}): Promise<{ruleResults?: GroupingRuleResult[]}> {
  const {db, features, groups, noun} = params;
  const guestUids = params.guests.map((guest) => guest.uid);
  const {rules, valuesByUid} = buildAssignmentFeatureScoringContext({
    ...features, eligibleUids: guestUids,
  });
  if (rules.length === 0) return {};
  const versions = new Map((await Promise.all(
    [...new Set(features.rules.map((rule) => rule.versionId))].map((id) =>
      db.collection("organizerFormVersions").doc(id).get())))
    .map((snap) => [snap.id,
      readRecordIfAny(snap,
        validateOrganizerFormVersionDocument)]));
  const labels = new Map([
    ...features.facts.map((fact) => [fact.ruleId, fact.label] as const),
    ...features.rules.map((rule) => [rule.featureId,
      versions.get(rule.versionId)?.definition.sections
        .flatMap((section) => section.questions)
        .find((question) => question.questionId === rule.questionId)
        ?.label ?? "Form answer"] as const),
  ]);
  return {ruleResults: groupingRuleResults({groups, guestUids, noun,
    rules: rules.map(({featureId, mode}) => ({
      ruleId: featureId, mode, label: labels.get(featureId) ?? featureId,
      valuesByUid: new Map([...valuesByUid].flatMap(([uid, values]) => {
        const value = values.get(featureId);
        return value ? [[uid, value] as const] : [];
      })),
    }))})};
}

/** Records on each assignment which answers it was made from. */
export function stampFeatureAudit(
  assignments: Map<string, {assignmentFeatureAudit?: AssignmentFeatureAudit}>,
  features: GroupingFeatures
): void {
  if (!features.rules.length) return;
  const audit = buildAssignmentFeatureAudit(features);
  for (const assignment of assignments.values()) {
    assignment.assignmentFeatureAudit = audit;
  }
}

/** Refuses to save when the setup or a guest's permission has changed. */
export async function recheckGroupingFeatures(params: {
  tx: FirebaseFirestore.Transaction;
  db: FirebaseFirestore.Firestore;
  plan: MatchingPlan;
  features: GroupingFeatures;
}): Promise<void> {
  const {tx, db, plan, features} = params;
  if (!features.configHash ||
      plan.assignmentFeatureRevision !== features.revision ||
      plan.assignmentFeatureConfigHash !== features.configHash) {
    throw new HttpsError("aborted", "Assignment feature setup changed.");
  }
  await recheckAssignmentFeatureSnapshots({
    tx, db,
    eventId: features.eventId,
    organizerId: features.organizerId,
    rules: features.rules,
    snapshots: features.snapshots,
  });
}

/** What the engine needs from the event and its guests, for any grouping. */
export type GroupingEngineInputs<T extends AssignmentParticipant> =
  Pick<AssignmentEngineContext<T>, "participants" | "blockedPairs" |
    "topology" | "constraints" | "rotationPolicy" | "softFeatures" |
    "attributeObjectives" | "arrivalGroupPolicy"> &
  Required<Pick<AssignmentEngineContext<T>, "assignmentAlgorithm" |
    "compatibilityPolicy" | "matchingObjective">>;

/** Turns an event's settings and guests into one engine request. */
export function groupingEngineInputs<T extends AssignmentParticipant>(params: {
  event: EventDocument;
  plan: Parameters<typeof assignmentConstraintsForSpatialPlan>[1];
  structure: StructureConfigEngineInputs;
  guests: T[];
  blockedPairs: Set<string>;
  topology: AssignmentTopology;
  features: GroupingFeatures;
}): GroupingEngineInputs<T> {
  const {structure, features, guests} = params;
  const constraints = assignmentConstraintsForSpatialPlan(
    structure.constraints, params.plan);
  const own = structure.entry.kind === "person" ? null :
    planEntryGroups(guests, structure.entry.maxMembers);
  const {assignmentAlgorithm, compatibilityPolicy, matchingObjective} =
    eventSuccessPrimitivesFor(params.event.eventFormat);
  return {
    participants: guests,
    blockedPairs: params.blockedPairs,
    topology: own === null || own.unitSizes.length === 0 ? params.topology :
      {...params.topology, unitSizes: own.unitSizes,
        groupCount: own.unitSizes.length, maxGroupSize: own.unitSizes[0]},
    assignmentAlgorithm,
    compatibilityPolicy,
    matchingObjective,
    constraints: own === null ? constraints : {...constraints,
      host: {...constraints.host,
        anchorUidsByGroupIndex: own.anchorUidsByGroupIndex}},
    rotationPolicy: structure.rotationPolicy,
    softFeatures: {
      eventId: features.eventId,
      organizerId: features.organizerId,
      rules: features.rules,
      snapshots: features.snapshots,
      facts: features.facts.filter((fact) => fact.scored),
    },
    attributeObjectives: structure.attributeObjectives,
    arrivalGroupPolicy: structure.arrivalGroupPolicy,
  };
}

/** How evenly one guest's rounds were shared out. */
export interface RotationFairness {
  assignedRoundCount: number;
  sitOutRoundCount: number;
  uniquePeerCount: number;
  repeatPeerCount: number;
}

/** Counts a guest's rounds, breaks, and new and repeated company. */
export function rotationFairness(
  peersByRound: string[][],
  sitOutRoundCount: number
): RotationFairness {
  const peers = peersByRound.flat();
  const uniquePeerCount = new Set(peers).size;
  return {
    assignedRoundCount: peersByRound.length,
    sitOutRoundCount,
    uniquePeerCount,
    repeatPeerCount: peers.length - uniquePeerCount,
  };
}

/** The saved record's id: one per guest for each kind of grouping. */
export function groupingAssignmentId(
  kind: GroupingKind,
  eventId: string,
  uid: string
): string {
  return `${eventId}_${kind.moduleId}_${uid}`;
}
