/* eslint-disable max-len */
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import path from "node:path";
import {after, before, beforeEach, test} from "node:test";
import Ajv from "ajv";
import addFormats from "ajv-formats";
import {deleteApp, initializeApp, type App} from "firebase-admin/app";
import type {Firestore} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {salesErrorDetails} from "../admin/sales/errors";
import {executeSalesAction, type SalesServiceDeps} from "../admin/sales/service";
import type {SalesMutationAction, SalesPrincipal} from "../admin/sales/types";
import {listOutreachProposals, reviewOutreachProposal, type ProposalReviewDeps} from
  "../admin/salesIntelligence/outreachProposals";
import {parsePolicy} from "../admin/salesIntelligence/model";
import {saveIntelligencePolicy} from "../admin/salesIntelligence/service";
import {getEmulatorFirestore} from "../shared/testing/emulatorFirestore";
import {assistant, connect, type TestDoor} from "./assistantDoorTestSupport";

// A first message through the MCP door with one decision by the Owner: one
// call prepares the evidence, the person, the handle and the words; one
// approval runs every check behind it; then the message is taken, reported and
// answered. No private fit policy is saved, as in a new workspace. Synthetic.

type Data = Record<string, unknown>;
const enabled = Boolean(process.env.FIRESTORE_EMULATOR_HOST);
const owner: SalesPrincipal = {uid: "one-owner", roles: ["adminOwner"]};
const clear = async () => ({state: "clear" as const});
let app: App;
let db: Firestore;
let clock: Date;
let bot: ReturnType<typeof assistant>;
/** Fails the next Sales step that has this name, as an outage would. */
let breaks: SalesMutationAction | null = null;

const door: TestDoor = {get db() {
  return db;
}, now: () => clock, ownerUid: owner.uid};
const service = (): SalesServiceDeps => ({firestore: () => db, now: () => clock, outreachSuppression: clear});
const person = async (action: SalesMutationAction, payload: Data) =>
  await executeSalesAction(owner, action, payload, service()) as Data;
const review = (): ProposalReviewDeps => ({db, now: () => clock, authorize: async () => undefined, suppression: clear,
  act: (action, payload) => {
    if (action === breaks) {
      breaks = null;
      throw new HttpsError("unavailable", "Synthetic outage.");
    }
    return person(action, payload);
  },
  saveHandle: async (organizerId, instagramHandle) => {
    await db.doc(`organizers/${organizerId}`).update({instagramHandle});
  }});

before(async () => {
  if (!enabled) return;
  app = initializeApp({projectId: "demo-catch-sales-one-decision"}, "sales-one-decision");
  db = getEmulatorFirestore(app);
  clock = new Date("2026-12-21T05:00:00.000Z");
  await person("outreach.policy.save", {requestId: "one-policy-001", expectedRevision: 0,
    policy: {timeZone: "Asia/Kolkata", rampStartsOn: "2026-12-14", startingDailyCap: 9, weeklyIncrease: 0,
      maximumDailyCap: 9, followUpDays: 3}});
  await person("qualification.policy.save", {requestId: "one-qualify-01", expectedRevision: 0,
    policy: {policyId: "one-synthetic", version: "v1", rules: [{ruleId: "activity", claimKey: "recurrence",
      sourceTypes: ["public_web"], confidence: ["high"], minimumCount: 1, distinctSignalIds: false,
      distinctSourceRoots: false, maxAgeDays: 30}]}});
  await person("outreach.templates.save", {requestId: "one-templates1", expectedRevision: 0, templates: [
    {templateId: "example-capability", kind: "capability", text: "Example capability line.", offer: null},
    {templateId: "example-cta", kind: "cta", text: "Example question?", offer: null}]});
  bot = assistant(door, await connect(door, {permissions: ["send", "draft", "records"]}));
  // TEMP-ACCESS until access.ts lists outreach.propose
  for (const doc of (await db.collection("assistantDelegations").get()).docs) {
    await doc.ref.update({allowedActions: [...doc.data().allowedActions, "outreach.propose"]});
  }
  // TEMP-POLICY until drafting runs without a fit policy
  await saveIntelligencePolicy({db, now: () => clock, authorize: async () => undefined}, owner, {requestId: "one-temp-0001", expectedRevision: 0,
    policy: parsePolicy({policyId: "temp", version: "v1", status: "active", promptVersion: "p1", playbookVersion: "b1",
      priorityBands: {high: 80, medium: 50}, factors: ["a", "b", "c", "d", "e", "f", "g"].map((id, index) => ({id,
        weight: index === 6 ? 16 : 14, claimKeys: ["recurrence"], maxAgeDays: 30}))})});
});
beforeEach(() => {
  clock = new Date("2026-12-21T05:00:00.000Z");
  breaks = null;
});
after(async () => {
  if (app) await deleteApp(app);
});

