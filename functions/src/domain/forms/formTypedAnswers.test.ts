import assert from "node:assert/strict";
import test from "node:test";
import {createFormPaymentFixture} from
  "./formPayments/formPaymentTestStore";
import {isTypedAnswer} from "./formTypedAnswers";
import {materializeImportedForm, validateOrganizerFormDefinition} from
  "./organizerForms";
import {validateAnswerShape} from "./organizerFormResponses";

type Question = ReturnType<typeof createFormPaymentFixture>["version"][
  "definition"]["sections"][number]["questions"][number];

function form(change: Partial<Question> = {}) {
  const {definition} = createFormPaymentFixture().version;
  const base = definition.sections[0].questions[0];
  definition.sections[0].questions = [{...base, questionId: "college",
    key: "college", kind: "singleChoice", required: true,
    canonicalFieldId: null, privacyClass: "organizerCustom",
    answerDestination: "organizerOnly", allowsOther: true, options: [
      {optionId: "north", label: "North College", value: "north"},
      {optionId: "south", label: "South College", value: "south"}],
    ...change}];
  return definition;
}
const issues = (change: Partial<Question>) =>
  validateOrganizerFormDefinition(form(change)).map(({code}) => code);
const answer = (value: string, change: Partial<Question> = {}) => () =>
  validateAnswerShape(form(change), {college: value}, true);

test("a question with Other takes a typed answer, and no other does", () => {
  assert.doesNotThrow(answer("north"));
  assert.doesNotThrow(answer("Lakeside Institute"));
  assert.throws(answer("Lakeside Institute", {allowsOther: undefined}));
  assert.throws(answer(""), /is required/u);
  assert.throws(answer("   "));
  assert.throws(answer("a".repeat(161)));
});

test("only a made-up question with one answer to pick can offer Other", () => {
  assert.ok(!issues({}).includes("otherUnsupported"));
  assert.ok(issues({kind: "multiChoice"}).includes("otherUnsupported"));
  assert.ok(issues({kind: "shortText", options: []})
    .includes("otherUnsupported"));
  assert.ok(issues({canonicalFieldId: "gender"})
    .includes("otherUnsupported"));
});

test("a picked option is never read as typed", () => {
  const [question] = form().sections[0].questions;
  assert.equal(isTypedAnswer(question, "north"), false);
  assert.equal(isTypedAnswer(question, "North"), true);
  assert.equal(isTypedAnswer({...question, allowsOther: false}, "North"),
    false);
  assert.equal(isTypedAnswer(question, ["North"]), false);
});

test("an imported question keeps its Other option", () => {
  const imported = materializeImportedForm({formId: "form-1",
    defaultTargetKind: "organizer", defaultTargetId: null,
    content: {title: "Hack night", description: null, logic: [], sections: [
      {id: "s1", title: "About you", description: null, questions: [
        {key: "college", label: "College", helpText: null,
          kind: "singleChoice", required: false, canonicalFieldId: null,
          privacyClass: "organizerCustom", allowsOther: true, options: [
            {label: "North", value: "North"},
            {label: "South", value: "South"}]}]}]}});
  assert.equal(imported.sections[0].questions[0].allowsOther, true);
});
