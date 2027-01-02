import {clock, dayKey, hourOfDay, shortWeekday, time} from "@catch/web-data/dates";
import {interpolateContent as fill} from "@content/interpolate";
import {eventReviewCopy as copy} from "../../../content/eventReview";
import type {EventPlanInput, EventRunPlan} from "../../../shared/firebase/firebase";
import {lengthText, type DetailRow, type ReviewedEvent} from "./eventReviewModel";

/** One saved change to the plan: the fields event.plan takes, but for the event they are about. */
export type PlanChange = Omit<EventPlanInput, "organizerId" | "eventId" | "startFrom">;
export type PlanPart = "event" | "groups" | "run" | "form" | "messages";
/** Only the fields that differ, so a change someone else just made to another one stays. */
export function changedFields(next: PlanChange, before: PlanChange): PlanChange {
  return Object.fromEntries(Object.entries(next).filter(([key, value]) => value !== before[key as keyof PlanChange]));
}

type Rule = EventRunPlan["rules"][number];
type Question = EventRunPlan["questions"][number];
export type ContestProgression = Exclude<EventRunPlan["progression"], {kind: "continuous" | "rounds"}>;
export type ContestKind = ContestProgression["kind"];
export type RuleMode = Rule["mode"];

const ownText = <T extends object>(words: T, key: string): string | null =>
  Object.hasOwn(words, key) ? String(words[key as keyof T]) : null;

/** Matches or stage turns; null when the event moves on by itself or in rounds. */
export function contestsOf({progression}: EventRunPlan): ContestProgression | null {
  return progression.kind === "continuous" || progression.kind === "rounds" ? null : progression;
}

export function factLabel(fact: Rule["fact"], questions: readonly Question[]): string {
  if (fact.source === "form") return questions.find(({key}) => key === fact.key)?.label ?? fact.key;
  return ownText(copy.groups.facts, fact.key) ?? fact.key;
}

export function groupRows(plan: EventRunPlan): DetailRow[] {
  const {groups} = copy;
  const {entry} = plan;
  const size = entry.minMembers === entry.maxMembers ? fill(groups.teamOf, {count: entry.maxMembers}) :
    fill(groups.team, {minimum: entry.minMembers, maximum: entry.maxMembers});
  const rows: DetailRow[] = [{title: groups.entry, value: entry.kind === "team" ? size : groups[entry.kind]}];
  if (entry.kind !== "person") {
    rows.push({title: groups.alone, value: !entry.placeSolo ? groups.aloneNo : entry.kind === "pair" ? groups.alonePair : groups.aloneTeam});
  }
  return [...rows, ...plan.rules.map((rule) => ({title: factLabel(rule.fact, plan.questions), value: groups.modes[rule.mode]}))];
}

const minutes = (count: number) => count === 1 ? copy.run.minute : lengthText(count);

export function runRows(plan: EventRunPlan, event: EventTimes): DetailRow[] {
  const {run} = copy;
  const contests = contestsOf(plan);
  const kind = run.kinds[plan.progression.kind];
  const rows: DetailRow[] = [{title: run.format, value: contests && "poolSize" in contests ? fill(kind, {size: contests.poolSize}) : kind}];
  if (contests) {
    const length = minutes(contests.kind === "turns" ? contests.turnMinutes : contests.matchMinutes);
    rows.push({title: contests.kind === "turns" ? run.turn : run.match, value: contests.changeoverMinutes === 0 ? length :
      fill(run.withBreak, {length, gap: minutes(contests.changeoverMinutes)})});
  }
  if (plan.courts !== null) rows.push({title: run.courts, value: String(plan.courts)});
  rows.push({title: run.result, value: plan.result.kind === "judged" ?
    fill(run.results.judged, {minimum: plan.result.minimumMark, maximum: plan.result.maximumMark}) : run.results[plan.result.kind]});
  return [...rows, ...scheduleRows(plan, event)];
}