/** A host an import made: a name and a city, with no handle. */
async function host(organizerId: string, more: Data = {}) {
  await db.doc(`organizers/${organizerId}`).set({name: `Synthetic ${organizerId}`, cityName: "Mumbai", ...more});
  await person("hosts.create", {organizerId, requestId: `create-${organizerId}`});
}
const proposal = (organizerId: string, requestId: string, more: Data = {}) => ({organizerId, requestId,
  instagram: `https://instagram.com/${organizerId.replace("-", ".")}/`, person: {name: "Example Person", role: "Founder"},
  evidence: [{claimKey: "recurrence", sourceType: "public_web", sourceRef: "https://example.com/walks",
    observedAt: "2026-12-20T10:00:00.000Z", confidence: "high", excerpt: "First Friday of each month."}],
  message: {observation: "You run a night walk every month.", evidenceIndexes: [0],
    capabilityTemplateId: "example-capability", ctaTemplateId: "example-cta"}, ...more});
const WORDS = "You run a night walk every month.\n\nExample capability line.\n\nExample question?";
const waitingFor = async (organizerId: string) => ((await listOutreachProposals(review(), owner, {})).proposals as Data[])
  .find((row) => row.organizerId === organizerId);
let decisions = 0;
const decide = (card: Data, more: Data) => reviewOutreachProposal(review(), owner, {requestId: `one-decision-${++decisions}`,
  proposalId: card.proposalId, expectedContentHash: card.contentHash, ...more});
const approve = (card: Data) => decide(card, {decision: "approve", recipient: card.recipient});
const rows = async (collection: string, organizerId: string) =>
  (await db.collection(collection).where("organizerId", "==", organizerId).get()).docs.map((doc) => doc.data());
const codes = (answer: Data) => (answer.problems as Data[]).map((row) => row.code);
const refusal = (expected: string) => (error: unknown) => {
  assert.equal(salesErrorDetails(error as HttpsError)?.code, expected, String(error));
  return true;
};
function fitsContract(name: string, answer: unknown): void {
  const ajv = addFormats(new Ajv({allErrors: true, strict: false}));
  const validate = ajv.compile(JSON.parse(readFileSync(path.resolve(__dirname, `../../../contracts/${name}.schema.json`), "utf8")));
  assert.equal(validate(answer), true, `${name}: ${ajv.errorsText(validate.errors)}`);
}

