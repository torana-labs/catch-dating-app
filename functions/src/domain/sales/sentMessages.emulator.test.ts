import assert from "node:assert/strict";
import {after, before, test} from "node:test";
import {deleteApp, initializeApp, type App} from "firebase-admin/app";
import type {Firestore} from "firebase-admin/firestore";
import type {HttpsError} from "firebase-functions/v2/https";
import {getEmulatorFirestore} from
  "../../platform/testing/emulatorFirestore";
import {salesErrorDetails} from "./errors";
import {outreachWordingHash} from "./outreachApprovals";
import {queueEntryForApprovedDraft} from "./outreach";
import {qualificationPolicyHash} from "./qualificationPolicy";
import {salesRelationshipId} from "./records";
import {executeSalesAction, executeSalesRead, type SalesServiceDeps} from
  "./service";
import type {SalesMutationAction, SalesPrincipal} from "./types";

// Messages recorded outside the queue, on real Firestore transactions: they
// change the deal once, count toward the daily limit, and never let a retry
// or a race double anything. Everything here is synthetic.

type Data = Record<string, unknown>;
const enabled = Boolean(process.env.FIRESTORE_EMULATOR_HOST);
const owner: SalesPrincipal = {uid: "sent-owner", roles: ["adminOwner"]};
let app: App;
let db: Firestore;
let deps: SalesServiceDeps;

before(async () => {
  if (!enabled) return;
  app = initializeApp({projectId: "demo-catch-sales-sent"}, "sales-sent");
  db = getEmulatorFirestore(app);
  deps = {firestore: () => db,
    now: () => new Date("2026-12-21T05:00:00.000Z"),
    outreachSuppression: async () => ({state: "clear" as const}),
    authorizeInTransaction: async () => undefined,
    authorizeRead: async () => undefined};
  await run(owner, "outreach.policy.save", {requestId: "sent-policy-01",
    expectedRevision: 0, policy: {timeZone: "Asia/Kolkata",
      rampStartsOn: "2026-12-14", startingDailyCap: 2, weeklyIncrease: 0,
      maximumDailyCap: 2, followUpDays: 3}});
});
after(async () => {
  if (app) await deleteApp(app);
});

async function run(who: SalesPrincipal, action: SalesMutationAction,
  payload: Data): Promise<Data> {
  return await executeSalesAction(who, action, payload, deps) as Data;
}
const bot = (more: Partial<SalesPrincipal> = {}): SalesPrincipal => ({
  uid: owner.uid, roles: ["admin"], clientId: "sent-bot",
  clientAuthUid: "sent-bot-uid", delegationId: "sent-access",
  allHosts: true, organizerIds: [], readEndpoints: false,
  allowedActions: ["activities.log", "outreach.next", "outreach.confirm",
    "outreach.status", "hosts.get"], ...more});

async function host(organizerId: string) {
  await db.doc(`organizers/${organizerId}`).set({
    name: `Synthetic ${organizerId}`, instagramHandle: `${organizerId}.x`});
  await run(owner, "hosts.create",
    {organizerId, requestId: `create-${organizerId}`});
}
/** A qualified host with one approved message waiting in the queue. */
async function approvedMessage(organizerId: string) {
  await host(organizerId);
  const rules = [{ruleId: "activity", claimKey: "recurrence" as const,
    sourceTypes: ["public_web"], confidence: ["high"], minimumCount: 1,
    distinctSignalIds: false, distinctSourceRoots: false, maxAgeDays: 30}];
  const policy = {policyId: "sent-synthetic", version: "v1"};
  const qualification = {...policy,
    policyHash: qualificationPolicyHash({...policy, rules})};
  const contactId = `${organizerId}-contact`;
  const text = `Hello, ${organizerId}.`;
  const contentHash = outreachWordingHash(null, text);
  const draftId = `${organizerId}-draft`;
  const evidence = {classification: "sales_private", organizerId,
    claimKey: "recurrence", sourceType: "public_web", confidence: "high",
    sourceRef: "https://example.com/events", validThrough: null,
    observedAt: "2026-12-15T00:00:00.000Z"};
  const batch = db.batch();
  batch.set(db.doc("salesSettings/qualificationPolicy"), {schemaVersion: 1,
    classification: "sales_private", status: "active", rules,
    ...qualification});
  batch.update(db.doc(`organizerSalesAccounts/${organizerId}`),
    {researchStatus: "qualified", qualificationPolicy: qualification});
  batch.set(db.doc(`salesEvidence/${organizerId}-activity`), {...evidence,
    evidenceId: `${organizerId}-activity`, contactId: null});
  batch.set(db.doc(`salesEvidence/${organizerId}-person`), {...evidence,
    evidenceId: `${organizerId}-person`, contactId});
  batch.set(db.doc(`salesContactRelationships/${
    salesRelationshipId(organizerId, contactId)}`), {
    classification: "sales_private", organizerId, contactId,
    contactabilityStatus: "draft_reviewed", endpoints: [],
    draftReviewEvidenceId: `${organizerId}-person`});
  batch.set(db.doc(`salesOutreachDrafts/${draftId}`), {
    classification: "sales_private", draftId, organizerId,
    status: "approved", draft: {channel: "message", subject: null, text,
      contentHash}});
  batch.set(db.doc(`salesOutreachQueue/${draftId}`),
    queueEntryForApprovedDraft({draftId, organizerId, contactId,
      opportunityId: `${organizerId}-deal`, channel: "message", contentHash},
    "2026-12-20T01:00:00.000Z", false, null, `${organizerId}.x`));
  await batch.commit();
}
const sent = (organizerId: string, requestId: string, more: Data = {}) => ({
  organizerId, requestId, type: "outreach_sent_manual",
  channel: "instagram_dm", attestation: "sent_elsewhere_by_actor",
  occurredAt: "2026-12-21T04:00:00.000Z", note: "Sent from my phone.",
  ...more});
