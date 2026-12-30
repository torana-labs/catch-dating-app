import {canUseForGrouping, groupingNeedsOwnYes} from "../../../domain/forms/formGroupingUse";
import {nextFormVersionId} from "../../../domain/forms/formNextVersion";
import {deterministicFormId, materializeImportedForm, validateOrganizerFormDefinition,
  type FormTemplateQuestion, type ImportedFormContent} from "../../../domain/forms/organizerForms";
import {formRuleChoice, type EventGroupingRule} from "../../../domain/formats/eventRunSettings";
import type {AssignmentFeatureRule} from "../../../domain/live/eventSuccess/assignmentFeatureScoring";
import type {OrganizerFormDocument, OrganizerFormDraftDocument} from "../../../platform/generated/firestoreAdminTypes";
import type {PlanEventCallablePayload} from "../../../platform/generated/planEventCallablePayload";
import type {PlanEventCallableResponse} from "../../../platform/generated/planEventCallableResponse";

// The sign-up form an event plan makes: the guest's name, then what the
// organizer asks. It is an ordinary form of the organizer's, built by the
// forms service, so the Host form editor opens it. event.plan only ever
// replaces its own section, and whatever the host changed elsewhere stays.

export type FormDefinition = OrganizerFormDraftDocument["definition"];
export type PlanQuestion = NonNullable<PlanEventCallablePayload["input"]["questions"]>[number];
type ShownQuestion = NonNullable<PlanEventCallableResponse["result"]["plan"]>["questions"][number];

/** Asks who the guest is by phone, and lets the organizer confirm them. */
const TEMPLATE_ID = "event-application";
const NAME_KEY = "displayName";
/** Answers about the guest themself, whatever the caller said of them. */
const SENSITIVE_KEYS = /^(?:gender|age|ageBand|dateOfBirth|religion|disability|health)$/u;

/** One form for each planned event, however often it is planned. */
export function planFormId(organizerId: string, eventId: string): string {
  return deterministicFormId("eventPlan", organizerId, eventId, "signUp");
}

function planFormContent(eventName: string, questions: readonly PlanQuestion[],
  groupingKeys: ReadonlySet<string>): ImportedFormContent {
  return {
    templateId: TEMPLATE_ID, title: `Sign up for ${eventName}`.slice(0, 160),
    description: "Answer these to ask for a place. The organizer confirms who has one.",
    sections: [{id: "about-you", title: "About you", description: null, questions: [
      {key: NAME_KEY, label: "Full name", helpText: null, kind: "shortText", required: true, canonicalFieldId: NAME_KEY, privacyClass: "contact"},
    ]}, ...(questions.length > 0 ? [{id: "event-plan", title: "For this event", description: null,
      questions: questions.map((question) => templateQuestion(question, groupingKeys))}] : [])],
    logic: [],
  };
}

function templateQuestion(question: PlanQuestion, groupingKeys: ReadonlySet<string>): FormTemplateQuestion {
  const options = question.options ?? [];
  const kind = question.kind ?? (options.length > 0 || question.allowsOther ? "singleChoice" : "shortText");
  return {
    key: question.key, label: question.label ?? readable(question.key), helpText: null, kind,
    required: question.required ?? true, canonicalFieldId: null,
    privacyClass: question.sensitive === true || SENSITIVE_KEYS.test(question.key) ? "sensitive" : "organizerCustom",
    options: options.map((label) => ({label, value: label})),
    ...(question.allowsOther ? {allowsOther: true as const} : {}),
    ...(groupingKeys.has(question.key) && kind !== "shortText" ? {usedForGrouping: true as const} : {}),
  };
}

/** "tShirtSize" as "T shirt size". */
function readable(key: string): string {
  const words = key.replace(/([A-Z])/gu, " $1").toLowerCase().trim();
  return words.charAt(0).toUpperCase() + words.slice(1);
}

