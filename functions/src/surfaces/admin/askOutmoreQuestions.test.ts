import assert from "node:assert/strict";
import test from "node:test";
import {FakeFirestore} from "../../platform/operations/testFirestore";
import {contractValidator} from
  "../../platform/testing/contractTestValidators";
import {listAskOutmoreQuestions} from "./askOutmoreQuestions";

const valid =
  contractValidator("AdminListAskOutmoreQuestionsCallableResponse");
const at = (minute: number) => {
  const date = new Date(Date.UTC(2026, 11, 30, 10, minute));
  return {toDate: () => date, toMillis: () => date.getTime(),
    valueOf: () => date.getTime()};
};

test("Admin reads the unanswered questions newest first, with the spend",
  async () => {
    const db = new FakeFirestore();
    for (let index = 0; index < 30; index++) {
      const id = index.toString(16).padStart(64, "0");
      const answered = index % 10 === 0;
      db.write(`askOutmoreQuestions/${id}`, {schemaVersion: 1, questionId: id,
        conversationId: "c".repeat(64), question: `Question ${index}`,
        answered, outcome: answered ? "answered" : "not_in_pages",
        answer: answered ? "Yes." : null, sources: [], path: "/pricing/",
        city: null, format: null, at: at(index), expiresAt: at(index)});
    }
    db.write("aiFallbackUsage/ask-2026-12", {spentMicros: 1234});
    const deps = {db: db as unknown as FirebaseFirestore.Firestore,
      now: () => new Date("2026-12-31T00:00:00Z")};
    const first = await listAskOutmoreQuestions(deps, {show: "unanswered"});
    assert.equal(valid(first), true, JSON.stringify(valid.errors));
    assert.equal(first.questions.length, 25);
    assert.equal(first.questions[0].question, "Question 29");
    assert.ok(first.questions.every((item) => item.outcome !== "answered"));
    assert.deepEqual(first.month,
      {key: "2026-12", spentMicros: 1234, capMicros: 20_000_000});
    assert.equal(first.on, false);
    const rest = await listAskOutmoreQuestions(deps,
      {show: "unanswered", cursor: first.nextCursor!});
    assert.equal(rest.questions.length, 2);
    assert.equal(rest.nextCursor, null);
    assert.equal((await listAskOutmoreQuestions(deps, {show: "answered"}))
      .questions.length, 3);
  });