const reply = (organizerId: string, requestId: string, occurredAt: string) =>
  ({organizerId, requestId, type: "reply", occurredAt, note: "They wrote."});
const rows = async (collection: string, organizerId: string) =>
  (await db.collection(collection).where("organizerId", "==", organizerId)
    .get()).docs.map((doc) => doc.data());
const code = (expected: string) => (error: unknown) => {
  assert.equal(salesErrorDetails(error as HttpsError)?.code, expected,
    String(error));
  return true;
};
const used = async () => ((await executeSalesRead(owner, "outreach.status",
  {}, deps)).quota as {used: number}).used;

test("a message sent elsewhere moves the deal and opens one follow-up",
  {skip: !enabled}, async () => {
    await host("sent-one");
    const before = await used();
    // The same message, reported several times at once under different IDs.
    const results = await Promise.all([1, 2, 3].map((index) =>
      run(index === 1 ? owner : bot(), "activities.log",
        sent("sent-one", `sent-one-log-${index}`))));
    assert.equal(results.filter((row) => row.alreadyRecorded).length, 2);
    assert.equal((await rows("salesActivities", "sent-one")).length, 1);
    const [deal, ...others] = await rows("salesOpportunities", "sent-one");
    assert.deepEqual([deal.stage, others.length], ["contacted", 0]);
    const [task, ...extra] = await rows("salesTasks", "sent-one");
    assert.deepEqual([task.kind, task.status, task.dueAt, extra.length],
      ["follow_up", "open", "2026-12-24T04:00:00.000Z", 0]);
    assert.equal(await used() - before, 1, "it counts toward today's limit");

    // A second message continues the conversation: a new follow-up replaces
    // the first, the deal stays, and the limit doesn't move.
    const again = await run(owner, "activities.log", sent("sent-one",
      "sent-one-more1", {occurredAt: "2026-12-21T04:30:00.000Z"}));
    assert.deepEqual(again.closedTaskIds, [task.taskId]);
    assert.equal(again.countsTowardDailyLimit, false);
    assert.equal(await used() - before, 1);
    const open = (await rows("salesTasks", "sent-one"))
      .filter((row) => row.status === "open");
    assert.equal(open.length, 1);

    // Their reply answers it and closes the follow-up, once.
    const answer = reply("sent-one", "sent-one-reply",
      "2026-12-21T04:45:00.000Z");
    const replies = await Promise.all([
      run(owner, "activities.log", answer),
      run(bot(), "activities.log", {...answer, requestId: "sent-one-reply2"}),
    ]);
    assert.equal(replies.filter((row) => row.alreadyRecorded).length, 1);
    assert.deepEqual((await rows("salesTasks", "sent-one"))
      .map((row) => row.status), ["completed", "completed"]);
    assert.equal((await rows("salesOpportunities", "sent-one"))[0].stage,
      "in_conversation");
  });

test("a reply needs an earlier message, wherever it was recorded",
  {skip: !enabled}, async () => {
    await host("sent-two");
    await assert.rejects(run(bot(), "activities.log", reply("sent-two",
      "sent-two-reply1", "2026-12-21T04:00:00.000Z")),
    code("no_earlier_message"));
    assert.deepEqual(await rows("salesActivities", "sent-two"), []);
    await run(bot(), "activities.log", sent("sent-two", "sent-two-log01",
      {occurredAt: "2026-12-18T04:00:00.000Z"}));
    const answered = await run(bot(), "activities.log", reply("sent-two",
      "sent-two-reply2", "2026-12-21T04:00:00.000Z"));
    assert.equal(answered.opportunityStage, "in_conversation");
    await assert.rejects(run(bot(), "activities.log", sent("sent-two",
      "sent-two-future", {occurredAt: "2026-12-22T04:00:00.000Z"})),
    code("date_in_future"));
  });

