import * as admin from "firebase-admin";
import {eventSuccessStructureDefaults} from
  "../../shared/generated/eventSuccessPlaybookShapes";
import type {EventDocument, EventFormatSnapshot} from
  "../../shared/generated/firestoreAdminTypes";
import type {CreateEventCallablePayload} from
  "../../shared/generated/createEventCallablePayload";
import {requireScheduledEvent} from "../../events/configuredEvent";
import {
  effectiveInteractionModelFor,
  eventSuccessPrimitivesFor,
  ResolvedEventSuccessPrimitives,
} from "../formats/formatPrimitives";

type EventSuccessDefaultsPayload = NonNullable<
  CreateEventCallablePayload["eventSuccessDefaults"]
>;

type EventSuccessStructureConfigPayload = NonNullable<
  EventSuccessDefaultsPayload["structureConfig"]
>;

/**
 * Returns a valid event-success structure for the event format.
 * @param {object=} raw Optional client defaults.
 * @param {string} interactionModel Event interaction model.
 * @param {number} targetAttendeeCount Capacity used for whole-group formats.
 * @return {object} Persistable structure config.
 */
function normalizeEventSuccessStructureConfig(
  raw: EventSuccessStructureConfigPayload | undefined,
  interactionModel: EventFormatSnapshot["interactionModel"],
  targetAttendeeCount: number
) {
  const fallback = defaultEventSuccessStructureConfigFor(
    interactionModel,
    targetAttendeeCount
  );
  const source = isDeprecatedTeamRotationDefault(raw, interactionModel) ?
    undefined :
    raw;
  return {
    unitKind: source?.unitKind ?? fallback.unitKind,
    unitSize: source?.unitSize ?? fallback.unitSize,
    unitCount: source?.unitCount ?? fallback.unitCount,
    rotationIntervalMinutes:
      source?.rotationIntervalMinutes ?? fallback.rotationIntervalMinutes,
    revealCountdownSeconds:
      source?.revealCountdownSeconds ?? fallback.revealCountdownSeconds,
    // The host's topology and court or table capacity are kept, not dropped.
    ...(source?.topology !== undefined ? {topology: source.topology} : {}),
    ...(source?.resourceCapacity !== undefined ?
      {resourceCapacity: source.resourceCapacity} : {}),
  };
}

/**
 * Detects the old team-rotation fallback that stored a fixed three-team plan.
 * @param {object=} raw Optional client structure config.
 * @param {string} interactionModel Event interaction model.
 * @return {boolean} Whether the fallback should be replaced with auto count.
 */
function isDeprecatedTeamRotationDefault(
  raw: EventSuccessStructureConfigPayload | undefined,
  interactionModel: EventFormatSnapshot["interactionModel"]
): boolean {
  return interactionModel === "teamRotations" &&
    raw?.unitKind === "teams" &&
    raw.unitSize === 5 &&
    raw.unitCount === 3 &&
    raw.rotationIntervalMinutes == null &&
    (raw.revealCountdownSeconds ?? 10) === 10;
}

/**
 * Returns a valid questionnaire config from optional defaults.
 * @param {object=} raw Optional questionnaire config.
 * @return {object} Persistable questionnaire config.
 */
function normalizeEventSuccessQuestionnaireConfig(
  raw: EventSuccessDefaultsPayload["questionnaireConfig"] | undefined
) {
  return {
    templateId: normalizeString(raw?.templateId) ?? "balanced",
    ...(raw?.customTitle !== undefined ?
      {customTitle: normalizeNullableString(raw.customTitle)} :
      {}),
    ...(raw?.customQuestions !== undefined ?
      {customQuestions: raw.customQuestions} :
      {}),
  };
}

/**
 * Returns a stable unique string list, falling back when empty.
 * @param {string[] | undefined} values Candidate strings.
 * @param {number} maxItems Maximum number of returned strings.
 * @param {string[]} fallback Fallback values when candidates are empty.
 * @return {string[]} Stable unique strings.
 */
function stableStringList(
  values: string[] | undefined,
  maxItems: number,
  fallback: string[]
): string[] {
  const normalized = (values ?? [])
    .map((value) => normalizeString(value))
    .filter((value): value is string => value !== null);
  const source = normalized.length > 0 ? normalized : fallback;
  return [...new Set(source)].sort().slice(0, maxItems);
}

/**
 * Trims a string and returns null when blank.
 * @param {unknown} value Raw value.
 * @return {string|null} Normalized string.
 */
function normalizeString(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const normalized = value.trim();
  return normalized.length === 0 ? null : normalized;
}

/**
 * Trims a nullable string and preserves explicit null for Firestore.
 * @param {unknown} value Raw value.
 * @return {string|null} Normalized nullable string.
 */
function normalizeNullableString(value: unknown): string | null {
  return normalizeString(value);
}

/**
 * Clamps an integer-like value into a valid range.
 * @param {unknown} value Raw value.
 * @param {number} min Minimum value.
 * @param {number} max Maximum value.
 * @param {number} fallback Fallback when not finite.
 * @return {number} Clamped integer.
 */
