import type {NormalizedFeatureValue, AssignmentFeatureMode} from
  "./assignmentFeatureScoring";

/** Numbers this close, on the question's own scale, count as alike. */
const CLOSE = 0.25;

/** How one rule turned out, in words for the organizer. */
export interface GroupingRuleResult {
  ruleId: string;
  summary: string;
}

export interface GroupingRuleToDescribe {
  ruleId: string;
  label: string;
  mode: AssignmentFeatureMode;
  valuesByUid: ReadonlyMap<string, NormalizedFeatureValue>;
}

/**
 * Says how the finished groups turned out against each rule: how many groups
 * did what the rule asked, and how many people had nothing to go on. Only
 * counts, never who. A group needs two known answers to be judged.
 */
export function groupingRuleResults(params: {
  rules: GroupingRuleToDescribe[];
  /** Every group made, in every round, as the guests in it. */
  groups: string[][];
  guestUids: string[];
  /** What a group is called, one and many. */
  noun: {one: string; many: string};
}): GroupingRuleResult[] {
  const {groups, guestUids, noun} = params;
  return params.rules.map(({ruleId, label, mode, valuesByUid}) => {
    const judged = groups.flatMap((uids) => {
      const values = uids.flatMap((uid) => valuesByUid.get(uid) ?? []);
      return values.length < 2 ? [] : [alike(values)];
    });
    const wantsAlike = mode === "preferSimilar";
    const met = judged.filter((same) => same === wantsAlike).length;
    const missing = guestUids.filter((uid) => !valuesByUid.has(uid)).length;
    const sentences = [
      judged.length === 0 ? "Not enough answers to compare." :
        `${met} of ${judged.length} ` +
        `${judged.length === 1 ? noun.one : noun.many} ` +
        `${met === 1 ? "is" : "are"} ${wantsAlike ? "alike" : "mixed"}.`,
      ...(missing === 0 ? [] : [
        `No answer to use for ${missing} ` +
        `${missing === 1 ? "person" : "people"}.`]),
    ];
    return {ruleId, summary: `${label}: ${sentences.join(" ")}`};
  });
}

/** Whether everyone here gave the same answer, or shares one. */
function alike(values: NormalizedFeatureValue[]): boolean {
  const numbers = values.flatMap((value) =>
    value.kind === "scalar" ? [value.value] : []);
  if (numbers.length > 0) {
    return Math.max(...numbers) - Math.min(...numbers) <= CLOSE;
  }
  const sets = values.flatMap((value): ReadonlySet<string>[] =>
    value.kind === "set" ? [value.values] :
      value.kind === "category" ? [new Set([value.value])] : []);
  return [...sets[0]].some((option) => sets.every((set) => set.has(option)));
}