/** Why these questions can't go on a form, or can't until more is known. */
export function questionProblems(questions: readonly PlanQuestion[]): Array<{reason: string; message: string}> {
  const problems: Array<{reason: string; message: string}> = [];
  const seen = new Set<string>([NAME_KEY]);
  for (const question of questions) {
    const label = question.label ?? readable(question.key);
    if (seen.has(question.key)) {
      problems.push({reason: "question_repeated", message: question.key === NAME_KEY ?
        "The form already asks for the guest's name." : `Two questions are called ${question.key}.`});
    }
    seen.add(question.key);
    if (question.kind !== undefined && question.kind !== "shortText" || question.allowsOther) {
      if ((question.options ?? []).length < 2) {
        problems.push({reason: "question_options_needed", message: `Say which answers guests can pick for "${label}", at least two.`});
      }
    }
  }
  return problems;
}

const formTarget = (formId: string, eventId: string) =>
  ({formId, defaultTargetKind: "event" as const, defaultTargetId: eventId});

/** The section event.plan writes. Its id doesn't depend on the questions, so any one names it. */
const planSectionId = (target: ReturnType<typeof formTarget>): string => materializeImportedForm({
  content: planFormContent("Event", [{key: "any"}], new Set()), ...target}).sections[1].sectionId;

/** What saving the form would write: a new form's content, or the draft that replaces today's. */
export type PlannedForm = {definition: FormDefinition; content: ImportedFormContent | null};

/** The form as it would be saved, or null when the event asks nothing. */
export function planForm(params: {
  before: FormDefinition | null; questions: readonly PlanQuestion[] | undefined;
  groupingKeys: ReadonlySet<string>; eventName: string; eventId: string; formId: string;
}): PlannedForm | null {
  const {before, groupingKeys, eventName, formId} = params;
  if (!before && !params.questions?.length) return null;
  const target = formTarget(formId, params.eventId);
  const build = (questions: readonly PlanQuestion[]) => {
    const content = planFormContent(eventName, questions, groupingKeys);
    return {content, definition: materializeImportedForm({content, ...target})};
  };
  if (!before) return build(params.questions!);
  const ours = planSectionId(target);
  let sections = before.sections;
  if (params.questions) {
    const next = build(params.questions).definition.sections.filter(({sectionId}) => sectionId === ours);
    sections = sections.some(({sectionId}) => sectionId === ours) ?
      sections.flatMap((section) => section.sectionId === ours ? next : [section]) : [...sections, ...next];
  }
  return {content: null, definition: {...before, sections: sections.map((section) => ({...section,
    questions: section.questions.map((question) => {
      const {usedForGrouping, ...rest} = question;
      const used = groupingKeys.has(question.key) && canUseForGrouping(question) ||
        // The rules decide this in our section; elsewhere the host may have.
        section.sectionId !== ours && usedForGrouping === true;
      return used ? {...rest, usedForGrouping: true} : rest;
    })}))}};
}

/** What the form's own checks say is wrong with it. */
export function formDefinitionProblems(definition: FormDefinition): string[] {
  return validateOrganizerFormDefinition(definition).filter((issue) => issue.severity === "error")
    .map((issue) => issue.message);
}

export function shownQuestions(definition: FormDefinition | null, formId: string, eventId: string): ShownQuestion[] {
  if (!definition) return [];
  const ours = planSectionId(formTarget(formId, eventId));
  return definition.sections.flatMap((section) => section.questions.map((question) => ({
    key: question.key, label: question.label, kind: question.kind, required: question.required,
    options: question.options.map((option) => option.label), allowsOther: question.allowsOther === true,
    usedForGrouping: question.usedForGrouping === true,
    sensitive: groupingNeedsOwnYes(question) && question.privacyClass !== "contact",
    fromPlan: section.sectionId === ours,
  })));
}

/** A rule about a form answer, as the matching engine reads it. */
export function planFeatureRule(params: {
  rule: EventGroupingRule; definition: FormDefinition | null; formId: string; form: OrganizerFormDocument | null;
}): AssignmentFeatureRule | null {
  const {rule, definition, formId, form} = params;
  const question = definition?.sections.flatMap((section) => section.questions)
    .find((item) => item.key === rule.fact.key);
  if (!question || question.kind !== "singleChoice" && question.kind !== "multiChoice") return null;
  return {featureId: question.key, formId, versionId: nextFormVersionId(formId, form ?? undefined),
    questionId: question.questionId, transformVersion: 1,
    kind: question.kind === "singleChoice" ? "category" : "set", ...formRuleChoice(rule),
    optionIds: question.options.map((option) => option.optionId)};
}
