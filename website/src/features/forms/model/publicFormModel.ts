import type {PublicOrganizerForm} from "../../../shared/firebase/firebase";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {activePhoneCountry} from "@content/markets";
import {publicFormsCopy} from "@content/forms";
import {interpolateContent as fill} from "@content/interpolate";

export type PublicFormDefinition = PublicOrganizerForm["definition"];
export type PublicFormQuestion =
  PublicFormDefinition["sections"][number]["questions"][number];
export type PublicFormAnswer = string | number | boolean | null | string[];
export type PublicFormAnswers = Record<string, PublicFormAnswer>;

export function visiblePublicFormSections(
  definition: PublicFormDefinition,
  answers: PublicFormAnswers
) {
  const matchingRules = definition.logicRules.filter((rule) =>
    ruleMatches(rule, answers));
  const allShowSections = ruleTargets(
    definition.logicRules, "showSection", "section"
  );
  const shownSections = ruleTargets(
    matchingRules, "showSection", "section"
  );
  const hiddenSections = ruleTargets(
    matchingRules, "hideSection", "section"
  );
  const allShowQuestions = ruleTargets(
    definition.logicRules, "showQuestion", "question"
  );
  const shownQuestions = ruleTargets(
    matchingRules, "showQuestion", "question"
  );
  const hiddenQuestions = ruleTargets(
    matchingRules, "hideQuestion", "question"
  );
  const visible = definition.sections.flatMap((section, originalIndex) => {
    const gated = allShowSections.has(section.sectionId) &&
      !shownSections.has(section.sectionId);
    if (gated || hiddenSections.has(section.sectionId)) return [];
    return [{
      originalIndex,
      section: {
        ...section,
        questions: section.questions.filter((question) => {
          const questionGated = allShowQuestions.has(question.questionId) &&
            !shownQuestions.has(question.questionId);
          return !questionGated && !hiddenQuestions.has(question.questionId);
        }),
      },
    }];
  });
  const questionSection = new Map<string, number>();
  definition.sections.forEach((section, sectionIndex) => {
    section.questions.forEach((question) =>
      questionSection.set(question.questionId, sectionIndex));
  });
  const result: typeof definition.sections = [];
  let cursor = 0;
  while (cursor < visible.length) {
    const current = visible[cursor];
    result.push(current.section);
    const navigation = matchingRules.find((rule) => {
      if (rule.action !== "routeToSection" && rule.action !== "finish") {
        return false;
      }
      const sourceIndex = Math.max(...rule.conditions.map((condition) =>
        questionSection.get(condition.questionId) ?? -1));
      return sourceIndex === current.originalIndex;
    });
    if (navigation?.action === "finish") break;
    if (navigation?.action === "routeToSection" &&
        navigation.targetSectionId) {
      const targetIndex = definition.sections.findIndex((section) =>
        section.sectionId === navigation.targetSectionId);
      const next = visible.findIndex((section) =>
        section.originalIndex >= targetIndex);
      if (next < 0 || next <= cursor) break;
      cursor = next;
      continue;
    }
    cursor += 1;
  }
  return result;
}

/**
 * The answers as the server takes them: without what a hidden question still
 * holds when it isn't valid, which would stop every save over a question the
 * guest can't see.
 */
export function savablePublicFormAnswers(
  definition: PublicFormDefinition,
  answers: PublicFormAnswers
): PublicFormAnswers {
  const shown = new Set(visiblePublicFormSections(definition, answers)
    .flatMap((section) => section.questions.map((question) => question.questionId)));
  const hidden = definition.sections.flatMap((section) => section.questions).filter((question) =>
    !shown.has(question.questionId) && !isEmptyAnswer(answers[question.questionId]));
  const invalid = validatePublicFormAnswers(hidden, answers);
  return Object.keys(invalid).length === 0 ? answers :
    // An answer that goes can hide another question in turn.
    savablePublicFormAnswers(definition, Object.fromEntries(
      Object.entries(answers).filter(([id]) => !(id in invalid))));
}

/** A question answered with files, which belong to the draft they were sent with. */
export function isUploadQuestion(question: PublicFormQuestion): boolean {
  return question.kind === "file" || question.kind === "signature";
}

function ruleTargets(
  rules: PublicFormDefinition["logicRules"],
  action: "showSection" | "hideSection" | "showQuestion" | "hideQuestion",
  kind: "section" | "question"
) {
  return new Set(rules.flatMap((rule) => {
    if (rule.action !== action) return [];
    const target = kind === "section" ?
      rule.targetSectionId : rule.targetQuestionId;
    return target ? [target] : [];
  }));
}

export function validatePublicFormAnswers(
  questions: readonly PublicFormQuestion[],
  answers: PublicFormAnswers
): Record<string, string> {
  const errors: Record<string, string> = {};
  for (const question of questions) {
    const answer = answers[question.questionId];
    if (question.required && isEmptyAnswer(answer)) {
      errors[question.questionId] = `${question.label} is required.`;
      continue;
    }
    if (isEmptyAnswer(answer)) continue;
    const error = validateQuestion(question, answer);
    if (error) errors[question.questionId] = error;
  }
  return errors;
}