/** Pools, knockout and stage, each as one run of matches or turns. */
function scheduleRows({schedule}: EventRunPlan, event: EventTimes): DetailRow[] {
  if (!schedule) return [];
  const {run} = copy;
  const rows = (["pool", "knockout", "turn"] as const).flatMap((stage): DetailRow[] => {
    const runs = schedule.stages.filter((item) => item.stage === stage);
    if (runs.length === 0) return [];
    const count = runs.reduce((total, item) => total + item.contestCount, 0);
    const words = stage === "turn" ? count === 1 ? run.contests.turn : run.contests.turns :
      count === 1 ? run.contests.match : run.contests.matches;
    const times = timeRange(Math.min(...runs.map((item) => item.startsAtMillis)), Math.max(...runs.map((item) => item.endsAtMillis)), event);
    return [{title: run.stages[stage], value: fill(words, {count, times})}];
  });
  // Stage turns end with the event, so what is left is the event itself.
  return schedule.stages.some(({stage}) => stage === "turn") ? rows : [...rows, {title: run.spare, value: minutes(schedule.spareMinutes)}];
}

type EventTimes = Pick<ReviewedEvent, "startTimeMillis" | "timezone">;

/** Both ends where the event is, with the day when it isn't the event's first. */
function timeRange(from: number, to: number, {startTimeMillis, timezone}: EventTimes): string {
  const sameHalf = hourOfDay(from, timezone) < 12 === hourOfDay(to, timezone) < 12;
  const sameDay = dayKey(from, timezone) === dayKey(to, timezone);
  const starts = sameHalf && sameDay ? clock(from, timezone) : time(from, timezone);
  const day = (at: number) => dayKey(at, timezone) === dayKey(startTimeMillis, timezone) ? "" : `${shortWeekday(at, timezone)} `;
  return `${day(from)}${starts} – ${sameDay ? "" : day(to)}${time(to, timezone)}`;
}

export function questionRow({label, options, allowsOther}: Question): DetailRow {
  const {form} = copy;
  return {title: label, value: options.length === 0 ? form.typed : [...options, ...(allowsOther ? [form.other] : [])].join(", ")};
}

export function messageRows(plan: EventRunPlan): DetailRow[] {
  const {messages} = copy;
  return [...(["start", "upNext", "results"] as const).map((kind) =>
    ({title: messages.kinds[kind], value: plan.messages.includes(kind) ? messages.on : messages.off})),
  {title: messages.photos, value: plan.guestPhotos ? messages.on : messages.off}];
}

export interface RuleChoice {
  fact: Rule["fact"];
  label: string;
  modes: readonly RuleMode[];
}

const listModes: readonly RuleMode[] = ["balance", "together", "oneOfEach"];
const activityFacts = ["skillBand", "paceBand", "roleBand"];
const sameFact = (left: Rule["fact"], right: Rule["fact"]) => left.source === right.source && left.key === right.key;
export const ruleFor = (rules: readonly Rule[], fact: Rule["fact"]) => rules.find((rule) => sameFact(rule.fact, fact));

/** What groups can go by: the form's own choices, skill, pace and role, and whatever a rule already names. */
export function ruleChoices(plan: EventRunPlan): RuleChoice[] {
  const facts: Rule["fact"][] = [
    ...plan.questions.filter(({kind}) => kind === "singleChoice" || kind === "multiChoice")
      .map(({key}) => ({source: "form" as const, key})),
    ...activityFacts.map((key) => ({source: "activity" as const, key})),
  ];
  for (const {fact} of plan.rules) if (!facts.some((item) => sameFact(item, fact))) facts.push(fact);
  return facts.map((fact) => ({fact, label: factLabel(fact, plan.questions),
    modes: fact.source === "form" ? ["split", "together", "balance", "oneOfEach"] : listModes}));
}

/** The rules with one fact used another way, or not at all. */
export function withRule(rules: readonly Rule[], fact: Rule["fact"], mode: RuleMode | null): Rule[] {
  if (mode === null) return rules.filter((rule) => !sameFact(rule.fact, fact));
  const before = ruleFor(rules, fact);
  if (before) return rules.map((rule) => rule === before ? {...rule, mode} : rule);
  return [...rules, {fact, mode, strength: fact.source === "form" ? "strong" : "medium"}];
}

