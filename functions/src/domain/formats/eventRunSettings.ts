import type {
  EventFormatSnapshot,
  EventSuccessPlanDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {
  EventSuccessDurationShape,
  EventSuccessUnitOutcome,
  eventSuccessPrimitivesFor,
} from "./formatPrimitives";

// How one event runs, as one set of values. A plan saved before runSettings
// existed gets the values its older fields already mean, so callers read one
// shape and never check which kind of event it is.

export type EventRunSettings =
  Required<NonNullable<EventSuccessPlanDocument["runSettings"]>>;
export type EventGroupingRule = EventRunSettings["rules"][number];

type GroupingMode = EventGroupingRule["mode"];

/** The parts of a plan that say how its event runs, as they were saved. */
export interface EventRunSettingsPlan {
  runSettings?: EventSuccessPlanDocument["runSettings"];
  entry?: EventRunSettings["entry"];
  progression?: EventRunSettings["progression"];
  result?: EventRunSettings["result"];
  messages?: EventRunSettings["messages"];
  guestPhotos?: EventRunSettings["guestPhotos"];
  structureConfig?: {
    balanceActivityAttributes?: unknown;
    clusterActivityAttributes?: unknown;
    coverActivityAttributes?: unknown;
  };
  assignmentFeatureRules?: ReadonlyArray<{
    featureId: string;
    mode: keyof typeof FORM_MODES;
    weight: number;
  }>;
}

/** Facts the older attribute lists can name, and where each one lives. */
const ATTRIBUTE_SOURCES: ReadonlyMap<unknown, "activity" | "profile"> =
  new Map([
    ["paceBand", "activity"],
    ["skillBand", "activity"],
    ["roleBand", "activity"],
    // Private: read only when the event names them.
    ["gender", "profile"],
    ["ageBand", "profile"],
  ] as const);
/** Whether someone has been to one of the organizer's events before. */
export const ATTENDANCE_FACT = "returning";

/**
 * Whether the older activity lists can carry this rule. They know a few
 * attributes at one strength; every other rule is scored as a fact.
 */
export function isActivityListRule(
  {fact, mode, strength}: EventGroupingRule
): boolean {
  return strength === "medium" && mode !== "split" &&
    ATTRIBUTE_SOURCES.get(fact.key) === fact.source;
}

const FORM_MODES = {
  preferSimilar: "together",
  preferDifferent: "split",
  balanceAcrossGroups: "balance",
  coverAcrossGroups: "oneOfEach",
} as const satisfies Record<string, GroupingMode>;

/** How a form rule is saved: the inverse of what rulesFromOlderFields reads. */
export function formRuleChoice({mode, strength}: EventGroupingRule):
  {mode: keyof typeof FORM_MODES; weight: number} {
  const saved = (Object.keys(FORM_MODES) as Array<keyof typeof FORM_MODES>)
    .find((key) => FORM_MODES[key] === mode)!;
  return {mode: saved,
    weight: {light: 1, medium: 2, strong: 3}[strength]};
}

/** The settings an event runs with, saved or worked out from older fields. */
export function eventRunSettingsFor(
  plan: EventRunSettingsPlan,
  eventFormat: EventFormatSnapshot | undefined
): EventRunSettings {
  // Nothing is sent and no guest adds a photo until the host says so.
  if (plan.runSettings) {
    return {messages: [], guestPhotos: false, ...plan.runSettings};
  }
  const {durationShape, unitOutcome} = eventSuccessPrimitivesFor(eventFormat);
  return {
    version: 1,
    entry: plan.entry ??
      {kind: "person", minMembers: 1, maxMembers: 1, placeSolo: true},
    rules: rulesFromOlderFields(plan),
    progression: plan.progression ?? {kind: progressionFor(durationShape)},
    result: plan.result ?? {kind: resultFor(unitOutcome)},
    messages: plan.messages ?? [],
    guestPhotos: plan.guestPhotos ?? false,
  };
}

/** Matches, or turns on a stage, each planned one by one. */
export type ContestProgression = Extract<EventRunSettings["progression"], {
  kind: "pools" | "knockout" | "poolsThenKnockout" | "turns";
}>;

/** How this event's matches or turns run, or null when it has none. */
export function contestProgressionFor(
  {progression}: Pick<EventRunSettings, "progression">
): ContestProgression | null {
  return progression.kind === "continuous" || progression.kind === "rounds" ?
    null : progression;
}

/**
 * Why these settings cannot run, in words an organizer can act on. Empty when
 * they can. Nothing falls back to a different setting silently.
 */
export function eventRunSettingsProblems(
  settings: EventRunSettings,
  formRuleIds: ReadonlySet<string> = new Set(),
  moduleIds: readonly string[] = []
): string[] {
  const {entry, progression, result, rules} = settings;
  const problems: string[] = [];
  if (entry.minMembers > entry.maxMembers) {
    problems.push("The smallest entry is larger than the largest.");
  }
  if (entry.kind === "person" && entry.maxMembers !== 1) {
    problems.push("A person enters alone, so an entry has one member.");
  }
  if (entry.kind === "pair" && entry.maxMembers !== 2) {
    problems.push("A pair has two members.");
  }
  if (entry.kind === "team" && entry.maxMembers < 2) {
    problems.push("A team needs room for at least two members.");
  }
  const contests = progression.kind === "pools" ||
    progression.kind === "knockout" ||
    progression.kind === "poolsThenKnockout";
  if (contests !== (result.kind === "match")) {
    problems.push(contests ?
      "Pools and knockouts need a match result." :
      "A match result needs pools or a knockout.");
  }
  if (result.kind === "match" && result.allowDraw &&
      progression.kind !== "pools") {
    problems.push("A knockout match needs a winner, so it cannot be drawn.");
  }
  if (progression.kind === "poolsThenKnockout" &&
      progression.advancePerPool >= progression.poolSize) {
    problems.push("Fewer entries must go through than each pool holds.");
  }
  if (progression.kind === "turns" && result.kind !== "judged" &&
      result.kind !== "none") {
    problems.push("Stage turns are marked by judges, or not at all.");
  }
  if (result.kind === "judged") {
    if (progression.kind !== "turns") {
      problems.push("Judges score one entry at a time, so give entries turns.");
    }
    if (result.minimumMark >= result.maximumMark) {
      problems.push("The lowest mark must be below the highest.");
    }
  }
  problems.push(...guestMessageProblems(settings, moduleIds));
  const seen = new Set<string>();
  for (const {fact} of rules) {
    const id = `${fact.source}.${fact.key}`;
    if (seen.has(id)) problems.push(`Two rules use the same fact: ${id}.`);
    seen.add(id);
    if (fact.source === "form" && !formRuleIds.has(fact.key)) {
      problems.push(`No form question is mapped for ${fact.key}.`);
    }
  }
  return problems;
}

/**
 * Why the event can't tell its guests what the host picked. moduleIds are the
 * plan's tools.
 */
export function guestMessageProblems(
  {messages, progression, result}: EventRunSettings,
  moduleIds: readonly string[] = []
): string[] {
  const problems: string[] = [];
  if (messages.includes("upNext") && progression.kind === "continuous") {
    problems.push("Guests can't be told when they're up next, because this " +
      "event has no rounds, matches or stage turns.");
  }
  if (messages.includes("results") &&
      (result.kind === "none" || result.kind === "completion")) {
    problems.push("Guests can't be told the results, because this event " +
      "doesn't record any.");
  }
  if (moduleIds.includes("live_reveal") &&
      messages.some((kind) => kind !== "results")) {
    problems.push("Groups are a surprise at this event, so guests can't be " +
      "told theirs by message. Turn off the reveal first.");
  }
  return problems;
}

/**
 * What the engine cannot do with these settings yet. Callers refuse with the
 * reason, so an event never quietly runs as something else.
 */
export function eventRunSettingsNotBuilt(settings: EventRunSettings):
  string[] {
  const {entry, rules} = settings;
  const reasons: string[] = [];
  if (entry.kind !== "person" && !entry.placeSolo) {
    reasons.push("People who come alone always get a place in a group.");
  }
  for (const {fact} of rules) {
    const known = fact.source === "form" || fact.source === "contactTag" ||
      (fact.source === "attendance" ? fact.key === ATTENDANCE_FACT :
        ATTRIBUTE_SOURCES.get(fact.key) === fact.source);
    if (!known) reasons.push(`Groups can't use ${fact.key} yet.`);
  }
  return reasons;
}

/** One rule list from the three attribute lists and the form rules. */
function rulesFromOlderFields(plan: EventRunSettingsPlan):
  EventGroupingRule[] {
  const structure = plan.structureConfig;
  const claimed = new Set<unknown>();
  const listed = (mode: GroupingMode, keys: unknown): EventGroupingRule[] =>
    (Array.isArray(keys) ? keys : []).flatMap((key: unknown) => {
      const source = ATTRIBUTE_SOURCES.get(key);
      // A fact named twice counts once, in the order the lists are read.
      if (source === undefined || claimed.has(key)) return [];
      claimed.add(key);
      return [{fact: {source, key: String(key)}, mode, strength: "medium"}];
    });
  const attributes = [
    ...listed("balance", structure?.balanceActivityAttributes),
    ...listed("together", structure?.clusterActivityAttributes),
    ...listed("oneOfEach", structure?.coverActivityAttributes),
  ];
  const form = (plan.assignmentFeatureRules ?? [])
    // A rule with no weight changes nothing.
    .filter((rule) => rule.weight > 0)
    .map((rule) => ({
      fact: {source: "form" as const, key: rule.featureId},
      mode: FORM_MODES[rule.mode],
      strength: strengthFor(rule.weight),
    }));
  return [...attributes, ...form];
}

/** The same three steps the Host rule sheet saves (formatsRuleStrength). */
function strengthFor(weight: number): EventGroupingRule["strength"] {
  if (weight <= 1) return "light";
  return weight <= 2 ? "medium" : "strong";
}

function progressionFor(shape: EventSuccessDurationShape):
  "continuous" | "rounds" {
  return shape === "continuous" ? "continuous" : "rounds";
}

function resultFor(outcome: EventSuccessUnitOutcome):
  "none" | "completion" | "points" | "rank" {
  return outcome === "score" ? "points" : outcome;
}
