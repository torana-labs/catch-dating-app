import {typedAnswerMatcher, type TypedAnswerGroup} from "./typedAnswerGroups";

/** Typed event-local soft features. This module never grants their use. */
export type AssignmentFeatureKind =
  "category" | "set" | "number" | "ordinal";
export type AssignmentFeatureMode =
  "preferSimilar" | "preferDifferent" | "balanceAcrossGroups" |
  /** Each unit holds a cross-section of the answer's values. */
  "coverAcrossGroups";

export interface AssignmentFeatureRule {
  featureId: string;
  formId: string;
  versionId: string;
  questionId: string;
  transformVersion: number;
  kind: AssignmentFeatureKind;
  mode: AssignmentFeatureMode;
  weight: number;
  /** The question's own options, then any new typed answer groups. */
  optionIds?: string[];
  /**
   * What the organizer confirmed typed "Other" answers to mean. Added when
   * the rule is loaded (typedAnswerSortings.ts); never saved with it.
   */
  typedAnswerGroups?: TypedAnswerGroup[];
  scoreByOptionId?: Record<string, number>;
  minimum?: number;
  maximum?: number;
}

export type AssignmentFeatureValue =
  {kind: "category" | "ordinal"; optionId: string} |
  {kind: "set"; optionIds: string[]} |
  {kind: "number"; value: number};

export interface EventAssignmentFeatureSnapshot {
  eventId: string;
  organizerId: string;
  uid: string;
  featureId: string;
  formId: string;
  versionId: string;
  questionId: string;
  transformVersion: number;
  responseId: string;
  consentReceiptId: string;
  value: AssignmentFeatureValue;
}

export type NormalizedFeatureValue =
  {kind: "scalar"; value: number} |
  {kind: "category"; value: string} |
  {kind: "set"; values: ReadonlySet<string>};

/** What scoring needs to know about a rule, wherever its values come from. */
export type ScoredRule = Pick<AssignmentFeatureRule,
  "featureId" | "kind" | "mode" | "weight" | "optionIds">;

/** One fact about each guest the organizer already holds, such as a tag. */
export interface GroupingFactValues {
  ruleId: string;
  mode: AssignmentFeatureMode;
  weight: number;
  valuesByUid: ReadonlyMap<string, string>;
}

export interface AssignmentFeatureScoringContext {
  rules: ScoredRule[];
  valuesByUid: Map<string, Map<string, NormalizedFeatureValue>>;
  eligiblePoolByFeature: Map<string, NormalizedFeatureValue[]>;
  missingValueCount: number;
}

const MAX_RULES = 8;
const MAX_WEIGHT = 100;
const MAX_OPTIONS = 40;

/** Consumes only already-authorized snapshots for the current eligible pool. */
export function buildAssignmentFeatureScoringContext(params: {
  eventId: string;
  organizerId: string;
  eligibleUids: string[];
  rules: AssignmentFeatureRule[];
  snapshots: EventAssignmentFeatureSnapshot[];
  facts?: GroupingFactValues[];
}): AssignmentFeatureScoringContext {
  const rules = validateAssignmentFeatureRules(params.rules);
  const eligible = new Set(params.eligibleUids);
  const snapshots = new Map<string, EventAssignmentFeatureSnapshot>();
  for (const snapshot of params.snapshots) {
    if (!eligible.has(snapshot.uid)) continue;
    const key = `${snapshot.uid}|${snapshot.featureId}`;
    if (snapshots.has(key)) {
      throw new Error("Duplicate assignment feature snapshot.");
    }
    snapshots.set(key, snapshot);
  }
  const valuesByUid = new Map<string,
    Map<string, NormalizedFeatureValue>>();
  const eligiblePoolByFeature = new Map<string, NormalizedFeatureValue[]>();
  let missingValueCount = 0;
  for (const rule of rules) {
    const pool: NormalizedFeatureValue[] = [];
    for (const uid of eligible) {
      const value = normalizeAssignmentFeature(rule,
        snapshots.get(`${uid}|${rule.featureId}`),
        {eventId: params.eventId, organizerId: params.organizerId, uid});
      if (!value) {
        missingValueCount++;
        continue;
      }
      const byFeature = valuesByUid.get(uid) ?? new Map();
      byFeature.set(rule.featureId, value);
      valuesByUid.set(uid, byFeature);
      pool.push(value);
    }
    eligiblePoolByFeature.set(rule.featureId, pool);
  }
  const factRules = (params.facts ?? []).map((fact): ScoredRule => {
    const pool: NormalizedFeatureValue[] = [];
    for (const uid of eligible) {
      const found = fact.valuesByUid.get(uid);
      if (found === undefined) {
        missingValueCount++;
        continue;
      }
      const value: NormalizedFeatureValue = {kind: "category", value: found};
      const byFeature = valuesByUid.get(uid) ?? new Map();
      byFeature.set(fact.ruleId, value);
      valuesByUid.set(uid, byFeature);
      pool.push(value);
    }
    eligiblePoolByFeature.set(fact.ruleId, pool);
    return {featureId: fact.ruleId, kind: "category", mode: fact.mode,
      weight: fact.weight, optionIds: [...new Set(pool.flatMap((value) =>
        value.kind === "category" ? [value.value] : []))].sort()};
  });
  return {rules: [...rules, ...factRules], valuesByUid,
    eligiblePoolByFeature, missingValueCount};
}

