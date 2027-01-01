import type {Session} from "./model";
import type {SetupPlan} from "./setupPlan";

/** One question the made-up applicant answered. */
export interface SampleAnswer {question: string; answer: string}

export const SAMPLE_APPLICANT_NAME = "Aarav";
const SAMPLE_REQUEST = "Sample event application";
const MAX_ANSWERS = 3;

const standardAnswers: SampleAnswer[] = [
  {question: "What brings you to this event?",
    answer: "I’m new in the city and want to meet people who show up " +
      "every week."},
  {question: "Have you been to one of our events before?",
    answer: "No, this would be my first."},
  {question: "Is anyone coming with you?", answer: "Just me."},
];

/** Nothing made up about a person's body, beliefs, money or love life. */
const PERSONAL = new RegExp("gender|sex|pronoun|relig|caste|communit|faith|" +
  "politic|income|salary|earn|\\bage\\b|birth|relationship|single|married|" +
  "dating|orientation|medical|health|disab|pregnan|allerg|alcohol|drink", "iu");
const REASON = /^(why|what brings|what made you)\b|reason for/iu;

/**
 * An answer a made-up applicant could give, or null for a question a
 * stand-in answer would make nonsense of, such as a name or a phone number.
 */
function answerFor(question: {label: string; kind: string;
  options: string[]}): SampleAnswer | null {
  const label = question.label.trim();
  if (!label || PERSONAL.test(label)) return null;
  const option = question.options.map((item) => item.trim()).find(Boolean);
  if (option && question.kind !== "acknowledgement") {
    return {question: label, answer: option};
  }
  if (REASON.test(label) &&
      (question.kind === "shortText" || question.kind === "longText")) {
    return {question: label, answer: standardAnswers[0].answer};
  }
  return null;
}

/**
 * The application the host practices on. It uses the host's own questions
 * when their form was read and holds at least two a made-up person can
 * answer, and three plain ones otherwise. The person is invented.
 */
export function sampleApplication(
  plan: SetupPlan | undefined
): Session["application"] {
  const own = plan?.mode === "imported" ? plan.form.sections
    .flatMap((section) => section.questions)
    .flatMap((question) => answerFor(question) ?? [])
    .slice(0, MAX_ANSWERS) : [];
  return {
    applicantName: SAMPLE_APPLICANT_NAME,
    request: own.length >= 2 && plan?.mode === "imported" &&
      plan.form.title.trim() ? plan.form.title.trim() : SAMPLE_REQUEST,
    review: "pending",
    answers: own.length >= 2 ? own : standardAnswers,
  };
}
