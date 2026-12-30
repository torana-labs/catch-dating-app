import {HttpsError} from "firebase-functions/v2/https";
import {contestProgressionFor, eventRunSettingsFor, isActivityListRule, type EventGroupingRule, type EventRunSettings,
  type EventRunSettingsPlan} from "../../../domain/formats/eventRunSettings";
import {canonicalJson} from "../../../domain/formats/eventSetupPreferences/resolve";
import {resolveEventSuccessResourceCapacity} from "../../../domain/formats/assignmentTopology";
import {engineInputsForPlan} from "../../../domain/live/eventSuccess/assignmentPrimitiveControls";
import type {AssignmentFeatureRule} from "../../../domain/live/eventSuccess/assignmentFeatureScoring";
import {contestFitFixes, type ContestFitFix, type ContestFitInput, MAX_CONTEST_ENTRIES, planFullEvent} from
  "../../../domain/live/eventSuccess/contestFit";
import {requireOneOnOneModes} from "../../../domain/live/eventSuccess/groupingPlan";
import type {PlanSetupFields} from "../../../domain/live/eventSuccess/planSetup";
import {newEventSuccessPlanDoc} from "../../../domain/live/eventSuccessPlan";
import {eventPlanPresets} from "../../../platform/generated/eventPlanPresets";
import type {EventDocument, EventFormatSnapshot, EventSuccessPlanDocument, OrganizerDocument,
  OrganizerFormDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {PlanEventCallablePayload} from "../../../platform/generated/planEventCallablePayload";
import type {PlanEventCallableResponse} from "../../../platform/generated/planEventCallableResponse";
import {formDefinitionProblems, planFeatureRule, planForm, questionProblems, shownQuestions,
  type FormDefinition, type PlannedForm, type PlanQuestion} from "./eventPlanForm";

// How a planned event runs: the settings the live engine already has, merged
// from what was asked for and what is saved, checked with the engine's own
// checks and the schedule the live event uses. It reads and writes nothing,
// and nothing here asks what kind of event it is.

type Input = PlanEventCallablePayload["input"];
type Result = PlanEventCallableResponse["result"];
type Draft = NonNullable<Result["draft"]>;
export type RunPlan = NonNullable<Result["plan"]>;
export type PlanProblem = Result["problems"][number];
type Structure = NonNullable<PlanSetupFields["structureConfig"]>;

const MINUTE_MS = 60_000;
const RUN_FIELDS = ["entry", "rules", "progression", "result", "messages", "guestPhotos", "courts",
  "questions"] as const;

/** Reasons that only need an answer; every other one is a refusal. */
export const RUN_ASKS: ReadonlySet<string> = new Set(["activity_needed", "duration_needed", "capacity_needed",
  "courts_needed", "question_options_needed"]);

/** Fills the settings a caller left out from the saved set they start from. */
export function withStartingValues({startFrom, ...input}: Input): Input {
  if (!startFrom) return input;
  const {questions: starting = [], ...values} = eventPlanPresets[startFrom];
  const asked = new Map((input.questions ?? []).map((question) => [question.key, question]));
  const questions: PlanQuestion[] = [
    ...starting.map((question) => ({...question, ...asked.get(question.key)})),
    ...(input.questions ?? []).filter(({key}) => !starting.some((question) => question.key === key)),
  ];
  return structuredClone({...values, ...input, ...(questions.length > 0 ? {questions} : {})});
}

export interface SavedRun {
  plan: EventSuccessPlanDocument | null;
  form: OrganizerFormDocument | null;
  definition: FormDefinition | null;
}

export interface PlannedRun {
  /** Null while the event only has its basics. */
  view: RunPlan | null;
  problems: PlanProblem[];
  /** What saving would write; null when it would change nothing. */
  save: {
    /** The whole plan for an event with none, else null. */
    newPlan: Record<string, unknown> | null;
    fields: Partial<PlanSetupFields>;
    /** Null when the form rules stay as they are. */
    featureRules: AssignmentFeatureRule[] | null;
    /** Null when the form stays as it is. */
    form: PlannedForm | null;
  } | null;
}

export interface PlanRunParams {
  input: Input;
  draft: Draft;
  /** The event's format: the saved one, or a new activity's. */
  format: EventFormatSnapshot | undefined;
  /** The activity, length or guest count is changing. */
  shapeChanged: boolean;
  activityChanged: boolean;
  /** Checks a saved plan in full, as approving it does. */
  recheck?: boolean;
  startMillis: number;
  saved: SavedRun;
  organizer: OrganizerDocument;
  organizerId: string;
  eventId: string;
  formId: string;
  messagesOn: boolean;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  timestampFromMillis: (millis: number) => FirebaseFirestore.Timestamp;
}

export function planRun(params: PlanRunParams): PlannedRun {
  const {input, draft, format, saved} = params;
  const asked = RUN_FIELDS.some((field) => input[field] !== undefined);
  if (!asked && !saved.plan) return {view: null, problems: [], save: null};
  const problems: PlanProblem[] = [];
  const problem = (reason: string, message: string, fixes: PlanProblem["fixes"] = []) => {
    problems.push({reason, message: message.slice(0, 600), fixes});
  };
  // Another door wrote settings these fields can't override.
  if (saved.plan?.runSettings) {
    if (asked) problem("plan_not_editable", "This event's plan can't be changed here. Open it in the Host app.");
    return {view: viewOf(params, eventRunSettingsFor(saved.plan as EventRunSettingsPlan, format), null,
      saved.definition),
    problems, save: null};
  }

  const settings = mergedSettings(params);
  const contests = contestProgressionFor(settings);
  const matches = contests !== null && contests.kind !== "turns";
  const courts = contests?.kind === "turns" ? null : courtsFor(params, matches);
  if (!asked && !params.shapeChanged && !params.recheck) {
    const view = viewOf(params, settings, courts, saved.definition);
    const fit = fitOf(params, settings, courts);
    if (fit) view.schedule = scheduleOf(planFullEvent(fit), fit);
    return {view, problems, save: null};
  }

  if (!draft.activity) problem("activity_needed", "Say what the activity is.");
  if (!draft.durationMinutes) problem("duration_needed", "Say how long the event lasts.");
  if (!draft.capacity) problem("capacity_needed", "Say how many people can come.");
  if (matches && courts === null) {
    problem("courts_needed", "Say how many matches can be played at once, " +
    "such as the number of courts.");
  }
  for (const {reason, message} of questionProblems(input.questions ?? [])) problem(reason, message);

  const formRules = settings.rules.filter(({fact}) => fact.source === "form");
  const form = planForm({before: saved.definition, questions: input.questions, formId: params.formId,
    groupingKeys: new Set(formRules.map(({fact}) => fact.key)), eventName: draft.name, eventId: params.eventId});
  const definition = form?.definition ?? null;
  const featureRules = formRules.flatMap((rule): AssignmentFeatureRule[] => {
    const mapped = planFeatureRule({rule, definition, formId: params.formId, form: saved.form});
    if (mapped) return [mapped];
    // A rule the host made from another form keeps the question it names.
    const kept = saved.plan?.assignmentFeatureRules?.find(({featureId}) => featureId === rule.fact.key);
    if (kept && input.rules === undefined) return [kept as AssignmentFeatureRule];
    if (!problems.some(({reason}) => reason === "question_options_needed")) {
      problem("rule_question_needed", `Groups can use ${rule.fact.key} once the form asks it as a list of answers.`);
    }
    return [];
  });
  if (featureRules.length > 8) problem("too_many_rules", "At most 8 rules can use form answers.");
  for (const rule of settings.rules) {
    if (rule.fact.source === "form" || isActivityListRule(rule)) continue;
    problem("rule_not_supported", rule.fact.source === "activity" || rule.fact.source === "profile" ?
      `A rule about ${rule.fact.key} can balance it, keep people alike together or put one of each ` +
        "in a group, at medium strength." :
      "Rules here can use pace, skill, role, gender, age and form answers. A guest's tags and past events " +
        "can't be used yet.");
  }

  const formChanged = !same(saved.definition, definition);
  if (formChanged && saved.form?.status === "archived") {
    problem("form_archived", "This event's sign-up form is archived. Restore it in the Host app first.");
  }

  const view = viewOf(params, settings, courts, definition);
  if (!format || !draft.durationMinutes || !draft.capacity || problems.length > 0) return {view, problems, save: null};

  const defaults = newEventSuccessPlanDoc({eventId: params.eventId, organizerId: params.organizerId,
    savedGuide: {hostDefaults: params.organizer.hostDefaults}, serverTimestamp: params.serverTimestamp,
    event: {organizerId: params.organizerId, eventFormat: format, capacityLimit: draft.capacity,
      startTime: params.timestampFromMillis(params.startMillis),
      endTime: params.timestampFromMillis(params.startMillis + draft.durationMinutes * MINUTE_MS)} as EventDocument})!;
  // A recheck judges what is saved, not what this command would have saved.
  const fields = params.recheck && saved.plan ? saved.plan as unknown as Partial<PlanSetupFields> :
    setupFields(params, settings, courts, defaults);
  const structure = fields.structureConfig;
  const places = resolveEventSuccessResourceCapacity({structureConfig: structure} as never);
  if (input.courts !== undefined && places?.resourceLabelId !== "court") {
    problem("courts_not_used", contests ? "Stage turns happen one at a time, so leave out the courts." :
      "This event doesn't use courts. Leave them out, or choose matches.");
  }
  if (settings.rules.length > 0 && structure?.unitKind === "wholeGroup") {
    problem("rules_need_groups", "Rules put people into pairs, teams or tables, and this event has none. " +
      "Say that pairs or teams enter, or leave out the rules.");
  }
  try {
    engineInputsForPlan({...fields, assignmentFeatureRules: featureRules} as never, format);
    requireOneOnOneModes(structure?.topology, places?.seatsPerUnit,
      featureRules.map(({mode}) => mode));
  } catch (error) {
    if (!(error instanceof HttpsError)) throw error;
    problem("settings_dont_fit", error.message);
  }
  if (definition) {
    for (const message of new Set(formDefinitionProblems(definition))) problem("form_not_valid", message);
  }
  const fit = fitOf(params, settings, courts);
  if (fit && problems.length === 0) {
    if (fit.entryCount > MAX_CONTEST_ENTRIES) {
      problem("too_many_entries", `This makes ${fit.entryCount} entries. A draw can have at most ${MAX_CONTEST_ENTRIES}.`);
    } else {
      const planned = planFullEvent(fit);
      view.schedule = scheduleOf(planned, fit);
      const fixes = contestFitFixes(fit, planned.problems).map(fixFor);
      planned.problems.forEach(({code, message}, index) =>
        problem(FIT_REASONS[code] ?? "schedule_not_possible", message, index === 0 ? fixes : []));
    }
  }
  if (problems.length > 0) return {view, problems, save: null};
  const before = saved.plan as unknown as Record<string, unknown> | null;
  const changedFields = before ? Object.fromEntries(Object.entries(fields).filter(([key, value]) =>
    !same(before[key], value))) as Partial<PlanSetupFields> : fields;
  const rulesChanged = !same(saved.plan?.assignmentFeatureRules ?? [], featureRules);
  if (before && Object.keys(changedFields).length === 0 && !rulesChanged && !formChanged) {
    return {view, problems,
      save: null};
  }
  return {view, problems, save: {newPlan: before ? null : {...defaults, ...fields}, fields: changedFields,
    featureRules: rulesChanged ? featureRules : null, form: formChanged ? form : null}};
}

/** The schedule question: everyone who could come, on the courts there are. */
function fitOf({draft, startMillis}: PlanRunParams, settings: EventRunSettings, courts: number | null):
  ContestFitInput | null {
  const progression = contestProgressionFor(settings);
  if (!progression || !draft.capacity || !draft.durationMinutes) return null;
  const places = progression.kind === "turns" ? 1 : courts;
  return places === null ? null : {progression, places,
    entryCount: Math.ceil(draft.capacity / settings.entry.maxMembers),
    startsAt: startMillis, endsAt: startMillis + draft.durationMinutes * MINUTE_MS};
}

/** What was asked for over what is saved, over what the format does. */
function mergedSettings({input, format, saved}: PlanRunParams): EventRunSettings {
  const usual = eventRunSettingsFor({}, format);
  const before = saved.plan ? eventRunSettingsFor(saved.plan as EventRunSettingsPlan, format) : usual;
  // Without matches or turns, the format decides how the event moves on.
  const progression = input.progression ?? (contestProgressionFor(before) ? before.progression : usual.progression);
  const contests = contestProgressionFor({progression});
  const usualResult: EventRunSettings["result"] = contests === null ? usual.result :
    contests.kind === "turns" ? before.result.kind === "judged" ? before.result : {kind: "none"} :
      before.result.kind === "match" ? before.result : {kind: "match", allowDraw: false};
  return {version: 1, entry: input.entry ?? before.entry, rules: input.rules ?? before.rules, progression,
    result: input.result ?? usualResult, messages: input.messages ?? before.messages,
    guestPhotos: input.guestPhotos ?? before.guestPhotos};
}

/** Courts the organizer named. A format's own guess isn't one. */
function courtsFor({input, format, saved}: PlanRunParams, matches: boolean): number | null {
  if (input.courts !== undefined) return input.courts;
  if (!saved.plan) return null;
  const before = contestProgressionFor(eventRunSettingsFor(saved.plan as EventRunSettingsPlan, format));
  if (matches && (before === null || before.kind === "turns")) return null;
  const capacity = resolveEventSuccessResourceCapacity(saved.plan as never);
  return capacity?.resourceLabelId === "court" ? capacity.concurrentUnits : null;
}

/** The plan's setup fields, in the shape the live engine reads. */
function setupFields(params: PlanRunParams, settings: EventRunSettings, courts: number | null,
  defaults: Record<string, unknown>): Partial<PlanSetupFields> {
  const {input, format, draft, activityChanged} = params;
  const plan = params.saved.plan as unknown as (EventRunSettingsPlan & Record<string, unknown>) | null;
  const contests = contestProgressionFor(settings);
  // Fixed groups replace the format's rounds.
  const fixed = settings.entry.kind !== "person" || contests !== null;
  const before = plan && eventRunSettingsFor(plan, format);
  const wasFixed = before !== null && (before.entry.kind !== "person" || contestProgressionFor(before) !== null);
  const keep = plan !== null && !activityChanged && fixed === wasFixed;
  const base = (keep ? plan : defaults) as {structureConfig: Structure;
    selectedModuleIds: string[]; playbookId: string};
  const modules = new Set(base.selectedModuleIds);
  if (fixed && !keep) {
    modules.delete("guided_rotations");
    modules.delete("live_reveal");
  }
  if (settings.entry.kind !== "person") modules.add("micro_pods");
  const {unitKind, unitSize} = settings.entry.kind === "person" ?
    {unitKind: "wholeGroup" as const, unitSize: draft.capacity!} :
    {unitKind: settings.entry.kind === "pair" ? "pairs" as const : "teams" as const,
      unitSize: settings.entry.maxMembers};
  const structure: Structure = fixed ? {...base.structureConfig, unitKind, unitSize, unitCount: null,
    rotationIntervalMinutes: null, topology: "set",
    resourceCapacity: courts === null ? null : {concurrentUnits: courts, resourceLabelId: "court",
      seatsPerUnit: null}} :
    {...base.structureConfig, ...(base.structureConfig.unitKind === "wholeGroup" ? {unitSize: draft.capacity!} : {}),
      ...(input.courts !== undefined && base.structureConfig.resourceCapacity ? {resourceCapacity:
        {...base.structureConfig.resourceCapacity, concurrentUnits: input.courts}} : {})};
  if (input.rules) Object.assign(structure, attributeLists(input.rules));
  return {
    playbookId: base.playbookId, selectedModuleIds: [...modules].sort() as PlanSetupFields["selectedModuleIds"],
    targetAttendeeCount: draft.capacity!, structureConfig: structure, entry: settings.entry,
    progression: settings.progression, result: settings.result, messages: settings.messages,
    guestPhotos: settings.guestPhotos,
  };
}

function attributeLists(rules: readonly EventGroupingRule[]): Partial<Structure> {
  const named = (mode: EventGroupingRule["mode"]) => rules.filter((rule) => rule.mode === mode &&
    isActivityListRule(rule))
    .map(({fact}) => fact.key) as Structure["balanceActivityAttributes"];
  return {balanceActivityAttributes: named("balance"), clusterActivityAttributes: named("together"),
    coverActivityAttributes: named("oneOfEach")};
}

function viewOf({messagesOn, formId, eventId}: PlanRunParams, settings: EventRunSettings, courts: number | null,
  definition: FormDefinition | null): RunPlan {
  const {entry, rules, progression, result, messages, guestPhotos} = settings;
  return {entry, rules, progression, result, messages, messagesOn, guestPhotos, courts,
    questions: shownQuestions(definition, formId, eventId), schedule: null};
}

const FIT_REASONS: Readonly<Record<string, string>> = {runsOver: "schedule_runs_over", poolTooSmall: "pools_too_small",
  tooFewEntries: "too_few_entries", nowhereToPlay: "courts_needed"};

function scheduleOf(planned: ReturnType<typeof planFullEvent>, {entryCount, startsAt, endsAt}: ContestFitInput):
  RunPlan["schedule"] {
  const timed = planned.contests.flatMap((contest) => contest.startsAt === null || contest.endsAt === null ? [] :
    [{stage: contest.stage, roundIndex: contest.roundIndex, startsAt: contest.startsAt, endsAt: contest.endsAt}]);
  if (timed.length === 0) return null;
  const stages = new Map<string, NonNullable<RunPlan["schedule"]>["stages"][number]>();
  for (const {stage, roundIndex: round, startsAt: from, endsAt: to} of timed) {
    // Stage turns are one run, not a round each.
    const roundIndex = stage === "turn" ? 0 : round;
    const key = `${stage}:${roundIndex}`;
    const seen = stages.get(key);
    stages.set(key, {stage, roundIndex, contestCount: (seen?.contestCount ?? 0) + 1,
      startsAtMillis: Math.min(seen?.startsAtMillis ?? from, from), endsAtMillis: Math.max(seen?.endsAtMillis ?? to,
        to)});
  }
  const from = Math.min(...timed.map((contest) => contest.startsAt));
  const to = Math.max(...timed.map((contest) => contest.endsAt));
  return {entryCount, contestCount: timed.length, startsAtMillis: from, endsAtMillis: to,
    spareMinutes: Math.max(0, Math.floor((endsAt - startsAt - (to - from)) / MINUTE_MS)), stages: [...stages.values()]};
}

function fixFor(fix: ContestFitFix): PlanProblem["fixes"][number] {
  switch (fix.kind) {
  case "duration":
    return {label: `Make the event ${lasting(fix.minutes)} long.`, input: {durationMinutes: fix.minutes}};
  case "places":
    return {label: `Play on ${fix.places} courts.`, input: {courts: fix.places}};
  case "poolSize":
    return {label: `Make pools of ${"poolSize" in fix.progression ? fix.progression.poolSize : ""}.`,
      input: {progression: fix.progression}};
  case "minutes":
    return {label: fix.progression.kind === "turns" ? `Give each turn ${counted(fix.progression.turnMinutes,
      "minute")}.` :
      `Make each match ${counted(fix.progression.matchMinutes, "minute")}.`, input: {progression: fix.progression}};
  }
}

export function counted(count: number, noun: string): string {
  return `${count} ${noun}${count === 1 ? "" : "s"}`;
}

export function lasting(minutes: number): string {
  const hours = Math.floor(minutes / 60);
  const rest = minutes % 60;
  return [hours ? counted(hours, "hour") : "", rest ? counted(rest, "minute") : ""].filter(Boolean).join(" ");
}

/** Equal as saved: key order and missing values don't count. */
export function same(left: unknown, right: unknown): boolean {
  return canonicalJson(left ?? null) === canonicalJson(right ?? null);
}