test("one call and one approval take a new host to a sent message and its reply", {skip: !enabled}, async () => {
  await host("one-walks");
  const sent = proposal("one-walks", "one-propose-01");
  const answer = await bot.tool("outreach_propose", sent);
  assert.deepEqual([answer.status, answer.text], ["waiting", WORDS]);
  assert.deepEqual(await bot.tool("outreach_propose", sent), answer, "a retry changes nothing");
  assert.equal(((await bot.tool("outreach_status")).next as Data).reason, "awaiting_approval");
  assert.deepEqual((await bot.tool("outreach_next", {requestId: "one-next-early", limit: 5})).items, []);
  for (const collection of ["salesEvidence", "salesContactRelationships", "salesOutreachDrafts"]) {
    assert.deepEqual(await rows(collection, "one-walks"), [], `${collection} waits for the Owner`);
  }

  const list = await listOutreachProposals(review(), owner, {});
  fitsContract("callable_responses/admin_sales_outreach_proposal_list_response", list);
  const card = await waitingFor("one-walks") as Data;
  assert.deepEqual([card.recipient, card.addsHandle, card.text, card.problems, (card.evidence as Data[]).length],
    ["one.walks", true, WORDS, [], 1]);
  const [stored] = await rows("salesOutreachProposals", "one-walks");
  fitsContract("firestore/sales_outreach_proposals", stored);
  await assert.rejects(decide(card, {decision: "approve", recipient: "someone.else"}), refusal("recipient_changed"));
  await assert.rejects(decide({...card, contentHash: "0".repeat(64)}, {decision: "approve", recipient: card.recipient}),
    /changed since you opened it/u);
  await assert.rejects(reviewOutreachProposal(review(), {...owner, clientId: "a-client"}, {requestId: "one-by-client",
    proposalId: card.proposalId, expectedContentHash: card.contentHash, decision: "approve", recipient: card.recipient}), /employee/u);

  const approved = await approve(card);
  fitsContract("callable_responses/admin_sales_outreach_proposal_review_response", approved);
  assert.equal(approved.status, "approved");
  assert.equal(await waitingFor("one-walks"), undefined);
  assert.equal((await db.doc("organizers/one-walks").get()).data()?.instagramHandle, "one.walks");
  const outcome = ((await bot.tool("drafting_drafts", {organizerId: "one-walks"})).proposals as Data[])[0];
  assert.deepEqual([outcome.status, outcome.text], ["approved", null], "approved words leave only through the queue");
  const catalog = await bot.tool("drafting_catalog", {organizerId: "one-walks"});
  assert.deepEqual((catalog.evidence as Data[]).map((row) => [row.claimKey, row.current, typeof row.evidenceId]),
    [["recurrence", true, "string"]], "later wording can name this evidence");

  const [item] = (await bot.tool("outreach_next", {requestId: "one-next-0001", limit: 5})).items as Data[];
  assert.deepEqual([item.text, item.instagramHandle], [WORDS, "one.walks"]);
  const done = await bot.tool("outreach_confirm", {requestId: "one-confirm-1", organizerId: "one-walks",
    draftId: item.draftId, outcome: "sent", occurredAt: "2026-12-21T05:00:00.000Z"});
  assert.equal((done.message as Data).opportunityStage, "contacted");
  clock = new Date("2026-12-21T05:50:00.000Z");
  const reply = await bot.tool("activities_log", {organizerId: "one-walks", requestId: "one-reply-001", type: "reply",
    occurredAt: "2026-12-21T05:30:00.000Z", note: "They'd like a demo."});
  assert.equal(reply.opportunityStage, "in_conversation");
  assert.deepEqual(codes(await bot.tool("outreach_propose", proposal("one-walks", "one-propose-02"))), ["already_contacted"]);
});

test("an approval that stops at any step finishes when it is repeated, and doubles nothing", {skip: !enabled}, async () => {
  const steps: SalesMutationAction[] = ["evidence.add", "contacts.upsert", "contacts.setContactability", "hosts.update", "opportunities.upsert"];
  for (const [index, step] of steps.entries()) {
    const organizerId = `stop-${index}`;
    await host(organizerId);
    await bot.tool("outreach_propose", proposal(organizerId, `stop-propose-${index}`));
    const card = await waitingFor(organizerId) as Data;
    breaks = step;
    await assert.rejects(approve(card), /Synthetic outage/u, step);
    const again = await waitingFor(organizerId) as Data;
    assert.deepEqual([again.started, again.problems], [true, []], step);
    assert.deepEqual(codes(await bot.tool("outreach_propose", proposal(organizerId, `stop-again-${index}`))), ["being_approved"]);
    assert.equal((await approve(again)).status, "approved", step);
    const counts = await Promise.all(["salesEvidence", "salesContactRelationships", "salesOpportunities", "salesOutreachDrafts",
      "salesOutreachQueue"].map(async (name) => (await rows(name, organizerId)).length));
    assert.deepEqual(counts, [2, 1, 1, 1, 1], step);
  }
});

test("an approval whose last write was lost can only be finished, not sent back", {skip: !enabled}, async () => {
  await host("late-one");
  await bot.tool("outreach_propose", proposal("late-one", "late-propose-1"));
  const card = await waitingFor("late-one") as Data;
  await approve(card);
  await db.doc(`salesOutreachProposals/${card.proposalId}`).update({status: "approving", draftId: null, reviewedAt: null});
  await assert.rejects(decide(card, {decision: "reject", reason: "No."}), refusal("already_queued"));
  assert.equal((await approve(card)).status, "approved");
  assert.equal((await rows("salesOutreachQueue", "late-one")).length, 1);
});