const uploadTypeNames = {
  "image/jpeg": "JPEG", "image/png": "PNG", "image/webp": "WebP", "application/pdf": "PDF",
} as const;

const megabyte = 1024 * 1024;

/** The type an upload is sent as, or null when forms don't take it. */
export function uploadContentType(type: string): keyof typeof uploadTypeNames | null {
  return Object.hasOwn(uploadTypeNames, type) ? type as keyof typeof uploadTypeNames : null;
}

/**
 * What a file question takes. The server keeps the same rule
 * (uploadPolicy in domain/forms/organizerFormResponses.ts).
 */
export function uploadRules(question: PublicFormQuestion) {
  const {allowedMimeTypes, maxFileCount, maxFileSizeBytes} = question.validation;
  const types = allowedMimeTypes.length > 0 ? allowedMimeTypes : Object.keys(uploadTypeNames);
  const names = types.map((type) => uploadTypeNames[type as keyof typeof uploadTypeNames] ?? type);
  const maxBytes = Math.min(maxFileSizeBytes ?? 10 * megabyte, 25 * megabyte);
  return {
    types, maxBytes, maxFiles: maxFileCount ?? 1,
    typesText: names.length > 1 ? `${names.slice(0, -1).join(", ")} or ${names.at(-1)}` : names[0],
    sizeText: maxBytes >= megabyte ? `${Math.floor(maxBytes / megabyte * 10) / 10} MB` :
      `${Math.floor(maxBytes / 1024)} KB`,
  };
}

/** What a file question takes, in one line for the guest. */
export function uploadLimitText(question: PublicFormQuestion): string {
  const {maxFiles, typesText, sizeText} = uploadRules(question);
  return maxFiles > 1 ?
    fill(publicFormsCopy.uploadLimitMany, {count: maxFiles, size: sizeText, types: typesText}) :
    fill(publicFormsCopy.uploadLimit, {size: sizeText, types: typesText});
}

/** Why these files can't be sent for a file question, before any is read; null when they can. */
export function uploadProblem(question: PublicFormQuestion,
  files: ReadonlyArray<{blob: Blob}>): string | null {
  const {types, maxBytes, maxFiles, typesText, sizeText} = uploadRules(question);
  const problem = files.length > maxFiles ?
    maxFiles === 1 ? publicFormsCopy.uploadOnlyOne : fill(publicFormsCopy.uploadTooMany, {count: maxFiles}) :
    files.some(({blob}) => !types.includes(blob.type)) ? fill(publicFormsCopy.uploadTypeWrong, {types: typesText}) :
      files.some(({blob}) => blob.size > maxBytes) ? fill(publicFormsCopy.uploadTooLarge, {size: sizeText}) : null;
  // The organizer's own words first; the reason still follows.
  const own = question.validation.customError?.trim();
  return problem && own ? `${own}${/[.!?]$/u.test(own) ? "" : "."} ${problem}` : problem;
}

/** As long as an answer typed under "Other" can be. */
export const typedAnswerMaxLength = 160;

/**
 * Whether this answer was typed under "Other". The server keeps the same rule
 * (domain/forms/formTypedAnswers.ts).
 */
export function isTypedAnswer(
  question: PublicFormQuestion,
  answer: PublicFormAnswer | undefined
): answer is string {
  return question.allowsOther === true && question.kind === "singleChoice" &&
    typeof answer === "string" && answer.trim().length > 0 &&
    answer.length <= typedAnswerMaxLength &&
    !question.options.some((option) => option.value === answer);
}

/** Whether the form tells the guest this answer may shape event groups. */
export function shapesGroups(question: PublicFormQuestion): boolean {
  return question.usedForGrouping === true;
}

/**
 * An answer about the person, such as gender or age, is used only after its
 * own yes. The server keeps the same rule (domain/forms/formGroupingUse.ts)
 * and refuses a yes to any other question.
 */
export function groupingNeedsOwnYes(question: PublicFormQuestion): boolean {
  return question.canonicalFieldId !== null || question.privacyClass !== "organizerCustom";
}

export function answerSummary(
  question: PublicFormQuestion,
  answer: PublicFormAnswer | undefined,
  cityOptions: PublicOrganizerForm["cityOptions"] = []
): string {
  if (answer === undefined || answer === null || answer === "") return "";
  if (typeof answer === "string" && question.canonicalFieldId === "city" &&
      question.answerDestination === "catchProfile") {
    const city = cityOptions.find((option) => option.marketId === answer);
    if (city) return `${city.label}, ${city.regionName}`;
  }
  if (question.kind === "singleChoice" && typeof answer === "string") {
    return question.options.find((option) => option.value === answer)?.label ?? answer;
  }
  if (question.kind === "multiChoice" && Array.isArray(answer)) {
    return answer.map((value) => question.options.find((option) =>
      option.value === value)?.label ?? value).join(", ");
  }
  if (Array.isArray(answer)) return answer.join(", ");
  if (typeof answer === "boolean") return answer ? "Yes" : "No";
  return String(answer);
}

