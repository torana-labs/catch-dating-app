import type {OrganizerFormVersionDocument} from
  "../../platform/generated/firestoreAdminTypes";

// A single-choice question can offer "Other", where the guest types an
// answer. The typed text is saved as the answer itself, so every reader that
// checks an answer against the options asks here instead.

type Question = OrganizerFormVersionDocument["definition"]["sections"][
  number]["questions"][number];

/** As long as an option can be. */
export const TYPED_ANSWER_MAX_LENGTH = 160;

/**
 * Whether a question may offer "Other". A question that fills a field about
 * the person keeps to its options, because that field has fixed values.
 */
export function canOfferOther(
  question: Pick<Question, "kind" | "canonicalFieldId">
): boolean {
  return question.kind === "singleChoice" &&
    question.canonicalFieldId === null;
}

/** Whether this answer was typed under "Other" rather than picked. */
export function isTypedAnswer(
  question: Pick<Question, "kind" | "options" | "allowsOther">,
  answer: unknown
): answer is string {
  return question.allowsOther === true && question.kind === "singleChoice" &&
    typeof answer === "string" && answer.trim().length > 0 &&
    answer.length <= TYPED_ANSWER_MAX_LENGTH &&
    !question.options.some((option) => option.value === answer);
}

/** Whether a single-choice question takes this answer, picked or typed. */
export function acceptsSingleChoice(
  question: Pick<Question, "kind" | "options" | "allowsOther">,
  answer: string
): boolean {
  return question.options.some((option) => option.value === answer) ||
    isTypedAnswer(question, answer);
}
