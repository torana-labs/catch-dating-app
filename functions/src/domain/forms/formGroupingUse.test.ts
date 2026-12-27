import assert from "node:assert/strict";
import test from "node:test";
import {createFormPaymentFixture} from
  "../../payments/formPayments/formPaymentTestStore";
import {canUseForGrouping, formGroupingUse, groupingNeedsOwnYes,
  normalizeFormGroupingChoices} from "./formGroupingUse";

type Question = ReturnType<typeof createFormPaymentFixture>["version"][
  "definition"]["sections"][number]["questions"][number];

function form() {
  const {version} = createFormPaymentFixture();
  const base = version.definition.sections[0].questions[0];
  const question = (questionId: string, change: Partial<Question>) => ({
    ...base, questionId, key: questionId, kind: "singleChoice" as const,
    canonicalFieldId: null, usedForGrouping: true, ...change});
  version.definition.sections[0].questions = [
    question("college", {}),
    question("gender", {canonicalFieldId: "gender",
      privacyClass: "sensitive"}),
    question("diet", {usedForGrouping: false}),
  ];
  return version.definition;
}
const use = (choices: Parameters<typeof formGroupingUse>[1]["groupingChoices"],
  id: string) => formGroupingUse(form(), {groupingChoices: choices}, id);

test("an answer is used only after the form told the guest", () => {
  assert.equal(use(undefined, "college"), "untold");
  assert.equal(use({optedOut: false, allowedQuestionIds: []}, "college"),
    "allowed");
  assert.equal(use({optedOut: false, allowedQuestionIds: []}, "diet"),
    "untold");
});

test("an answer about the person needs its own yes", () => {
  assert.equal(use({optedOut: false, allowedQuestionIds: []}, "gender"),
    "refused");
  assert.equal(use({optedOut: false, allowedQuestionIds: ["gender"]},
    "gender"), "allowed");
});

test("opting out covers every answer, even one allowed by itself", () => {
  const choices = {optedOut: true, allowedQuestionIds: ["gender"]};
  assert.equal(use(choices, "college"), "refused");
  assert.equal(use(choices, "gender"), "refused");
});

test("a person field needs its own yes however the organizer classed it",
  () => {
    assert.equal(groupingNeedsOwnYes({canonicalFieldId: "gender",
      privacyClass: "organizerCustom"}), true);
    assert.equal(groupingNeedsOwnYes({canonicalFieldId: null,
      privacyClass: "sensitive"}), true);
    assert.equal(groupingNeedsOwnYes({canonicalFieldId: null,
      privacyClass: "organizerCustom"}), false);
  });

test("only comparable answers that are not contact details can be used", () => {
  assert.equal(canUseForGrouping({kind: "number",
    privacyClass: "organizerCustom"}), true);
  assert.equal(canUseForGrouping({kind: "shortText",
    privacyClass: "organizerCustom"}), false);
  assert.equal(canUseForGrouping({kind: "singleChoice",
    privacyClass: "contact"}), false);
});

test("a yes is refused for a question that never asked for one", () => {
  const save = (allowedQuestionIds: string[]) => normalizeFormGroupingChoices({
    choices: {optedOut: false, allowedQuestionIds}, previous: undefined,
    definition: form()});
  assert.deepEqual(save(["gender"]),
    {optedOut: false, allowedQuestionIds: ["gender"]});
  for (const id of ["college", "diet", "unknown"]) {
    assert.throws(() => save([id]), /not offered by this form/u);
  }
});

test("a save without choices keeps the guest's last ones", () => {
  const previous = {optedOut: true, allowedQuestionIds: []};
  assert.equal(normalizeFormGroupingChoices({choices: undefined, previous,
    definition: form()}), previous);
});
