import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import path from "node:path";
import {test} from "node:test";
import Ajv from "ajv";
import type {FakeFirestore} from "../../../../platform/testing/fakeFirestore";
import {typedAnswerFixture} from "../typedAnswerTestFixture";
import {personIds} from "./personIds";
import {CONTACT_DETAILS_SCOPE, type AgentReadContext, type Data} from
  "./readKit";
import {getTypedAnswers} from "./readTypedAnswers";
import {AgentDoorRefusal} from "./refusal";

const validate = new Ajv({strict: false, validateSchema: false}).compile(
  JSON.parse(readFileSync(path.resolve(process.cwd(),
    "../contracts/agent_reads/get_typed_answers_output.schema.json"),
  "utf8")));

async function read(db: FakeFirestore, options: {contacts?: boolean;
  memberUid?: string; organizerId?: string; input?: Data} = {}) {
  const counted: number[] = [];
  const context: AgentReadContext = {db: db.asFirestore(),
    now: new Date("2026-12-29T10:00:00.000Z"),
    organizerId: options.organizerId ?? "org-1",
    memberUid: options.memberUid ?? "host-1",
    scopes: new Set(["forms:read",
      ...(options.contacts ? [CONTACT_DETAILS_SCOPE] : [])]),
    meter: {people: async (count) => {
      counted.push(count);
    }, exportFile: async () => assert.fail("no file")},
    personIds: personIds("test-person-id-secret-of-32-chars", "org-1")};
  const output = await getTypedAnswers(context,
    {eventId: "event-1", ...options.input});
  assert.ok(validate(output), JSON.stringify(validate.errors));
  return {output, counted, question: (output.questions as Data[])[0]};
}

test("typed answers are counted and nobody is named", async () => {
  const {output, counted, question} = await read(typedAnswerFixture());
  assert.deepEqual(question, {featureId: "feature-1",
    question: "Which college?", choices: ["North College", "South College"],
    groups: [], unsortedGuests: 4, unsorted: [
      {answer: "north clg", guests: 2}, {answer: "Lakeside", guests: 1}]});
  assert.deepEqual(counted, [3]);
  // Not a guest, a guest who opted out, or an answer with a phone number.
  assert.doesNotMatch(JSON.stringify(output), /guest-|Name of|Secret|98000/u);
  assert.match(JSON.stringify((await read(typedAnswerFixture(),
    {contacts: true})).output), /98000/u);
});

test("what is already sorted comes back by name", async () => {
  const db = typedAnswerFixture();
  await db.asFirestore().doc("eventTypedAnswerSortings/event-1").set({
    eventId: "event-1", organizerId: "org-1", sortings: [{
      featureId: "feature-1", groups: [{groupId: "typed_1",
        label: "Lakeside", answers: ["Lakeside"]}]}]});
  const {question} = await read(db);
  assert.deepEqual(question.groups,
    [{name: "Lakeside", answers: ["Lakeside"]}]);
  assert.equal(question.unsortedGuests, 3);
});

test("it needs a member who may read answers, and their own event",
  async () => {
    await assert.rejects(read(typedAnswerFixture(),
      {memberUid: "events-only"}), AgentDoorRefusal);
    await assert.rejects(read(typedAnswerFixture(), {organizerId: "org-2"}),
      AgentDoorRefusal);
    await assert.rejects(read(typedAnswerFixture(), {input: {more: 1}}),
      AgentDoorRefusal);
    const db = typedAnswerFixture();
    await db.asFirestore().doc("eventSuccessPlans/event-1").delete();
    assert.deepEqual((await read(db)).output.questions, []);
  });
