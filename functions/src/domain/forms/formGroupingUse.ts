import {HttpsError} from "firebase-functions/v2/https";
import type {
  OrganizerFormResponseDocument,
  OrganizerFormVersionDocument,
} from "../../platform/generated/firestoreAdminTypes";

// Whether a guest's form answer may shape who they are grouped with. The
// published question says it is used, the form tells the guest beside the
// question, and the guest's choice is kept on their response.

type Question = OrganizerFormVersionDocument["definition"]["sections"][
  number]["questions"][number];
type Definition = Pick<OrganizerFormVersionDocument["definition"], "sections">;
export type FormGroupingChoices =
  NonNullable<OrganizerFormResponseDocument["groupingChoices"]>;

/** Answers with values that can be compared between people. */
const GROUPING_KINDS: ReadonlySet<Question["kind"]> =
  new Set(["singleChoice", "multiChoice", "number"]);

/** Whether a question of this kind and class can ever shape groups. */
export function canUseForGrouping(
  question: Pick<Question, "kind" | "privacyClass">
): boolean {
  return GROUPING_KINDS.has(question.kind) &&
    question.privacyClass !== "contact";
}

/**
 * Whether the guest must say yes to this one answer. The line beside the
 * question is enough for a question the organizer made up. An answer about
 * the person, such as gender or age, needs its own yes however the organizer
 * has classed it.
 */
export function groupingNeedsOwnYes(
  question: Pick<Question, "canonicalFieldId" | "privacyClass">
): boolean {
  return question.canonicalFieldId !== null ||
    question.privacyClass !== "organizerCustom";
}

/** The guest's choices as saved, or a refusal when the form offers none. */
export function normalizeFormGroupingChoices(params: {
  choices: FormGroupingChoices | undefined;
  previous: FormGroupingChoices | undefined;
  definition: Definition;
}): FormGroupingChoices | undefined {
  const {choices, previous, definition} = params;
  if (!choices) return previous;
  const used = groupingQuestions(definition);
  const askable = new Set(used.filter(groupingNeedsOwnYes)
    .map((question) => question.questionId));
  if (used.length === 0 ||
      choices.allowedQuestionIds.some((id) => !askable.has(id))) {
    throw new HttpsError("invalid-argument",
      "These grouping choices are not offered by this form.");
  }
  return {
    optedOut: choices.optedOut,
    allowedQuestionIds: [...choices.allowedQuestionIds].sort(),
  };
}

/**
 * What this response says about using one answer to form groups. "untold"
 * means the guest answered before the form said so, which is never a yes.
 */
export function formGroupingUse(
  definition: Definition,
  response: Pick<OrganizerFormResponseDocument, "groupingChoices">,
  questionId: string
): "allowed" | "refused" | "untold" {
  const question = groupingQuestions(definition)
    .find((item) => item.questionId === questionId);
  const choices = response.groupingChoices;
  if (!question || !choices) return "untold";
  if (choices.optedOut || (groupingNeedsOwnYes(question) &&
      !choices.allowedQuestionIds.includes(questionId))) return "refused";
  return "allowed";
}

function groupingQuestions(definition: Definition): Question[] {
  return definition.sections.flatMap((section) => section.questions)
    .filter((question) => question.usedForGrouping === true &&
      canUseForGrouping(question));
}