/** Another format, keeping the numbers both use. */
export function progressionAs(kind: ContestKind, before: ContestProgression): ContestProgression {
  const matchMinutes = "matchMinutes" in before ? before.matchMinutes : 15;
  const changeoverMinutes = before.changeoverMinutes;
  const thirdPlace = "thirdPlace" in before ? before.thirdPlace : false;
  const poolSize = "poolSize" in before ? before.poolSize : 4;
  switch (kind) {
  case "pools": return {kind, poolSize, matchMinutes, changeoverMinutes};
  case "knockout": return {kind, thirdPlace, matchMinutes, changeoverMinutes};
  case "poolsThenKnockout": return {kind, poolSize, advancePerPool: Math.min("advancePerPool" in before ? before.advancePerPool : 2, poolSize - 1),
    thirdPlace, matchMinutes, changeoverMinutes};
  case "turns": return {kind, turnMinutes: "turnMinutes" in before ? before.turnMinutes : 5, changeoverMinutes};
  }
}

/** The result that goes with a format: matches have a winner, turns can be judged. */
export function resultFor(kind: ContestKind, before: EventRunPlan["result"]): EventRunPlan["result"] {
  if (kind === "turns") return before.kind === "judged" || before.kind === "none" ? before : {kind: "judged", minimumMark: 1, maximumMark: 10};
  // Someone has to go through from a knockout.
  return {kind: "match", allowDraw: kind === "pools" && before.kind === "match" && before.allowDraw};
}

/** A question as it is typed in the editor. */
export interface QuestionDraft {
  key: string;
  label: string;
  answers: string;
  several: boolean;
  allowsOther: boolean;
  required: boolean;
  sensitive: boolean;
}

const draftKinds: readonly string[] = ["singleChoice", "multiChoice", "shortText"];

/** Whether this page can write the plan's questions back: the app's form editor has kinds it doesn't. */
export const formEditable = ({questions}: EventRunPlan): boolean =>
  questions.every(({fromPlan, kind}) => !fromPlan || draftKinds.includes(kind));

export const questionDrafts = (questions: readonly Question[]): QuestionDraft[] => questions.filter(({fromPlan}) => fromPlan)
  .map(({key, label, kind, options, allowsOther, required, sensitive}) => ({key, label, answers: options.join("\n"),
    several: kind === "multiChoice", allowsOther, required, sensitive}));

/** An empty question with a key no other question has. */
export function newQuestion(taken: readonly string[]): QuestionDraft {
  let number = 1;
  while (taken.includes(`question${number}`)) number += 1;
  return {key: `question${number}`, label: "", answers: "", several: false, allowsOther: false, required: true, sensitive: false};
}

export const answersOf = (text: string): string[] => [...new Set(text.split("\n").map((line) => line.trim()).filter(Boolean))];

/** The form as edited. Groups stop going by a question that is no longer a list of answers. */
export function questionsChange(plan: EventRunPlan, drafts: readonly QuestionDraft[]): PlanChange {
  const questions = drafts.map(({key, label, answers, several, allowsOther, required, sensitive}) => {
    const options = answersOf(answers);
    return {key, label: label.trim(), required, ...(sensitive ? {sensitive} : {}), ...(options.length === 0 ? {kind: "shortText" as const} :
      {kind: several ? "multiChoice" as const : "singleChoice" as const, options, ...(allowsOther && !several ? {allowsOther} : {})})};
  });
  const lost = new Set(plan.questions.filter(({key, fromPlan}) => fromPlan &&
    !questions.some((question) => question.key === key && question.kind !== "shortText")).map(({key}) => key));
  const rules = plan.rules.filter(({fact}) => fact.source !== "form" || !lost.has(fact.key));
  return {questions, ...(rules.length < plan.rules.length ? {rules} : {})};
}