function clampInteger(
  value: unknown,
  min: number,
  max: number,
  fallback: number
): number {
  if (typeof value !== "number" || !Number.isFinite(value)) return fallback;
  return Math.min(max, Math.max(min, Math.round(value)));
}

/**
 * Returns default event-success playbook for resolved format primitives.
 * @param {string} interactionModel Effective event interaction model.
 * @param {ResolvedEventSuccessPrimitives} primitives Resolved primitives.
 * @return {string} Playbook id.
 */
function defaultEventSuccessPlaybookIdFor(
  interactionModel: EventFormatSnapshot["interactionModel"],
  primitives: ResolvedEventSuccessPrimitives
): string {
  // contracts/catalogs/event_success_playbook_shapes.json; an unknown model
  // falls back to the pace-pod run, as it always has.
  const shape = eventSuccessStructureDefaults[interactionModel] ??
    eventSuccessStructureDefaults.pacePods;
  return primitives.compatibilityPolicy === "mutualInterestOnly" &&
    shape.mutualInterestOnlyPlaybookId ?
    shape.mutualInterestOnlyPlaybookId :
    shape.defaultPlaybookId;
}

/**
 * Returns default module ids for an event format.
 * @param {string} interactionModel Effective event interaction model.
 * @param {ResolvedEventSuccessPrimitives} primitives Resolved primitives.
 * @return {string[]} Default module ids.
 */
function defaultEventSuccessModuleIdsFor(
  interactionModel: EventFormatSnapshot["interactionModel"],
  primitives: ResolvedEventSuccessPrimitives
): string[] {
  const base = [
    "host_script",
    "social_missions",
    "wingman_requests",
    "contextual_openers",
    "decomposed_feedback",
    "host_analytics",
  ];
  switch (interactionModel) {
  case "pacePods":
    return [...base, "micro_pods"];
  case "pairedRotations":
    return [...base, "guided_rotations", "live_reveal"];
  case "teamRotations":
    return [...base, "micro_pods", "live_reveal"];
  case "seatedTable":
    // Tables and course changes come from the group assignment tool.
    // Phone-light: conversation cards are a host opt-in at dinner.
    return [...base.filter((moduleId) => moduleId !== "social_missions"),
      "micro_pods"];
  case "routeStops":
    return [...base, "first_hello_check_in"];
  case "freeFormMixer":
    return primitives.compatibilityPolicy === "mutualInterestOnly" ?
      [...base, "guided_rotations", "live_reveal",
        "compatibility_questionnaire"] :
      [...base, "guided_rotations", "live_reveal"];
  default:
    return base;
  }
}

/**
 * Resolves optional contract primitives from the event format.
 * @param {EventFormatSnapshot} eventFormat Persisted event format.
 * @return {ResolvedEventSuccessPrimitives} Resolved behavior primitives.
 */
/**
 * Returns default event-success structure for an event format.
 * @param {string} interactionModel Event interaction model.
 * @param {number} targetAttendeeCount Event target size.
 * @return {object} Structure config.
 */
function defaultEventSuccessStructureConfigFor(
  interactionModel: EventFormatSnapshot["interactionModel"],
  targetAttendeeCount: number
): EventSuccessStructureConfigPayload {
  switch (interactionModel) {
  case "pairedRotations":
  case "freeFormMixer":
    return {
      unitKind: "pairs",
      unitSize: 2,
      unitCount: null,
      rotationIntervalMinutes: 15,
      revealCountdownSeconds: 10,
    };
  case "teamRotations":
    return {
      unitKind: "teams",
      unitSize: 5,
      unitCount: null,
      rotationIntervalMinutes: null,
      revealCountdownSeconds: 10,
    };
  case "seatedTable":
    return {
      unitKind: "tables",
      unitSize: 4,
      unitCount: null,
      rotationIntervalMinutes: 30,
      revealCountdownSeconds: 10,
    };
  case "pacePods":
  case "hostLedProgram":
  case "openFormat":
  default:
    return {
      unitKind: "wholeGroup",
      unitSize: targetAttendeeCount,
      unitCount: 1,
      rotationIntervalMinutes: null,
      revealCountdownSeconds: 10,
    };
  }
}

/** Event-success defaults as createEvent takes them. */
export type EventSuccessPlanDefaults = EventSuccessDefaultsPayload;

/**
 * Builds a new event-success plan doc for a scheduled event from defaults:
 * createEvent's initial plan, and night.plan's plan on a try-it draft.
 * @param {object} params Defaults, the event and its id.
 * @return {object} Firestore plan doc.
 */
