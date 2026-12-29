import type {
  PreviewEventAssignmentFeaturesCallablePayload as PreviewInput} from
  "../../../platform/generated/previewEventAssignmentFeaturesCallablePayload";
import type {
  PreviewEventAssignmentFeaturesCallableResponse as PreviewResult} from
  "../../../platform/generated/previewEventAssignmentFeaturesCallableResponse";
import type {TypedAnswerGroup, TypedAnswerOption, UnsortedTypedAnswer} from
  "./typedAnswerGroups";

// The questions an event groups by where guests can type their own answer,
// read through previewEventAssignmentFeatures, which checks who may read
// them. An assistant's lookup and its sorting command share this.

export interface TypedAnswerQuestion {
  featureId: string;
  question: string;
  options: TypedAnswerOption[];
  /** What the organizer has confirmed so far. */
  groups: TypedAnswerGroup[];
  unsortedGuestCount: number;
  /** The most common first, at most 100. */
  unsorted: UnsortedTypedAnswer[];
}

export interface TypedAnswerQuestions {
  /** The saved rules, to preview or save a sorting with. */
  rules: PreviewInput["rules"];
  revision: number;
  /** Null when the caller may not read guests' answers. */
  questions: TypedAnswerQuestion[] | null;
}

/** Runs the preview as the caller. */
export type PreviewCall = (data: PreviewInput) => Promise<PreviewResult>;

export async function loadTypedAnswerQuestions(
  preview: PreviewCall, eventId: string
): Promise<TypedAnswerQuestions> {
  const {savedRules: rules} = await preview({eventId, rules: []});
  // Asked again with the saved rules, their forms and answers come back.
  const {savedTypedAnswers, sources, rows, revision} =
    await preview({eventId, rules});
  if (savedTypedAnswers === null) return {rules, revision, questions: null};
  return {rules, revision, questions: rules.flatMap((rule) => {
    const question = sources.find((source) =>
      source.versionId === rule.versionId)?.questions.find((item) =>
      item.questionId === rule.questionId);
    if (!question?.allowsOther || rule.kind !== "category") return [];
    const row = rows.find((item) => item.featureId === rule.featureId);
    return [{featureId: rule.featureId, question: question.label,
      options: question.options,
      groups: savedTypedAnswers.find((item) =>
        item.featureId === rule.featureId)?.groups ?? [],
      unsortedGuestCount: row?.unsortedGuestCount ?? 0,
      unsorted: row?.unsortedAnswers ?? []}];
  })};
}
