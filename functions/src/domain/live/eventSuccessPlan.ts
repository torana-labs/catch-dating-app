import * as admin from "firebase-admin";
import {
  eventSuccessPlaybookShapes, eventSuccessStructureDefaults,
  type EventSuccessStructureDefault,
} from "../../platform/generated/eventSuccessPlaybookShapes";
import type {
  EventDocument, EventFormatSnapshot, OrganizerDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {CreateEventCallablePayload} from
  "../../platform/generated/createEventCallablePayload";
import {requireScheduledEvent} from "../events/configuredEvent";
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
  if (!source) return fallback;
  // Everything the host set is kept: the layout, court or table capacity,
  // repeat rules and arrival groups, not only the group size.
  return {
    ...source,
    unitCount: source.unitCount ?? fallback.unitCount,
    rotationIntervalMinutes:
      source.rotationIntervalMinutes ?? fallback.rotationIntervalMinutes,
    revealCountdownSeconds:
      source.revealCountdownSeconds ?? fallback.revealCountdownSeconds,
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
  const shape = structureDefaultFor(interactionModel);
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
 * Returns the interaction model's default structure from the catalog the
 * Host app reads too (contracts/catalogs/event_success_playbook_shapes.json).
 * @param {string} interactionModel Event interaction model.
 * @param {number} targetAttendeeCount Event target size.
 * @return {object} Structure config.
 */
function defaultEventSuccessStructureConfigFor(
  interactionModel: EventFormatSnapshot["interactionModel"],
  targetAttendeeCount: number
): EventSuccessStructureConfigPayload {
  const shape = structureDefaultFor(interactionModel);
  const {resource} = shape;
  return {
    unitKind: shape.unitKind,
    unitSize: shape.unitSize === "attendees" ?
      targetAttendeeCount : shape.unitSize,
    unitCount: shape.unitCount,
    rotationIntervalMinutes: shape.rotationIntervalMinutes,
    topology: shape.topology,
    ...(resource ? {resourceCapacity: {
      concurrentUnits: recommendedUnits(shape, targetAttendeeCount),
      resourceLabelId: resource.labelId,
      seatsPerUnit: resource.seatsPerUnit,
    }} : {}),
    revealCountdownSeconds: 10,
  };
}

/** The model's catalog entry; an unknown model runs as pace pods. */
function structureDefaultFor(
  interactionModel: EventFormatSnapshot["interactionModel"]
): EventSuccessStructureDefault {
  return eventSuccessStructureDefaults[interactionModel] ??
    eventSuccessStructureDefaults.pacePods;
}

/** Courts or tables the catalog recommends for this many guests. */
function recommendedUnits(
  shape: EventSuccessStructureDefault,
  attendees: number
): number | null {
  const seats = shape.resource?.seatsPerUnit;
  return shape.resource?.concurrentUnits === "attendeesPerSeat" && seats ?
    Math.ceil(attendees / seats) : null;
}

/**
 * The organizer's saved live event guide as this event's plan defaults. The
 * Host app applies the same rules when a practice run starts from the guide
 * (OrganizerHostDefaults.eventSuccessForFormat).
 *
 * Every published event has a plan, so a guide that is off or was never set
 * gives the format's own defaults. Tools and groups come along only when the
 * guide is for the event's playbook; the goal, guest prompt and questions
 * always do.
 * @param {object=} hostDefaults The organizer's saved defaults.
 * @param {EventFormatSnapshot} eventFormat The event's format.
 * @param {number} targetAttendeeCount The event's size.
 * @return {object} Plan defaults.
 */
export function eventSuccessDefaultsFromGuide(
  hostDefaults: OrganizerDocument["hostDefaults"],
  eventFormat: EventFormatSnapshot,
  targetAttendeeCount: number
): EventSuccessPlanDefaults {
  const byActivity = hostDefaults?.eventSuccessByActivityKind as
    Record<string, EventSuccessPlanDefaults> | undefined;
  const guide = byActivity?.[eventFormat.activityKind] ??
    hostDefaults?.eventSuccess as EventSuccessPlanDefaults | undefined;
  if (!guide?.enabled) return {enabled: true};
  const primitives = eventSuccessPrimitivesFor(eventFormat);
  const interactionModel = effectiveInteractionModelFor(
    eventFormat.interactionModel, primitives.assignmentAlgorithm);
  const playbookId = normalizeString(eventFormat.defaultPlaybookId) ??
    defaultEventSuccessPlaybookIdFor(interactionModel, primitives);
  const {structureConfig, selectedModuleIds, compatibilityAffectsRanking,
    hostGoal, attendeePrompt, questionnaireConfig} = guide;
  return {
    enabled: true, playbookId,
    ...(hostGoal !== undefined ? {hostGoal} : {}),
    ...(attendeePrompt !== undefined ? {attendeePrompt} : {}),
    ...(questionnaireConfig !== undefined ? {questionnaireConfig} : {}),
    ...(guide.playbookId === playbookId ? {
      ...(selectedModuleIds !== undefined ? {selectedModuleIds} : {}),
      ...(compatibilityAffectsRanking !== undefined ?
        {compatibilityAffectsRanking} : {}),
      ...(structureConfig !== undefined ? {structureConfig:
        structureForThisSize(structureConfig, structureDefaultFor(
          interactionModel), playbookId, targetAttendeeCount)} : {}),
    } : {}),
  };
}

/**
 * A guide is saved without a guest count, so the app sizes "everyone" and
 * the number of tables for the playbook's typical event. Those follow this
 * event's size; a number the host changed stays.
 * @param {object} saved The guide's structure.
 * @param {object} shape The interaction model's catalog entry.
 * @param {string} playbookId The guide's playbook.
 * @param {number} attendees This event's size.
 * @return {object} The structure for this event.
 */
function structureForThisSize(
  saved: EventSuccessStructureConfigPayload,
  shape: EventSuccessStructureDefault,
  playbookId: string,
  attendees: number
): EventSuccessStructureConfigPayload {
  if (saved.unitKind === "wholeGroup") {
    return {...saved, unitSize: attendees};
  }
  const capacity = eventSuccessPlaybookShapes.find((playbook) =>
    playbook.playbookId === playbookId)?.capacity;
  const saveSize = capacity ?
    Math.round((capacity.min + capacity.max) / 2) : null;
  const units = saveSize === null ? null : recommendedUnits(shape, saveSize);
  const resource = saved.resourceCapacity as
    {concurrentUnits?: number | null} | null | undefined;
  if (units === null || resource?.concurrentUnits !== units) return saved;
  return {...saved, resourceCapacity: {...resource,
    concurrentUnits: recommendedUnits(shape, attendees)}} as typeof saved;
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
  const targetAttendeeCount = planAttendeeCount(
    params.targetAttendeeCount ?? params.event.capacityLimit);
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

/** The head count a plan is made for. */
function planAttendeeCount(capacity: unknown): number {
  return clampInteger(capacity, 1, 1000, 20);
}

export interface NewEventSuccessPlan {
  /** Whether the event already has a plan, read in the transaction. */
  exists: boolean;
  /** Writes the plan. Call after the transaction's reads. */
  create: () => void;
}

export interface NewEventSuccessPlanParams {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  defaults?: EventSuccessPlanDefaults | null;
  /** The organizer's saved defaults; their live guide starts the plan. */
  savedGuide?: {hostDefaults: OrganizerDocument["hostDefaults"]};
  eventId: string;
  event: EventDocument;
  organizerId: string;
  serverTimestamp?: () => FirebaseFirestore.FieldValue;
}

/**
 * Builds a new event's plan from the payload's defaults, or from the
 * organizer's saved guide when publishing passes it.
 * @param {object} params The event and its defaults.
 * @return {object|null} The plan document, or null when defaults are off.
 */
export function newEventSuccessPlanDoc(
  params: Omit<NewEventSuccessPlanParams, "db" | "tx">
): Record<string, unknown> | null {
  const {eventId, savedGuide, event} = params;
  const defaults = savedGuide ? eventSuccessDefaultsFromGuide(
    savedGuide.hostDefaults, requireScheduledEvent(event).eventFormat,
    planAttendeeCount(event.capacityLimit)) : params.defaults;
  if (!defaults?.enabled) return null;
  return buildEventSuccessPlanDoc({defaults, eventId, event,
    organizerId: params.organizerId,
    serverTimestamp: params.serverTimestamp});
}

/**
 * A new event's initial plan, and whether one exists already. Null when the
 * defaults are off.
 * @param {object} params The event, its defaults and the transaction.
 * @return {Promise<object|null>} The plan to create, or null.
 */
export async function prepareNewEventSuccessPlan(
  params: NewEventSuccessPlanParams
): Promise<NewEventSuccessPlan | null> {
  const plan = newEventSuccessPlanDoc(params);
  if (!plan) return null;
  const ref = params.db.collection("eventSuccessPlans").doc(params.eventId);
  const snap = await params.tx.get(ref);
  return {exists: snap.exists, create: () => {
    params.tx.create(ref, plan);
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