export function buildEventSuccessPlanDoc(params: {
  defaults: EventSuccessPlanDefaults;
  eventId: string;
  event: EventDocument;
  organizerId?: string;
  /** Overrides the event's capacity as the plan's target head count. */
  targetAttendeeCount?: number;
  serverTimestamp?: () => FirebaseFirestore.FieldValue;
}): Record<string, unknown> {
  const defaults = params.defaults;

  const timestamp = params.serverTimestamp?.() ??
    admin.firestore.FieldValue.serverTimestamp();
  const eventFormat = requireScheduledEvent(params.event).eventFormat;
  const primitives = eventSuccessPrimitivesFor(eventFormat);
  const interactionModel = effectiveInteractionModelFor(
    eventFormat.interactionModel,
    primitives.assignmentAlgorithm
  );
  const targetAttendeeCount = clampInteger(
    params.targetAttendeeCount ?? params.event.capacityLimit,
    1,
    1000,
    20
  );
  const playbookId =
    normalizeString(defaults.playbookId) ??
    normalizeString(eventFormat.defaultPlaybookId) ??
    defaultEventSuccessPlaybookIdFor(interactionModel, primitives);
  const selectedModuleIds = stableStringList(
    defaults.selectedModuleIds,
    24,
    defaultEventSuccessModuleIdsFor(interactionModel, primitives)
  );
  const wingmanRequestsSelected =
    selectedModuleIds.includes("wingman_requests");
  const contextualOpenersSelected =
    selectedModuleIds.includes("contextual_openers");
  const compatibilityQuestionnaireSelected =
    selectedModuleIds.includes("compatibility_questionnaire");

  return {
    eventId: params.eventId,
    organizerId: params.event.organizerId ?? params.organizerId,
    layoutId: defaults.layoutId ?? null,
    affinityConstraints: [],
    spatialOverrides: [],
    playbookId,
    selectedModuleIds,
    targetAttendeeCount,
    structureConfig: normalizeEventSuccessStructureConfig(
      defaults.structureConfig,
      interactionModel,
      targetAttendeeCount
    ),
    hostGoal:
      normalizeString(defaults.hostGoal) ??
      "Help attendees meet at least two new people.",
    wingmanRequestsEnabled: wingmanRequestsSelected,
    contextualOpenersEnabled: contextualOpenersSelected,
    compatibilityAffectsRanking:
      compatibilityQuestionnaireSelected &&
      (defaults.compatibilityAffectsRanking ??
        primitives.compatibilityPolicy === "mutualInterestOnly"),
    questionnaireConfig: normalizeEventSuccessQuestionnaireConfig(
      defaults.questionnaireConfig
    ),
    activeStepIndex: 0,
    liveControlRevision: 0,
    assignmentDraftRevision: 0,
    publishedRotationRoundIndex: -1,
    publishedRevealRoundIndex: -1,
    status: "setup",
    revealStatus: "idle",
    activeRevealRoundIndex: 0,
    revealStartedAt: null,
    attendeePrompt: normalizeNullableString(defaults.attendeePrompt),
    createdAt: timestamp,
    updatedAt: timestamp,
    frozenAt: null,
    completedAt: null,
  };
}

export interface NewEventSuccessPlan {
  /** Whether the event already has a plan, read in the transaction. */
  exists: boolean;
  /** Writes the plan. Call after the transaction's reads. */
  create: () => void;
}

/**
 * createEvent's initial plan: builds it from the payload's defaults and
 * reads whether one exists. Null when the defaults are off.
 * @param {object} params The event, its defaults and the transaction.
 * @return {Promise<object|null>} The plan to create, or null.
 */
export async function prepareNewEventSuccessPlan(params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  defaults: EventSuccessPlanDefaults | null | undefined;
  eventId: string;
  event: EventDocument;
  organizerId: string;
  serverTimestamp?: () => FirebaseFirestore.FieldValue;
}): Promise<NewEventSuccessPlan | null> {
  const {db, tx, defaults, eventId} = params;
  if (!defaults?.enabled) return null;
  const plan = buildEventSuccessPlanDoc({defaults, eventId,
    event: params.event, organizerId: params.organizerId,
    serverTimestamp: params.serverTimestamp});
  const ref = db.collection("eventSuccessPlans").doc(eventId);
  const snap = await tx.get(ref);
  return {exists: snap.exists, create: () => {
    tx.create(ref, plan);
  }};
}

/**
 * Creates a plan document in the caller's transaction.
 * @param {FirebaseFirestore.Firestore} db Firestore instance.
 * @param {FirebaseFirestore.Transaction} tx The caller's transaction.
 * @param {string} eventId The plan's event.
 * @param {Record<string, unknown>} plan Built plan document.
 */
export function createEventSuccessPlan(
  db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction,
  eventId: string,
  plan: Record<string, unknown>
): void {
  tx.create(db.collection("eventSuccessPlans").doc(eventId), plan);
}

/**
 * Deletes an event's plan with the event, in the caller's transaction.
 * @param {FirebaseFirestore.Firestore} db Firestore instance.
 * @param {FirebaseFirestore.Transaction} tx The caller's transaction.
 * @param {string} eventId The deleted event.
 */
export function deleteEventSuccessPlan(
  db: FirebaseFirestore.Firestore,
  tx: FirebaseFirestore.Transaction,
  eventId: string
): void {
  tx.delete(db.collection("eventSuccessPlans").doc(eventId));
}