test("a backfilled message is marked and doesn't open a way around the limit",
  {skip: !enabled}, async () => {
    await host("sent-three");
    const before = await used();
    const past = await run(bot(), "activities.log", sent("sent-three",
      "sent-three-old1", {occurredAt: "2026-12-16T04:00:00.000Z"}));
    const activity = past.activity as Data;
    assert.deepEqual([activity.backfilled, activity.loggedByClientId,
      activity.newConversationDate, past.countsTowardDailyLimit],
    [true, "sent-bot", undefined, false]);
    assert.equal(await used(), before);
    // Claiming an old message doesn't make today's a free follow-up.
    const today = await run(bot(), "activities.log", sent("sent-three",
      "sent-three-new1"));
    assert.equal(today.countsTowardDailyLimit, true);
    assert.equal(await used() - before, 1);
    // Older messages arriving late open no follow-up of their own.
    const late = await run(bot(), "activities.log", sent("sent-three",
      "sent-three-old2", {occurredAt: "2026-12-15T04:00:00.000Z"}));
    assert.equal(late.followUpTaskId, null);
    assert.equal((await rows("salesTasks", "sent-three"))
      .filter((row) => row.status === "open").length, 1);
  });

test("logging past the limit is recorded, and the queue then hands out nothing",
  {skip: !enabled}, async () => {
    await host("sent-four");
    await run(bot(), "activities.log", sent("sent-four", "sent-four-log1"));
    assert.ok(await used() >= 2, "earlier tests spent the rest");
    await approvedMessage("sent-five");
    const next = await run(bot(), "outreach.next",
      {requestId: "sent-next-0001", limit: 5});
    assert.deepEqual([next.items, (next.held as Data[])
      .map((row) => row.reason)], [[], ["daily_cap_reached"]]);
    const status = await executeSalesRead(bot(), "outreach.status", {}, deps);
    assert.deepEqual((status.blockers as Data[]).map((row) =>
      [row.reason, row.count]), [["daily_cap_reached", 1]]);
    assert.equal((status.next as Data).reason, "waiting_held");
  });

test("older queue access logs only replies to its own messages",
  {skip: !enabled}, async () => {
    const old = bot({allHosts: undefined, queueWide: true,
      clientId: "old-bot", delegationId: "old-access",
      allowedActions: ["activities.log", "outreach.next",
        "outreach.confirm", "outreach.status"]});
    await assert.rejects(run(old, "activities.log",
      sent("sent-one", "old-log-00001")), code("wider_access_required"));
    await assert.rejects(run(old, "activities.log", reply("sent-one",
      "old-reply-0001", "2026-12-21T04:50:00.000Z")),
    code("not_your_message"));
    // Access to send, without Sales records, logs no other activity.
    await assert.rejects(run(bot({allowedActions: ["activities.log"]}),
      "activities.log", {organizerId: "sent-one", requestId: "send-note-001",
        type: "note", occurredAt: "2026-12-21T04:00:00.000Z", note: "Hm."}),
    code("records_access_required"));
  });

test("logging an old message again fills in its missing deal and follow-up",
  {skip: !enabled}, async () => {
    await host("sent-old");
    // As messages were stored before a log moved the deal.
    const old = sent("sent-old", "sent-old-log001",
      {occurredAt: "2026-12-19T04:00:00.000Z"});
    await run(owner, "activities.log", old);
    const [activity] = await rows("salesActivities", "sent-old");
    const bare = {...activity, opportunityId: null};
    delete (bare as Data).followUpTaskId;
    await db.doc(`salesActivities/${activity.activityId}`).set(bare);
    for (const name of ["salesOpportunities", "salesTasks"]) {
      for (const doc of (await db.collection(name)
        .where("organizerId", "==", "sent-old").get()).docs) {
        await doc.ref.delete();
      }
    }
    const before = await used();
    const filled = await run(bot(), "activities.log",
      {...old, requestId: "sent-old-log002"});
    assert.deepEqual([filled.alreadyRecorded, filled.opportunityStage,
      filled.countsTowardDailyLimit], [true, "contacted", false]);
    const again = await run(owner, "activities.log",
      {...old, requestId: "sent-old-log003"});
    assert.equal(again.alreadyRecorded, true);
    const counts = await Promise.all(["salesActivities", "salesOpportunities",
      "salesTasks"].map(async (name) =>
      (await rows(name, "sent-old")).length));
    assert.deepEqual(counts, [1, 1, 1]);
    const [stored] = await rows("salesActivities", "sent-old");
    assert.equal(stored.followUpTaskId,
      (await rows("salesTasks", "sent-old"))[0].taskId);
    assert.equal(await used(), before, "an old message isn't sent today");
  });
