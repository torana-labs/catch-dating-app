import {HttpsError} from "firebase-functions/v2/https";
import type {EventDocument} from "../shared/generated/firestoreAdminTypes";
import type {AssignmentTopology} from "../domain/formats/assignmentTopology";
import {eventSuccessPrimitivesFor} from "../domain/formats/formatPrimitives";
import type {
  AssignmentEngineContext,
  AssignmentParticipant,
} from "./assignmentOptimizer";
import type {StructureConfigEngineInputs} from "./assignmentPrimitiveControls";
import {loadAuthorizedAssignmentFeatures,
  recheckAssignmentFeatureSnapshots} from "./assignmentFeatureConsent";
import type {AssignmentFeatureRule,
  EventAssignmentFeatureSnapshot} from "./assignmentFeatureScoring";
import {buildAssignmentFeatureAudit,
  type AssignmentFeatureAudit} from "./assignmentFeatureAudit";
import {assignmentConstraintsForSpatialPlan} from "./spatialLayout";
import type {GroupingKind} from "./groupingInputs";

/** The plan fields that say which guest answers may shape the groups. */
export interface MatchingPlan {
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
}

/** Loads the answers these guests agreed to be matched on. */
export async function loadGroupingFeatures(params: {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  organizerId: string;
  plan: MatchingPlan;
  guests: AssignmentParticipant[];
  topology: AssignmentTopology;
}): Promise<GroupingFeatures> {
  const {db, eventId, organizerId, plan} = params;
  const rules = plan.assignmentFeatureRules ?? [];
  const snapshots = await loadAuthorizedAssignmentFeatures({
    db, eventId, organizerId, rules,
    eligibleUids: params.guests.map((guest) => guest.uid),
  });
  if (rules.length && params.topology.topology === "sequence") {
    throw new HttpsError("failed-precondition",
      "Structured matching is unavailable for sequence assignments.");
  }
  return {
    eventId, organizerId, rules, snapshots,
    revision: plan.assignmentFeatureRevision ?? 0,
    configHash: plan.assignmentFeatureConfigHash ?? "",
  };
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
  const {structure, features} = params;
  const {assignmentAlgorithm, compatibilityPolicy, matchingObjective} =
    eventSuccessPrimitivesFor(params.event.eventFormat);
  return {
    participants: params.guests,
    blockedPairs: params.blockedPairs,
    topology: params.topology,
    assignmentAlgorithm,
    compatibilityPolicy,
    matchingObjective,
    constraints: assignmentConstraintsForSpatialPlan(
      structure.constraints, params.plan),
    rotationPolicy: structure.rotationPolicy,
    softFeatures: {
      eventId: features.eventId,
      organizerId: features.organizerId,
      rules: features.rules,
      snapshots: features.snapshots,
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
