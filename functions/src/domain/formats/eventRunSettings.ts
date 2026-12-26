import type {
  EventFormatSnapshot,
  EventSuccessPlanDocument,
} from "../../shared/generated/firestoreAdminTypes";
import {
  EventSuccessDurationShape,
  EventSuccessUnitOutcome,
  eventSuccessPrimitivesFor,
} from "./formatPrimitives";

// How one event runs, as one set of values. A plan saved before runSettings
// existed gets the values its older fields already mean, so callers read one
// shape and never check which kind of event it is.

export type EventRunSettings =
  NonNullable<EventSuccessPlanDocument["runSettings"]>;
export type EventGroupingRule = EventRunSettings["rules"][number];

type Plan = Pick<EventSuccessPlanDocument,
  "runSettings" | "structureConfig" | "assignmentFeatureRules">;
type GroupingMode = EventGroupingRule["mode"];
/** The structure's three lists; the generated type leaves them unknown. */
type AttributeLists = Partial<Record<"balanceActivityAttributes" |
  "clusterActivityAttributes" | "coverActivityAttributes", string[]>>;

const PROFILE_FACTS: ReadonlySet<string> = new Set(["gender", "ageBand"]);
const FORM_MODES = {
  preferSimilar: "together",
  preferDifferent: "split",
  balanceAcrossGroups: "balance",
  coverAcrossGroups: "oneOfEach",
} as const satisfies Record<string, GroupingMode>;

/** The settings an event runs with, saved or worked out from older fields. */
export function eventRunSettingsFor(
  plan: Plan,
  eventFormat: EventFormatSnapshot | undefined
): EventRunSettings {
  if (plan.runSettings) return plan.runSettings;
  const {durationShape, unitOutcome} = eventSuccessPrimitivesFor(eventFormat);
  return {
    version: 1,
    // Every event so far takes people one at a time.
    entry: {kind: "person", minMembers: 1, maxMembers: 1, placeSolo: true},
    rules: rulesFromOlderFields(plan),
    progression: {kind: progressionFor(durationShape)},
    result: {kind: resultFor(unitOutcome)},
  };
}

/**
 * Why these settings cannot run, in words an organizer can act on. Empty when
 * they can. Nothing falls back to a different setting silently.
 */
export function eventRunSettingsProblems(
  settings: EventRunSettings,
  formRuleIds: ReadonlySet<string> = new Set()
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
  if (result.kind === "judged") {
    if (progression.kind !== "turns") {
      problems.push("Judges score one entry at a time, so give entries turns.");
    }
    if (result.minimumMark >= result.maximumMark) {
      problems.push("The lowest mark must be below the highest.");
    }
  }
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

/** One rule list from the three attribute lists and the form rules. */
function rulesFromOlderFields(plan: Plan): EventGroupingRule[] {
  const structure = plan.structureConfig as AttributeLists | undefined;
  const claimed = new Set<string>();
  const lists: Array<[GroupingMode, string[] | undefined]> = [
    ["balance", structure?.balanceActivityAttributes],
    ["together", structure?.clusterActivityAttributes],
    ["oneOfEach", structure?.coverActivityAttributes],
  ];
  const attributes = lists.flatMap(([mode, keys]) => (keys ?? [])
    .flatMap((key) => {
    // An attribute named twice counts once, in this order, as the engine does.
      if (claimed.has(key)) return [];
      claimed.add(key);
      return [{
        fact: {
          source: PROFILE_FACTS.has(key) ?
          "profile" as const : "activity" as const,
          key,
        },
        mode,
        strength: "medium" as const,
      }];
    }));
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
