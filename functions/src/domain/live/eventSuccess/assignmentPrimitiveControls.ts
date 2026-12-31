import {HttpsError} from "firebase-functions/v2/https";
import {
  contestProgressionFor,
  isActivityListRule,
  eventRunSettingsFor,
  eventRunSettingsNotBuilt,
  eventRunSettingsProblems,
  type EventGroupingRule,
  type EventRunSettings,
  type EventRunSettingsPlan,
} from "../../formats/eventRunSettings";
import type {
  EventFormatSnapshot,
  UserProfileDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {runningPreferencesFromUserProfileDoc} from
  "../../../platform/profiles/profileProjection";
import type {AssignmentConstraintConfig} from "./assignmentConstraints";
import type {
  AssignmentAttributeObjectiveConfig,
  AssignmentRotationPolicy,
  AssignmentRotationRepeatStrategy,
} from "./assignmentOptimizer";
import type {PlannerArrivalGroupPolicy} from "./assignmentPlanner";

/** Profile signals an event must name explicitly before they are read. */
export type AssignmentOptInProfileAttribute = "gender" | "ageBand";

export interface AssignmentPrimitiveStructureConfig {
  rotationRepeatStrategy?: unknown;
  maxPairMeetings?: unknown;
  balanceActivityAttributes?: unknown;
  clusterActivityAttributes?: unknown;
  coverActivityAttributes?: unknown;
  arrivalGroupPolicy?: unknown;
  unitSize?: unknown;
  rotationIntervalMinutes?: unknown;
}

const DEFAULT_MAX_PAIR_MEETINGS = 2;
const CURRENT_RUN_PREFERENCES_VERSION = 1;
const DEFAULT_PACE_MIN_SECS_PER_KM = 300;
const DEFAULT_PACE_MAX_SECS_PER_KM = 420;

/**
 * Everything a structure-driven generator hands the assignment engine from
 * the organizer's saved matching choices. Pods and pair rotations both build
 * their engine request from this, so a choice made on the Host structure
 * screen means the same thing on either path.
 */
export interface StructureConfigEngineInputs {
  /** Balance and cluster controls, before spatial-plan constraints. */
  constraints: AssignmentConstraintConfig;
  rotationPolicy: AssignmentRotationPolicy;
  /** Cover controls; balance and cluster stay on `constraints`. */
  attributeObjectives: AssignmentAttributeObjectiveConfig[];
  /** Undefined keeps the engine's unit-kind default. */
  arrivalGroupPolicy: PlannerArrivalGroupPolicy | undefined;
  /** Every rule the event groups by, in the one shape. */
  rules: EventGroupingRule[];
  /** Whether guests sign up as one person, a pair or a team. */
  entry: EventRunSettings["entry"];
  /** Sensitive profile signals the event named; empty when none. */
  optInProfileAttributes: ReadonlySet<AssignmentOptInProfileAttribute>;
}

/** The roster fields the opt-in attribute projection reads. */
export interface StructureConfigRosterEntry {
  activityAttributes: Record<string, string | number | boolean | null>;
  gender?: string;
  profile: {dateOfBirth?: {toDate(): Date} | null};
}

/**
 * Maps a saved plan to every engine input it drives. Its grouping rules come
 * from the event's run settings, whichever fields they were saved in.
 * @param {object} plan The saved plan.
 * @param {EventFormatSnapshot | undefined} eventFormat The event's format.
 * @return {StructureConfigEngineInputs} Engine inputs.
 */
export function engineInputsForPlan(
  plan: EventRunSettingsPlan & {
    structureConfig?: AssignmentPrimitiveStructureConfig;
    selectedModuleIds?: unknown;
  },
  eventFormat?: EventFormatSnapshot
): StructureConfigEngineInputs {
  const settings = eventRunSettingsFor(plan, eventFormat);
  const formRuleIds = new Set(
    (plan.assignmentFeatureRules ?? []).map((rule) => rule.featureId));
  // Older plans carry only what the engine already does.
  const alone = (plan.entry?.kind ?? "person") === "person";
  const matches = contestProgressionFor(settings) !== null;
  const chosen = plan.runSettings !== undefined || !alone || matches ||
    plan.progression !== undefined || plan.result !== undefined ||
    settings.messages.length > 0;
  const problems = !chosen ? [] : [
    ...eventRunSettingsProblems(settings, formRuleIds,
      Array.isArray(plan.selectedModuleIds) ? plan.selectedModuleIds : []),
    ...eventRunSettingsNotBuilt(settings),
    ...entryProblems(settings.entry, plan.structureConfig),
    ...matches ? matchProblems(plan.structureConfig) :
      formatProblems(plan, settings, eventFormat),
  ];
  if (problems.length > 0) {
    throw new HttpsError("failed-precondition", problems.join(" "));
  }
  // Form rules reach the engine with each guest's permission, separately.
  const rules = settings.rules.filter(({fact}) => fact.source !== "form");
  const named = (mode: EventGroupingRule["mode"]) => rules
    .filter((rule) => rule.mode === mode && isActivityListRule(rule))
    .map(({fact}) => fact.key);
  const balanceAttributes = named("balance");
  const clusterAttributes = named("together");
  return {
    constraints: balanceAttributes.length + clusterAttributes.length === 0 ?
      {} : {activity: {balanceAttributes, clusterAttributes}},
    rotationPolicy: rotationPolicyForStructureConfig(plan.structureConfig),
    attributeObjectives: named("oneOfEach")
      .map((attribute) => ({attribute, mode: "cover", weight: 40})),
    arrivalGroupPolicy:
      arrivalGroupPolicyForStructureConfig(plan.structureConfig),
    rules: settings.rules,
    entry: settings.entry,
    optInProfileAttributes: new Set(rules
      .filter(({fact}) => fact.source === "profile")
      .map(({fact}) => fact.key as AssignmentOptInProfileAttribute)),
  };
}

function matchProblems(
  structure?: AssignmentPrimitiveStructureConfig
): string[] {
  return typeof structure?.rotationIntervalMinutes === "number" ?
    ["Rounds can't run beside matches or stage turns. Turn off rounds."] : [];
}

/** Events without matches still take these two from their format. */
function formatProblems(
  plan: EventRunSettingsPlan,
  settings: EventRunSettings,
  eventFormat?: EventFormatSnapshot
): string[] {
  if (plan.runSettings !== undefined) return [];
  const format = eventRunSettingsFor({}, eventFormat);
  return settings.progression.kind === format.progression.kind &&
    settings.result.kind === format.result.kind ? [] :
    ["This event's format decides how it moves on and what is recorded. " +
      "Choose matches or stage turns to change that."];
}

/** Why pairs or teams cannot stay together in groups shaped like this. */
function entryProblems(
  entry: EventRunSettings["entry"],
  structure?: AssignmentPrimitiveStructureConfig
): string[] {
  if (entry.kind === "person") return [];
  const problems: string[] = [];
  if (typeof structure?.rotationIntervalMinutes === "number") {
    problems.push("Groups change every round here, so pairs and teams " +
      "can't stay together. Turn off rounds, or have people sign up alone.");
  }
  if (typeof structure?.unitSize === "number" &&
      structure.unitSize !== entry.maxMembers) {
    problems.push(`Groups hold ${structure.unitSize}, but a ${entry.kind} ` +
      `has up to ${entry.maxMembers}. Use the same number for both.`);
  }
  return problems;
}

/**
 * Returns a roster entry's engine attributes, adding gender or age band only
 * when the structure config opted in to them.
 * @param {StructureConfigRosterEntry} entry Roster participant.
 * @param {StructureConfigEngineInputs} inputs Structure engine inputs.
 * @param {number} atMillis Age reference instant (event start).
 * @return {Record<string, string | number | boolean | null>} Attributes.
 */
export function activityAttributesForRosterEntry(
  entry: StructureConfigRosterEntry,
  inputs: Pick<StructureConfigEngineInputs, "optInProfileAttributes">,
  atMillis: number
): Record<string, string | number | boolean | null> {
  return withOptInProfileAttributes({
    attributes: entry.activityAttributes,
    optIn: inputs.optInProfileAttributes,
    gender: entry.gender,
    dateOfBirth: entry.profile.dateOfBirth,
    atMillis,
  });
}

/**
 * Maps saved structure controls to optimizer rotation policy.
 * @param {AssignmentPrimitiveStructureConfig} config Saved structure config.
 * @return {AssignmentRotationPolicy} Optimizer rotation policy.
 */
export function rotationPolicyForStructureConfig(
  config?: AssignmentPrimitiveStructureConfig
): AssignmentRotationPolicy {
  return {
    repeatStrategy: repeatStrategyFor(config?.rotationRepeatStrategy),
    maxPairMeetings: boundedInteger(
      config?.maxPairMeetings,
      1,
      10
    ) ?? DEFAULT_MAX_PAIR_MEETINGS,
  };
}

/**
 * Reads the saved arrival-group policy; undefined means unit-kind default.
 * @param {AssignmentPrimitiveStructureConfig} config Saved structure config.
 * @return {PlannerArrivalGroupPolicy | undefined} Policy.
 */
function arrivalGroupPolicyForStructureConfig(
  config?: AssignmentPrimitiveStructureConfig
): PlannerArrivalGroupPolicy | undefined {
  const value = config?.arrivalGroupPolicy;
  return value === "keepTogether" || value === "spread" ||
    value === "ignore" ? value : undefined;
}

/**
 * Adds opted-in profile signals to a participant's attribute bag. Absent
 * opt-in, the bag is returned unchanged, so gender and age never reach the
 * engine for an event that did not name them.
 * @param {object} params Participant signals and the opted-in set.
 * @return {Record<string, string | number | boolean | null>} Attributes.
 */
export function withOptInProfileAttributes(params: {
  attributes: Record<string, string | number | boolean | null>;
  optIn: ReadonlySet<AssignmentOptInProfileAttribute>;
  gender?: string;
  dateOfBirth?: {toDate(): Date} | null;
  atMillis: number;
}): Record<string, string | number | boolean | null> {
  if (params.optIn.size === 0) return params.attributes;
  const next = {...params.attributes};
  if (params.optIn.has("gender") && params.gender !== undefined &&
      params.gender.length > 0) {
    next.gender = params.gender;
  }
  if (params.optIn.has("ageBand")) {
    const band = ageBandAt(params.dateOfBirth, params.atMillis);
    if (band !== null) next.ageBand = band;
  }
  return next;
}

/**
 * Buckets an age into coarse bands so the engine never sees a birth date.
 * @param {object | null | undefined} dateOfBirth Firestore timestamp.
 * @param {number} atMillis Reference instant (event start).
 * @return {string | null} Age band or null when unknown.
 */
export function ageBandAt(
  dateOfBirth: {toDate(): Date} | null | undefined,
  atMillis: number
): string | null {
  if (dateOfBirth === null || dateOfBirth === undefined ||
      typeof dateOfBirth.toDate !== "function") return null;
  const birth = dateOfBirth.toDate();
  if (Number.isNaN(birth.getTime())) return null;
  const at = new Date(atMillis);
  let age = at.getUTCFullYear() - birth.getUTCFullYear();
  if (at.getUTCMonth() < birth.getUTCMonth() ||
      (at.getUTCMonth() === birth.getUTCMonth() &&
        at.getUTCDate() < birth.getUTCDate())) age--;
  if (age < 18 || age > 120) return null;
  if (age < 25) return "18-24";
  if (age < 30) return "25-29";
  if (age < 35) return "30-34";
  if (age < 40) return "35-39";
  if (age < 50) return "40-49";
  return "50+";
}

/**
 * Extracts assignment-visible activity attributes from a user profile.
 * @param {Partial<UserProfileDocument>} profile User profile data.
 * @return {Record<string, string | number | boolean | null>} Attributes.
 */
export function activityAttributesForProfile(
  profile: Partial<UserProfileDocument>
): Record<string, string | number | boolean | null> {
  const attributes: Record<string, string | number | boolean | null> = {};
  const running = runningPreferencesFromUserProfileDoc(
    profile as UserProfileDocument
  );
  if (hasRunPreferenceSignal(running)) {
    const paceBand = paceBandForRange(
      running.paceMinSecsPerKm,
      running.paceMaxSecsPerKm
    );
    if (paceBand !== undefined) {
      attributes.paceBand = paceBand;
    }
  }
  return attributes;
}

/** Preserves event-scoped pace and skill answers for assignment constraints. */
export function activityAttributesForRuntimeProfile(profile: {
  paceBand: "competitive" | "fast" | "moderate" | "easy" | null;
  skillBand: "beginner" | "intermediate" | "advanced" | null;
}): Record<string, string | number | boolean | null> {
  return {
    ...(profile.paceBand ? {paceBand: profile.paceBand} : {}),
    ...(profile.skillBand ? {skillBand: profile.skillBand} : {}),
  };
}

/**
 * Buckets a running pace range into optimizer-friendly pace bands.
 * @param {number} minSecsPerKm Lower pace bound in seconds per kilometer.
 * @param {number} maxSecsPerKm Upper pace bound in seconds per kilometer.
 * @return {string | undefined} Pace band when the range is usable.
 */
export function paceBandForRange(
  minSecsPerKm: number,
  maxSecsPerKm: number
): "competitive" | "fast" | "moderate" | "easy" | undefined {
  if (
    !Number.isFinite(minSecsPerKm) ||
    !Number.isFinite(maxSecsPerKm) ||
    minSecsPerKm <= 0 ||
    maxSecsPerKm <= 0
  ) {
    return undefined;
  }
  const average = (minSecsPerKm + maxSecsPerKm) / 2;
  if (average <= 300) return "competitive";
  if (average <= 360) return "fast";
  if (average <= 420) return "moderate";
  return "easy";
}

/**
 * Normalizes repeat policy names.
 * @param {unknown} value Raw saved repeat strategy.
 * @return {AssignmentRotationRepeatStrategy} Supported repeat strategy.
 */
function repeatStrategyFor(value: unknown): AssignmentRotationRepeatStrategy {
  return value === "allowWhenExhausted" ? "allowWhenExhausted" : "avoid";
}

/**
 * Returns an integer in range from a raw saved value.
 * @param {unknown} value Raw numeric value.
 * @param {number} min Minimum accepted value.
 * @param {number} max Maximum accepted value.
 * @return {number | null} Bounded integer.
 */
function boundedInteger(
  value: unknown,
  min: number,
  max: number
): number | null {
  if (typeof value !== "number" || !Number.isFinite(value)) return null;
  return Math.max(min, Math.min(max, Math.floor(value)));
}

/**
 * Treats default run preferences as missing rather than assignment signal.
 * @param {object} running Normalized running preferences.
 * @return {boolean} Whether the runner supplied meaningful preferences.
 */
function hasRunPreferenceSignal(
  running: ReturnType<typeof runningPreferencesFromUserProfileDoc>
): boolean {
  return Boolean(
    running.version >= CURRENT_RUN_PREFERENCES_VERSION ||
    running.preferredDistances.length ||
    running.runningReasons.length ||
    running.preferredRunTimes.length ||
    running.paceMinSecsPerKm !== DEFAULT_PACE_MIN_SECS_PER_KM ||
    running.paceMaxSecsPerKm !== DEFAULT_PACE_MAX_SECS_PER_KM
  );
}