export function assignmentFeaturePairAdjustment(
  context: AssignmentFeatureScoringContext | undefined,
  uidA: string,
  uidB: string
): number {
  if (!context) return 0;
  return context.rules.reduce((sum, rule) => sum +
    assignmentFeaturePairScore(rule,
      context.valuesByUid.get(uidA)?.get(rule.featureId) ?? null,
      context.valuesByUid.get(uidB)?.get(rule.featureId) ?? null), 0);
}

/** Invalid configuration fails closed before any assignment is generated. */
export function validateAssignmentFeatureRules(
  rules: AssignmentFeatureRule[]
): AssignmentFeatureRule[] {
  if (rules.length > MAX_RULES) {
    throw new Error("Too many assignment features.");
  }
  const ids = new Set<string>();
  for (const rule of rules) {
    if (!["category", "set", "number", "ordinal"].includes(rule.kind) ||
        !["preferSimilar", "preferDifferent", "balanceAcrossGroups",
          "coverAcrossGroups"].includes(rule.mode) ||
        (rule.mode === "coverAcrossGroups" && rule.kind !== "category" &&
          rule.kind !== "set") ||
        !nonempty(rule.featureId) || !nonempty(rule.formId) ||
        !nonempty(rule.versionId) || !nonempty(rule.questionId) ||
        !Number.isSafeInteger(rule.transformVersion) ||
        rule.transformVersion < 1 || ids.has(rule.featureId) ||
        !Number.isFinite(rule.weight) || rule.weight < 0 ||
        rule.weight > MAX_WEIGHT) {
      throw new Error("Invalid assignment feature configuration.");
    }
    ids.add(rule.featureId);
    if (rule.kind === "number" || rule.kind === "ordinal") {
      const scores = rule.kind === "ordinal" ?
        Object.values(rule.scoreByOptionId ?? {}) : [];
      const bounds = rule.kind === "number" ?
        [rule.minimum, rule.maximum] : scores;
      if (bounds.length < 2 || bounds.some((v) =>
        typeof v !== "number" || !Number.isFinite(v)) ||
          Math.min(...bounds as number[]) ===
          Math.max(...bounds as number[]) ||
          !Number.isFinite(Math.max(...bounds as number[]) -
            Math.min(...bounds as number[]))) {
        throw new Error("Invalid assignment feature range.");
      }
      if (rule.kind === "number" &&
          (rule.minimum as number) >= (rule.maximum as number)) {
        throw new Error("Invalid assignment feature range.");
      }
    }
    if (rule.kind !== "number") {
      const options = rule.optionIds ?? [];
      if (!options.length || options.length > MAX_OPTIONS ||
          options.some((id) => !nonempty(id)) ||
          new Set(options).size !== options.length ||
          (rule.kind === "ordinal" &&
            (Object.keys(rule.scoreByOptionId ?? {}).length !==
              options.length || options.some((id) =>
              !Object.hasOwn(rule.scoreByOptionId ?? {}, id))))) {
        throw new Error("Invalid assignment feature options.");
      }
    }
    const typed = rule.typedAnswerGroups;
    if (typed !== undefined) {
      if (rule.kind !== "category" || typed.some(({groupId}) =>
        !rule.optionIds?.includes(groupId))) {
        throw new Error("Invalid typed answer groups.");
      }
      typedAnswerMatcher([], typed);
    }
  }
  return rules;
}