test("the Owner can reword the opening line or send it back, and a new call replaces the old one", {skip: !enabled}, async () => {
  await host("edit-one");
  await bot.tool("outreach_propose", proposal("edit-one", "edit-propose-1"));
  const first = await waitingFor("edit-one") as Data;
  const second = proposal("edit-one", "edit-propose-2");
  await bot.tool("outreach_propose", {...second, message: {...second.message, observation: "Your walks fill up."}});
  await assert.rejects(approve(first), /already decided or replaced/u);
  const card = await waitingFor("edit-one") as Data;
  assert.equal((await decide(card, {decision: "edit", observation: "Your monthly walks fill up."})).status, "pending");
  await assert.rejects(approve(card), /changed since you opened it/u);
  const edited = await waitingFor("edit-one") as Data;
  assert.ok(String(edited.text).startsWith("Your monthly walks fill up.\n\n"));
  await decide(edited, {decision: "reject", reason: "Name their next walk."});
  const outcomes = (await bot.tool("drafting_drafts", {organizerId: "edit-one"})).proposals as Data[];
  assert.deepEqual(outcomes.map((row) => [row.status, row.reason]).sort(),
    [["rejected", "Name their next walk."], ["replaced", null]]);
  assert.deepEqual(await rows("salesEvidence", "edit-one"), [], "a message sent back leaves no accepted evidence");
});

test("a message that can't go out yet says everything it needs and saves nothing", {skip: !enabled}, async () => {
  await host("needs-one");
  await host("needs-taken", {instagramHandle: "taken.handle"});
  const weak = proposal("needs-one", "needs-propose1", {instagram: "@taken.handle"});
  weak.evidence[0].confidence = "medium";
  const answer = await bot.tool("outreach_propose", weak);
  assert.equal(answer.status, "not_ready");
  assert.deepEqual(codes(answer).sort(), ["handle_in_use", "not_enough_evidence"]);
  assert.ok((answer.problems as Data[]).every((row) => row.remedy));
  assert.deepEqual(await rows("salesOutreachProposals", "needs-one"), []);
  const noHandle = {...proposal("needs-one", "needs-propose2"), instagram: undefined};
  assert.deepEqual(codes(await bot.tool("outreach_propose", noHandle)), ["no_public_handle"]);
  const wrongTemplate = proposal("needs-one", "needs-propose3");
  assert.deepEqual(codes(await bot.tool("outreach_propose", {...wrongTemplate,
    message: {...wrongTemplate.message, ctaTemplateId: "not-a-template"}})), ["template_not_found"]);
  await person("accounts.setSuppression", {organizerId: "needs-taken", requestId: "needs-hold-001", expectedRevision: 1,
    status: "suppressed", reason: "They asked."});
  const held = {...proposal("needs-taken", "needs-propose4"), instagram: undefined};
  assert.ok(codes(await bot.tool("outreach_propose", held)).includes("do_not_contact"));
});

test("a host changed after it was proposed is checked again at approval", {skip: !enabled}, async () => {
  await host("later-one");
  await bot.tool("outreach_propose", proposal("later-one", "later-propose1"));
  const card = await waitingFor("later-one") as Data;
  clock = new Date("2027-01-25T05:00:00.000Z");
  const stale = await waitingFor("later-one") as Data;
  assert.equal((stale.problems as string[]).length > 0, true);
  await assert.rejects(approve(card), refusal("not_enough_evidence"));
  assert.deepEqual(await rows("salesOutreachQueue", "later-one"), []);
});

test("several hosts are read at once, each with what its import said", {skip: !enabled}, async () => {
  await host("batch-one");
  await db.doc("salesImportRows/batch-row").set({classification: "sales_private", organizerId: "batch-one",
    importedAt: "2026-12-20T00:00:00.000Z", originalSummary: "Runs quiz nights.", originalScore: {fit: 8},
    originalCells: [{column: "Instagram", value: "@batch.one"}, {column: "Phone", value: "+919876543210"}]});
  const {hosts} = await bot.tool("hosts_get", {organizerIds: ["batch-one", "no-such-host"]}) as {hosts: Data[]};
  assert.deepEqual(hosts[0].imported, {summary: "Runs quiz nights.", score: {fit: 8}, instagramHandle: "batch.one", website: null,
    importedAt: "2026-12-20T00:00:00.000Z"});
  assert.equal(JSON.stringify(hosts).includes("9876543210"), false);
  assert.ok(hosts[1].error);
});