function ruleMatches(
  rule: PublicFormDefinition["logicRules"][number],
  answers: PublicFormAnswers
) {
  const matches = rule.conditions.map((condition) => {
    const answer = answers[condition.questionId];
    const values = Array.isArray(answer) ? answer : [answer];
    const expected = condition.expectedValues;
    switch (condition.operator) {
    case "answered": return !isEmptyAnswer(answer);
    case "notAnswered": return isEmptyAnswer(answer);
    case "equals": return expected.some((value) => answer === value);
    case "notEquals": return expected.every((value) => answer !== value);
    case "contains": return expected.some((value) => values.includes(value));
    case "notContains": return expected.every((value) => !values.includes(value));
    case "greaterThan": return typeof answer === "number" &&
        typeof expected[0] === "number" && answer > expected[0];
    case "lessThan": return typeof answer === "number" &&
        typeof expected[0] === "number" && answer < expected[0];
    }
  });
  return rule.conditionMode === "all" ? matches.every(Boolean) :
    matches.some(Boolean);
}

function validateQuestion(
  question: PublicFormQuestion,
  answer: PublicFormAnswer
): string | null {
  const invalid = question.validation.customError ??
    `${question.label} is invalid.`;
  const stringKind = question.kind === "shortText" ||
    question.kind === "longText" || question.kind === "date" ||
    question.kind === "phone" || question.kind === "email" ||
    question.kind === "url" || question.kind === "signature";
  if (stringKind && typeof answer !== "string") return invalid;
  if (question.kind === "number" &&
      (typeof answer !== "number" || !Number.isFinite(answer))) return invalid;
  if ((question.kind === "boolean" ||
       question.kind === "acknowledgement") &&
      typeof answer !== "boolean") return invalid;
  if (question.kind === "singleChoice" && typeof answer !== "string") {
    return invalid;
  }
  if ((question.kind === "multiChoice" || question.kind === "file") &&
      !Array.isArray(answer)) return invalid;
  if (question.kind === "email" &&
      (typeof answer !== "string" ||
       !/^[^\s@]+@[^\s@]+\.[^\s@]+$/u.test(answer))) return invalid;
  if (question.kind === "phone" &&
      (typeof answer !== "string" ||
       catchPhoneE164(answer, activePhoneCountry) === null)) {
    return invalid;
  }
  if (question.kind === "url" && typeof answer === "string") {
    try {
      const url = new URL(answer);
      if (url.protocol !== "https:" && url.protocol !== "http:") return invalid;
    } catch {
      return invalid;
    }
  }
  if (question.kind === "date" && typeof answer === "string") {
    const date = new Date(`${answer}T00:00:00.000Z`);
    if (!/^\d{4}-\d{2}-\d{2}$/u.test(answer) ||
        Number.isNaN(date.getTime()) ||
        date.toISOString().slice(0, 10) !== answer ||
        (question.validation.earliestDate !== null &&
         answer < question.validation.earliestDate) ||
        (question.validation.latestDate !== null &&
         answer > question.validation.latestDate)) return invalid;
  }
  if (typeof answer === "string") {
    const length = answer.trim().length;
    if (question.validation.minLength !== null &&
        length < question.validation.minLength) return invalid;
    if (question.validation.maxLength !== null &&
        length > question.validation.maxLength) return invalid;
    const pattern = question.validation.patternPreset;
    const patterns = {
      lettersAndSpaces: /^[\p{L}\p{M} '\u2019-]+$/u,
      alphanumeric: /^[\p{L}\p{M}\p{N} _.'\u2019-]+$/u,
      postalCode: /^[\p{L}\p{N} -]{3,12}$/u,
      handle: /^@?[A-Za-z0-9_.-]{2,39}$/u,
    } as const;
    if (pattern !== null && !patterns[pattern].test(answer.trim())) {
      return invalid;
    }
  }
  if (typeof answer === "number") {
    if (question.validation.minNumber !== null &&
        answer < question.validation.minNumber) return invalid;
    if (question.validation.maxNumber !== null &&
        answer > question.validation.maxNumber) return invalid;
  }
  if (question.kind === "acknowledgement" && question.required &&
      answer !== true) return invalid;
  if (question.kind === "singleChoice" && typeof answer === "string" &&
      !question.options.some((option) => option.value === answer) &&
      !isTypedAnswer(question, answer)) {
    return invalid;
  }
  if (question.kind === "multiChoice" && Array.isArray(answer)) {
    const allowed = new Set(question.options.map((option) => option.value));
    if (answer.some((value) => !allowed.has(value)) ||
        new Set(answer).size !== answer.length ||
        (question.validation.minSelections !== null &&
         answer.length < question.validation.minSelections) ||
        (question.validation.maxSelections !== null &&
         answer.length > question.validation.maxSelections)) return invalid;
  }
  if (question.kind === "file" && Array.isArray(answer) &&
      (answer.length > (question.validation.maxFileCount ?? 1) ||
       new Set(answer).size !== answer.length)) return invalid;
  return null;
}

export function isEmptyAnswer(answer: PublicFormAnswer | undefined) {
  return answer === undefined || answer === null || answer === "" ||
    (Array.isArray(answer) && answer.length === 0);
}