/** Returns null for absent, withheld, stale or unmapped answers. */
export function normalizeAssignmentFeature(
  rule: AssignmentFeatureRule,
  snapshot: EventAssignmentFeatureSnapshot | null | undefined,
  authority: {eventId: string; organizerId: string; uid: string}
): NormalizedFeatureValue | null {
  if (!snapshot || !nonempty(snapshot.consentReceiptId) ||
      snapshot.eventId !== authority.eventId ||
      snapshot.organizerId !== authority.organizerId ||
      snapshot.uid !== authority.uid ||
      snapshot.featureId !== rule.featureId ||
      snapshot.formId !== rule.formId ||
      snapshot.versionId !== rule.versionId ||
      snapshot.questionId !== rule.questionId ||
      snapshot.transformVersion !== rule.transformVersion ||
      snapshot.value.kind !== rule.kind) return null;
  const value = snapshot.value;
  if (value.kind === "number" && rule.kind === "number") {
    if (!Number.isFinite(value.value) ||
        value.value < (rule.minimum as number) ||
        value.value > (rule.maximum as number)) return null;
    return {kind: "scalar", value: (value.value - (rule.minimum as number)) /
      ((rule.maximum as number) - (rule.minimum as number))};
  }
  if (value.kind === "category" && rule.kind === "category") {
    return rule.optionIds?.includes(value.optionId) ?
      {kind: "category", value: value.optionId} : null;
  }
  if (value.kind === "ordinal" && rule.kind === "ordinal") {
    const score = rule.scoreByOptionId?.[value.optionId];
    if (!rule.optionIds?.includes(value.optionId) ||
        typeof score !== "number" || !Number.isFinite(score)) return null;
    const values = Object.values(rule.scoreByOptionId!);
    return {kind: "scalar", value: (score - Math.min(...values)) /
      (Math.max(...values) - Math.min(...values))};
  }
  if (value.kind === "set" && rule.kind === "set") {
    if (!value.optionIds.length || value.optionIds.length > MAX_OPTIONS ||
        new Set(value.optionIds).size !== value.optionIds.length ||
        value.optionIds.some((id) => !rule.optionIds?.includes(id))) {
      return null;
    }
    return {kind: "set", values: new Set(value.optionIds)};
  }
  return null;
}

/** Neutral zero when either person withheld this feature. */
export function assignmentFeaturePairScore(
  rule: ScoredRule,
  a: NormalizedFeatureValue | null,
  b: NormalizedFeatureValue | null
): number {
  if (!a || !b || a.kind !== b.kind ||
      rule.mode === "balanceAcrossGroups" ||
      rule.mode === "coverAcrossGroups") return 0;
  let similarity: number;
  if (a.kind === "scalar" && b.kind === "scalar") {
    similarity = 1 - Math.abs(a.value - b.value);
  } else if (a.kind === "category" && b.kind === "category") {
    similarity = a.value === b.value ? 1 : 0;
  } else if (a.kind === "set" && b.kind === "set") {
    const intersection = [...a.values].filter((v) => b.values.has(v)).length;
    const union = new Set([...a.values, ...b.values]).size;
    if (union === 0) return 0;
    similarity = intersection / union;
  } else return 0;
  return rule.weight * (rule.mode === "preferSimilar" ?
    similarity : 1 - similarity);
}

function nonempty(value: unknown): value is string {
  return typeof value === "string" && value.length > 0 && value.length <= 128;
}
