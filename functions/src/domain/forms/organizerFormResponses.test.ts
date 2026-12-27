import assert from "node:assert/strict";
import test from "node:test";
import {HttpsError} from "firebase-functions/v2/https";
import {uploadPolicy, validateAnswerShape} from "./organizerFormResponses";
import type {OrganizerFormVersionDocument} from
  "../../platform/generated/firestoreAdminTypes";

type Definition = OrganizerFormVersionDocument["definition"];
type Question = Definition["sections"][number]["questions"][number];

test("respondent validation accepts valid partial and complete answers", () => {
  const value = definition([
    question("name", "Name", "shortText", true),
    question("contact", "Email", "email", true),
    question("interests", "Interests", "multiChoice", false, [
      ["walks", "Walks"],
      ["quiz", "Quiz nights"],
    ]),
  ]);

  assert.doesNotThrow(() => validateAnswerShape(value, {name: "Ada"}, false));
  assert.doesNotThrow(() => validateAnswerShape(value, {
    name: "Ada",
    contact: "ada@example.com",
    interests: ["walks"],
  }, true));
});

test("respondent validation rejects unknown and missing answers", () => {
  const value = definition([
    question("name", "Name", "shortText", true),
  ]);

  assertHttpsCode(
    () => validateAnswerShape(value, {unknown: "answer"}, false),
    "invalid-argument"
  );
  assertHttpsCode(
    () => validateAnswerShape(value, {}, true),
    "invalid-argument"
  );
});

test("respondent validation enforces typed option and numeric bounds", () => {
  const count = question("count", "Group size", "number", false);
  count.validation.minNumber = 2;
  count.validation.maxNumber = 8;
  const format = question("format", "Format", "singleChoice", false, [
    ["walk", "Walk"],
    ["run", "Run"],
  ]);
  const value = definition([count, format]);

  assertHttpsCode(
    () => validateAnswerShape(value, {count: 1}, false),
    "invalid-argument"
  );
  assertHttpsCode(
    () => validateAnswerShape(value, {format: "crawl"}, false),
    "invalid-argument"
  );
});

test("Catch city answers must reference a canonical Indian market", () => {
  const city = question("city", "City", "shortText", true);
  city.canonicalFieldId = "city";
  city.answerDestination = "catchProfile";
  const value = definition([city]);
  assert.doesNotThrow(() => validateAnswerShape(value, {
    city: "in-ka-bengaluru",
  }, true));
  for (const answer of ["Bangalore", "au-nsw-sydney", "unknown"]) {
    assertHttpsCode(() => validateAnswerShape(value, {city: answer}, true),
      "invalid-argument");
  }
});

test("respondent validation checks contact and consent shapes", () => {
  const value = definition([
    question("email", "Email", "email", false),
    question("phone", "Phone", "phone", false),
    question("site", "Website", "url", false),
    question("date", "Date", "date", false),
    question("agree", "Agreement", "acknowledgement", true),
  ]);

  const invalidAnswers: Array<Record<string, string | boolean>> = [
    {email: "not-an-email"},
    {phone: "123"},
    {site: "javascript:alert(1)"},
    {date: "18/08/2026"},
    {agree: false},
  ];
  for (const answers of invalidAnswers) {
    assertHttpsCode(
      () => validateAnswerShape(value, answers, false),
      "invalid-argument"
    );
  }
});

test("respondent validation accepts only scoped asset identifiers", () => {
  const file = question("proof", "Proof", "file", true);
  file.validation.maxFileCount = 2;
  const signature = question("signature", "Signature", "signature", true);
  const value = definition([file, signature]);

  assert.doesNotThrow(() => validateAnswerShape(value, {
    proof: ["formasset_one", "formasset_two"],
    signature: "formasset_signature",
  }, true));
  assertHttpsCode(
    () => validateAnswerShape(value, {
      proof: ["one", "two", "three"],
      signature: "formasset_signature",
    }, true),
    "invalid-argument"
  );
  assertHttpsCode(
    () => validateAnswerShape(value, {
      proof: "https://untrusted.example/file.pdf",
      signature: "formasset_signature",
    }, true),
    "invalid-argument"
  );
});

