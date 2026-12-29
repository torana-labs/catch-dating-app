import assert from "node:assert/strict";
import test from "node:test";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {contractValidator} from
  "../../../platform/testing/contractTestValidators";
import type {FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {sortTypedAnswersHandler} from "./sortTypedAnswers";
import {typedAnswerFixture} from "./typedAnswerTestFixture";

const KEY = "sort-answers-000001";
const SORTINGS = "eventTypedAnswerSortings/event-1";
const PLAN = "eventSuccessPlans/event-1";
const validate = contractValidator("SortTypedAnswersCallableResponse");

const GROUPS = [
  {name: "north college", answers: ["north clg"]},
  {name: "Lakeside", answers: ["Lakeside"]},
];

function harness(db: FakeFirestore = typedAnswerFixture()) {
  const limits: string[] = [];
  const run = async (data: object, uid = "host-1") => {
    const response = await sortTypedAnswersHandler({data, auth: {uid,
      token: {phone_number: "+919000000003"}}, rawRequest: {headers: {}},
    } as unknown as CallableRequest<unknown>, {
      firestore: () => db.asFirestore(),
      now: () => new Date("2026-12-29T10:00:00.000Z"),
      checkRateLimit: (async (_db: unknown, _uid: string, action: string) => {
        limits.push(action);
      }) as never,
    });
    assert.ok(validate(response), JSON.stringify(validate.errors));
    return response;
  };
  const input = (groups: object[], featureId = "feature-1") =>
    ({eventId: "event-1", questions: [{featureId, groups}]});
  const preview = (groups: object[] = GROUPS, uid?: string,
    featureId?: string) => run({mode: "preview", idempotencyKey: KEY,
    surface: "agent", input: input(groups, featureId)}, uid);
  const apply = (previewHash: string, more: object = {},
    groups: object[] = GROUPS) => run({mode: "apply", idempotencyKey: KEY,
    surface: "website", confirm: {commandId: "groups.sort-answers",
      previewHash}, input: input(groups), ...more});
  const doc = async (path: string) =>
    (await db.asFirestore().doc(path).get()).data();
  return {db, limits, preview, apply, doc};
}

const refusal = (code: string, reason?: string) => (error: unknown) =>
  error instanceof HttpsError && error.code === code && (!reason ||
    (error.details as {reason?: string}).reason === reason);

test("a person approves exactly the sorting they read", async () => {
  const h = harness();
  const shown = await h.preview();
  assert.equal(shown.status, "previewed");
  assert.deepEqual(shown.summary.lines.slice(0, 3), ["Which college?",
    "North College: “north clg”", "New group Lakeside: “Lakeside”"]);
  assert.equal(await h.doc(SORTINGS), undefined);
  assert.ok(h.limits.every((action) => action.startsWith("agent_")));

  await assert.rejects(h.apply(shown.previewHash, {surface: "agent"}),
    refusal("permission-denied", "approval_required"));
  await assert.rejects(h.apply(shown.previewHash, {confirm: undefined}),
    refusal("invalid-argument", "confirm_required"));
  await assert.rejects(h.apply(shown.previewHash, {},
    [{name: "South College", answers: ["north clg"]}]),
  refusal("aborted", "changed_since_preview"));
  assert.equal(await h.doc(SORTINGS), undefined);

  assert.equal((await h.apply(shown.previewHash)).status, "applied");
  assert.deepEqual((await h.doc(SORTINGS))?.sortings, [{
    featureId: "feature-1", groups: [
      {groupId: "north", label: "North College", answers: ["north clg"]},
      {groupId: "typed_1", label: "Lakeside", answers: ["Lakeside"]}]}]);
  assert.equal((await h.doc(PLAN))?.assignmentFeatureRevision, 4);
  assert.equal((await h.apply(shown.previewHash)).status, "replayed");
  assert.equal((await h.doc(PLAN))?.assignmentFeatureRevision, 4);

  // Guests can read the plan, and receipts outlive the event.
  const kept = JSON.stringify([await h.doc(PLAN),
    ...await Promise.all(h.db.paths("commandReceipts/").map(h.doc))]);
  assert.doesNotMatch(kept, /Lakeside|north clg/u);
});

test("a retry after a crash finds its own save", async () => {
  const h = harness();
  const {previewHash} = await h.preview();
  await h.apply(previewHash);
  for (const path of h.db.paths("commandReceipts/")) {
    await h.db.asFirestore().doc(path).delete();
  }
  assert.equal((await h.apply(previewHash)).status, "applied");
  assert.equal((await h.doc(PLAN))?.assignmentFeatureRevision, 4);
});

test("the preview never tells whether a guest gave an answer", async () => {
  const h = harness();
  const real = await h.preview([{name: "Hill", answers: ["Lakeside"]}]);
  const invented = await h.preview([{name: "Hill", answers: ["Nowhere"]}]);
  const plain = (response: object) => JSON.stringify({...response,
    previewHash: ""}).replaceAll("Nowhere", "Lakeside");
  assert.equal(plain(real), plain(invented));
});

test("a sorting that can't be saved is refused, with a reason", async () => {
  const reasons = async (h: ReturnType<typeof harness>, groups?: object[],
    featureId?: string) => {
    const response = await h.preview(groups, "host-1", featureId);
    assert.equal(response.status, "refused");
    return response.result.reasons;
  };
  const h = harness();
  assert.deepEqual(await reasons(h, GROUPS, "feature-9"),
    ["question_not_found"]);
  assert.deepEqual(await reasons(h, [{name: "Hill", answers: ["HI"]},
    {name: "Lake", answers: ["hi"]}]), ["sorting_conflicts"]);
  assert.deepEqual(await reasons(h, Array.from({length: 10}, (_, group) =>
    ({name: `Group ${group}`, answers: Array.from({length: 4}, (_, item) =>
      `${"long answer ".repeat(12)}${group} ${item}`)}))),
  ["too_much_at_once"]);
  await h.apply((await h.preview()).previewHash);
  assert.deepEqual(await reasons(h), ["nothing_to_change"]);

  const started = harness();
  await started.db.asFirestore().doc(PLAN).update({status: "live"});
  assert.deepEqual(await reasons(started), ["groups_locked"]);
});

test("a host who can't read answers can't sort them", async () => {
  await assert.rejects(harness().preview(GROUPS, "events-only"),
    refusal("permission-denied"));
  await assert.rejects(harness().preview(GROUPS, "stranger"),
    refusal("permission-denied"));
});