test("upload policy applies question-specific type and size ceilings", () => {
  const file = question("proof", "Proof", "file", false);
  file.validation.allowedMimeTypes = ["application/pdf"];
  file.validation.maxFileSizeBytes = 1024;
  const configured = uploadPolicy(file);
  assert.deepEqual([...configured.contentTypes], ["application/pdf"]);
  assert.equal(configured.maxSizeBytes, 1024);

  const signature = uploadPolicy(
    question("signature", "Signature", "signature", true)
  );
  assert.deepEqual([...signature.contentTypes], ["image/png"]);
  assert.equal(signature.maxSizeBytes, 2 * 1024 * 1024);
});

function definition(questions: Question[]): Definition {
  return {
    title: "Pilot form",
    description: null,
    purpose: "survey",
    defaultTargetKind: "organizer",
    defaultTargetId: null,
    identityPolicy: "anonymous",
    sections: [{
      sectionId: "section-main",
      title: "Details",
      description: null,
      pageBreak: false,
      questions,
    }],
    logicRules: [],
    appearance: {
      preset: "minimal",
      logoAssetId: null,
      coverAssetId: null,
      activityKind: null,
    },
    availability: {
      opensAt: null,
      closesAt: null,
      responseLimit: null,
      closedMessage: null,
    },
    consent: {
      consentCopy: "I consent to sharing these answers.",
      consentVersion: "v1",
      retentionCopy: "The organizer retains this response for its purpose.",
    },
    completion: {
      title: "Thanks",
      message: null,
      actionKind: "none",
      actionLabel: null,
      actionUrl: null,
    },
  };
}

function question(
  questionId: string,
  label: string,
  kind: Question["kind"],
  required: boolean,
  choices: Array<[string, string]> = []
): Question {
  return {
    questionId,
    key: questionId,
    label,
    helpText: null,
    kind,
    required,
    options: choices.map(([value, optionLabel]) => ({
      optionId: `option-${value}`,
      label: optionLabel,
      value,
    })),
    canonicalFieldId: null,
    privacyClass: "organizerCustom",
    prefillPolicy: "never",
    hostPresentation: "detailOnly",
    validation: {
      minLength: null,
      maxLength: null,
      minNumber: null,
      maxNumber: null,
      earliestDate: null,
      latestDate: null,
      minSelections: null,
      maxSelections: null,
      maxFileCount: null,
      maxFileSizeBytes: null,
      allowedMimeTypes: [],
      patternPreset: null,
      customError: null,
    },
  };
}

function assertHttpsCode(action: () => void, code: HttpsError["code"]): void {
  assert.throws(action, (error: unknown) =>
    error instanceof HttpsError && error.code === code);
}

test("complete submission requires only reachable conditional answers", () => {
  const value = definition([
    question("city", "City", "singleChoice", true,
      [["Mumbai", "Mumbai"], ["Dubai", "Dubai"]]),
    question("dubaiYears", "Years in Dubai", "shortText", true),
  ]);
  value.logicRules = [{ruleId: "dubai-only", conditionMode: "all",
    conditions: [{questionId: "city", operator: "equals",
      expectedValues: ["Dubai"]}], action: "showQuestion",
    targetQuestionId: "dubaiYears", targetSectionId: null}];
  assert.doesNotThrow(() => validateAnswerShape(value, {city: "Mumbai"}, true));
  assertHttpsCode(() => validateAnswerShape(value, {city: "Dubai"}, true),
    "invalid-argument");
  assert.doesNotThrow(() => validateAnswerShape(value,
    {city: "Dubai", dubaiYears: "4"}, true));
});
