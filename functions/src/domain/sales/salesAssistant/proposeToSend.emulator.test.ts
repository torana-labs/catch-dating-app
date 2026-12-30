/* eslint-disable max-len */
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import path from "node:path";
import {after, before, beforeEach, test} from "node:test";
import Ajv from "ajv";
import addFormats from "ajv-formats";
import {deleteApp, initializeApp, type App} from "firebase-admin/app";
import {FieldValue, type Firestore} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {salesErrorDetails} from "../errors";
import {executeSalesAction, type SalesServiceDeps} from "../service";
import type {SalesMutationAction, SalesPrincipal} from "../types";
import {listOutreachProposals, reviewOutreachProposal, type ProposalReviewDeps} from
  "../salesIntelligence/outreachProposals";
import {getEmulatorFirestore} from "../../../platform/testing/emulatorFirestore";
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
});
// Each test starts in its own minute, as the assistant's calls are counted.
let testsStarted = 0;
beforeEach(() => {
  clock = new Date(Date.parse("2026-12-21T05:00:00.000Z") + testsStarted++ * 120_000);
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
/** The words with the tracked link under them, as the Owner reads them. */
const LINK = /\n\n(https:\/\/[^/\s]+\/go\/([A-Za-z0-9]{12}))$/u;
const withoutLink = (value: unknown) => String(value).replace(LINK, "");
const linkIn = (value: unknown) => LINK.exec(String(value))?.[1] ?? null;
const waitingFor = async (organizerId: string) => ((await listOutreachProposals(review(), owner, {})).proposals as Data[])
  .find((row) => row.organizerId === organizerId);
let decisions = 0;
const decide = (card: Data, more: Data) => reviewOutreachProposal(review(), owner, {requestId: `one-decision-${++decisions}`,
  proposalId: card.proposalId, expectedContentHash: card.contentHash, ...more});
const approve = (card: Data) => decide(card, {decision: "approve", recipient: card.recipient});
const rows = async (collection: string, organizerId: string) =>
  (await db.collection(collection).where("organizerId", "==", organizerId).get()).docs.map((doc) => doc.data());
const sentLinks = async (organizerId: string) =>
  (await db.collection("trackedLinks").where("subject.id", "==", organizerId).get()).docs.map((doc) => doc.data());
const codes = (answer: Data) => (answer.problems as Data[]).map((row) => row.code);
const refusal = (expected: string) => (error: unknown) => {
  assert.equal(salesErrorDetails(error as HttpsError)?.code, expected, String(error));
  return true;
};
function fitsContract(name: string, answer: unknown): void {
  const ajv = addFormats(new Ajv({allErrors: true, strict: false}));
  const validate = ajv.compile(JSON.parse(readFileSync(path.resolve(__dirname, `../../../../../contracts/${name}.schema.json`), "utf8")));
  assert.equal(validate(answer), true, `${name}: ${ajv.errorsText(validate.errors)}`);
}

test("one call and one approval take a new host to a sent message and its reply", {skip: !enabled}, async () => {
  await host("one-walks");
  const sent = proposal("one-walks", "one-propose-01");
  const answer = await bot.tool("outreach_propose", sent);
  assert.deepEqual([answer.status, withoutLink(answer.text)], ["waiting", WORDS]);
  const link = linkIn(answer.text);
  assert.ok(link, "the assistant and the Owner read the link too");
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
    ["one.walks", true, `${WORDS}\n\n${link}`, [], 1]);
  assert.deepEqual(await sentLinks("one-walks"), [], "no link works before the Owner approves");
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
  assert.deepEqual([item.text, item.approvedText, item.instagramHandle], [card.text, WORDS, "one.walks"],
    "one approval sends exactly what the Owner read");
  assert.deepEqual((await sentLinks("one-walks")).map((row) => [row.token, row.messageKey]),
    [[link.slice(-12), item.draftId]]);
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
    assert.equal((await sentLinks(organizerId)).length, 1, step);
  }
});

test("a decision sent again because its answer was lost gets the same answer", {skip: !enabled}, async () => {
  await host("twice-one");
  await bot.tool("outreach_propose", proposal("twice-one", "twice-propose-1"));
  const card = await waitingFor("twice-one") as Data;
  const words = {decision: "edit", observation: "Your monthly walks fill up."};
  assert.deepEqual(await decide(card, words), await decide(card, words));
  const edited = await waitingFor("twice-one") as Data;
  assert.deepEqual(await approve(edited), await approve(edited));
  assert.equal((await rows("salesOutreachQueue", "twice-one")).length, 1, "it is queued once");
  await assert.rejects(decide(edited, {decision: "reject", reason: "No."}), /already decided/u);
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
  assert.equal(linkIn(edited.text), linkIn(card.text), "new words keep their link");
  await decide(edited, {decision: "reject", reason: "Name their next walk."});
  const outcomes = (await bot.tool("drafting_drafts", {organizerId: "edit-one"})).proposals as Data[];
  assert.deepEqual(outcomes.map((row) => [row.status, row.reason]).sort(),
    [["rejected", "Name their next walk."], ["replaced", null]]);
  assert.deepEqual(await rows("salesEvidence", "edit-one"), [], "a message sent back leaves no accepted evidence");
});

test("a message that can't go out yet says everything it needs and saves nothing", {skip: !enabled}, async () => {
  await host("needs-one");
  await host("needs-taken", {instagramHandle: "taken.example"});
  const weak = proposal("needs-one", "needs-propose1", {instagram: "@taken.example"});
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
    originalCells: [{column: "Instagram", value: "@batch.example"}, {column: "Phone", value: "+919876543210"}]});
  const {hosts} = await bot.tool("hosts_get", {organizerIds: ["batch-one", "no-such-host"]}) as {hosts: Data[]};
  assert.deepEqual(hosts[0].imported, {summary: "Runs quiz nights.", score: {fit: 8}, instagramHandle: "batch.example", website: null,
    importedAt: "2026-12-20T00:00:00.000Z"});
  assert.equal(JSON.stringify(hosts).includes("9876543210"), false);
  assert.ok(hosts[1].error);
});

test("a fit policy that was saved but isn't active stops a message before anything is accepted", {skip: !enabled}, async () => {
  await host("paused-one");
  const policy = db.doc("salesIntelligencePolicies/current");
  await policy.set({classification: "sales_private", status: "draft"});
  try {
    assert.deepEqual(codes(await bot.tool("outreach_propose", proposal("paused-one", "paused-propose1"))), ["fit_policy_not_active"]);
  } finally {
    await policy.delete();
  }
});

test("the status says what evidence must show, and a refusal names the part that is missing", {skip: !enabled}, async () => {
  const status = await bot.tool("outreach_status");
  const [need] = (status.evidenceRules as {needs: Data[]}).needs;
  assert.deepEqual([need.claimKey, need.maxAgeDays, need.sourceTypes], ["recurrence", 30, ["public_web"]]);
  assert.match(String(need.inWords), /^1 recurrence item, sourceType public_web, confidence high, observedAt in the last 30 days/u);
  assert.equal((status.server as Data).version, "local");
  assert.ok(((status.connection as Data).actions as string[]).includes("outreach.propose"));
  assert.deepEqual(status.foundingPlaces, []);

  await host("rules-one");
  const why = async (requestId: string, change: Data) => {
    const sent = proposal("rules-one", requestId);
    const answer = await bot.tool("outreach_propose", {...sent, evidence: [{...sent.evidence[0], ...change}]});
    assert.deepEqual(codes(answer), ["not_enough_evidence"], requestId);
    return String((answer.problems as Data[])[0].message);
  };
  assert.match(await why("rules-kind-01", {claimKey: "operation", signalId: "example-signal"}), /there is no current recurrence evidence/u);
  assert.match(await why("rules-sure-01", {confidence: "low"}), /isn't confident enough/u);
  assert.match(await why("rules-old-001", {observedAt: "2026-11-01T10:00:00.000Z"}), /too old/u);
});

test("a wrong saved handle is replaced only when it is named, and only by the Owner's approval", {skip: !enabled}, async () => {
  await host("fix-one", {instagramHandle: "gmail.com"});
  const plain = await bot.tool("outreach_propose", proposal("fix-one", "fix-propose-1"));
  assert.deepEqual(codes(plain), ["handle_differs"]);
  assert.match(String((plain.problems as Data[])[0].message), /on record is gmail\.com, not fix\.one/u);
  assert.deepEqual(codes(await bot.tool("outreach_propose",
    proposal("fix-one", "fix-propose-2", {correctsInstagram: "another.example"}))), ["handle_differs"]);
  assert.equal(await bot.refused("outreach_propose", proposal("fix-one", "fix-propose-3",
    {instagram: undefined, correctsInstagram: "gmail.com"})), "correction_needs_handle");

  await bot.tool("outreach_propose", proposal("fix-one", "fix-propose-4", {correctsInstagram: "gmail.com"}));
  const saved = async () => (await db.doc("organizers/fix-one").get()).data()?.instagramHandle;
  assert.equal(await saved(), "gmail.com", "nothing changes before the Owner decides");
  const list = await listOutreachProposals(review(), owner, {});
  fitsContract("callable_responses/admin_sales_outreach_proposal_list_response", list);
  fitsContract("firestore/sales_outreach_proposals", (await rows("salesOutreachProposals", "fix-one"))[0]);
  const card = await waitingFor("fix-one") as Data;
  assert.deepEqual([card.recipient, card.replacesHandle, card.addsHandle], ["fix.one", "gmail.com", false]);
  // The handle is saved before a later step fails; repeating still finishes.
  breaks = "contacts.setContactability";
  await assert.rejects(approve(card), /Synthetic outage/u);
  assert.equal(await saved(), "fix.one");
  assert.equal((await approve(await waitingFor("fix-one") as Data)).status, "approved");

  await host("fix-claimed", {instagramHandle: "wrong.example", claim: {state: "claimed"}});
  assert.ok(codes(await bot.tool("outreach_propose", proposal("fix-claimed", "fix-propose-5",
    {correctsInstagram: "wrong.example"}))).includes("host_is_claimed"));
});

test("a correction is checked against the do-not-contact list under both handles", {skip: !enabled}, async () => {
  await host("both-one", {instagramHandle: "refused.example"});
  await bot.tool("outreach_propose", proposal("both-one", "both-propose1", {correctsInstagram: "refused.example"}));
  const asked: unknown[] = [];
  const list = await listOutreachProposals({...review(), suppression: async (_reader, _db, {instagramHandle}) => {
    asked.push(instagramHandle);
    return {state: instagramHandle === "refused.example" ? "suppressed" : "clear"} as Awaited<ReturnType<typeof clear>>;
  }}, owner, {});
  assert.ok(asked.includes("refused.example") && asked.includes("both.one"));
  const card = (list.proposals as Data[]).find((row) => row.organizerId === "both-one") as Data;
  assert.equal((card.problems as unknown[]).length, 1);
});

test("a template fills in the host's city, and an opening line that repeats it is pointed out", {skip: !enabled}, async () => {
  const save = (expectedRevision: number, requestId: string, capability: string) =>
    person("outreach.templates.save", {requestId, expectedRevision, templates: [
      {templateId: "example-capability", kind: "capability", text: capability, offer: null},
      {templateId: "example-cta", kind: "cta", text: "Example question?", offer: null}]});
  await assert.rejects(save(1, "city-templates0", "Hello {name}."), /can only fill in \{city\}/u);
  await save(1, "city-templates1", "We help people who run regular night walks in {city}.");
  try {
    await host("city-one");
    await host("city-none", {cityName: null});
    assert.deepEqual(codes(await bot.tool("outreach_propose", proposal("city-none", "city-propose1"))), ["template_needs_city"]);
    const sent = proposal("city-one", "city-propose2");
    const answer = await bot.tool("outreach_propose", {...sent, message: {...sent.message,
      observation: "You are people who run regular night walks."}});
    assert.equal(answer.status, "waiting");
    assert.deepEqual((answer.warnings as Data[]).map((row) => row.code), ["repeats_template"]);
    const words = "You are people who run regular night walks.\n\nWe help people who run regular night walks in Mumbai.\n\nExample question?";
    assert.equal(withoutLink(answer.text), words);
    await approve(await waitingFor("city-one") as Data);
    const {items} = await bot.tool("outreach_next", {requestId: "city-next-001", limit: 9}) as {items: Data[]};
    assert.equal(items.find((item) => item.organizerId === "city-one")?.approvedText, words);
  } finally {
    await save(2, "city-templates2", "Example capability line.");
  }
});

test("a person's no at one host stops messages to them at every host", {skip: !enabled}, async () => {
  await host("no-first");
  await host("no-second");
  const added = await person("contacts.upsert", {organizerId: "no-first", requestId: "no-person-001", expectedRevision: 0,
    contact: {displayName: "Example Person"}, relationship: {role: "Founder", decisionInfluence: "unknown", primary: true,
      endpoints: [{kind: "instagram", value: "no.second", verificationStatus: "unverified"}]}});
  const {contactId, revision} = added.relationship as {contactId: string; revision: number};
  await person("contacts.setContactability", {organizerId: "no-first", contactId, requestId: "no-suppress-1",
    expectedRevision: revision, status: "suppressed", reason: "They asked."});
  const [stored] = await rows("salesContactRelationships", "no-first");
  assert.deepEqual(stored.doNotContactKeys, [`contact:${contactId}`, "instagram:no.second"]);
  fitsContract("firestore/sales_contact_relationships", stored);
  assert.equal(JSON.stringify(await bot.tool("contacts_list", {organizerId: "no-first"})).includes("no.second"), false);
  assert.deepEqual(codes(await bot.tool("outreach_propose", proposal("no-second", "no-propose-01"))), ["person_do_not_contact"]);
  await person("contacts.setContactability", {organizerId: "no-first", contactId, requestId: "no-release-01",
    expectedRevision: revision + 1, status: "unknown", reason: "Recorded by mistake."});
  assert.equal((await bot.tool("outreach_propose", proposal("no-second", "no-propose-02"))).status, "waiting");
});

test("two records of one organizer: an assistant flags, an employee merges, and nobody is written to twice", {skip: !enabled}, async () => {
  await host("dup-old");
  await host("dup-new");
  const account = async (organizerId: string) => (await db.doc(`organizerSalesAccounts/${organizerId}`).get()).data() as Data;
  const settle = async (organizerId: string, otherOrganizerId: string, decision: string, requestId: string) => ({organizerId,
    otherOrganizerId, decision, requestId, expectedRevision: (await account(organizerId)).revision, reason: "Same walks, same founder."});
  assert.equal(await bot.refused("hosts_settleDuplicate", await settle("dup-old", "dup-new", "merge", "dup-agent-001")), "employee_decides");
  await bot.tool("hosts_settleDuplicate", await settle("dup-old", "dup-new", "flag", "dup-agent-002"));
  assert.equal(((await bot.tool("hosts_get", {organizerId: "dup-old"})).duplicate as {mayRepeat: Data}).mayRepeat.organizerId, "dup-new");
  await person("hosts.settleDuplicate", await settle("dup-old", "dup-new", "different", "dup-differs-1"));
  assert.equal((await account("dup-old")).duplicateReviewRequired, false);

  await bot.tool("activities_log", {organizerId: "dup-old", requestId: "dup-sent-0001", type: "outreach_sent_manual",
    channel: "instagram_dm", attestation: "sent_elsewhere_by_actor", occurredAt: "2026-12-18T05:00:00.000Z", note: "Hello."});
  await assert.rejects(person("hosts.settleDuplicate", await settle("dup-old", "dup-new", "merge", "dup-merge-001")),
    refusal("duplicate_has_open_work"));
  await db.recursiveDelete(db.collection("salesTasks"));
  await db.recursiveDelete(db.collection("salesOpportunities"));
  await db.doc("organizerSalesAccounts/dup-old").update({suppressionStatus: "held"});
  await person("hosts.settleDuplicate", await settle("dup-old", "dup-new", "merge", "dup-merge-002"));
  const [old, kept] = [await account("dup-old"), await account("dup-new")];
  fitsContract("firestore/organizer_sales_accounts", old);
  fitsContract("firestore/organizer_sales_accounts", kept);
  assert.deepEqual([old.researchStatus, old.mergedIntoOrganizerId, kept.mergedOrganizerIds, kept.suppressionStatus],
    ["archived", "dup-new", ["dup-old"], "held"], "the stricter contact status is kept");
  assert.ok(codes(await bot.tool("outreach_propose", proposal("dup-new", "dup-propose-1"))).includes("already_contacted"));

  await person("hosts.settleDuplicate", await settle("dup-old", "dup-new", "undo", "dup-undo-0001"));
  assert.deepEqual([(await account("dup-old")).mergedIntoOrganizerId, (await account("dup-new")).mergedOrganizerIds], [null, []]);
  assert.equal(codes(await bot.tool("outreach_propose", proposal("dup-new", "dup-propose-2"))).includes("already_contacted"), false);
});

test("a message prepared before links were on goes out as it was read, without one", {skip: !enabled}, async () => {
  await host("old-one");
  await bot.tool("outreach_propose", proposal("old-one", "old-propose-01"));
  const {proposalId} = await waitingFor("old-one") as Data;
  await db.doc(`salesOutreachProposals/${proposalId}`).update({linkToken: FieldValue.delete()});
  const card = await waitingFor("old-one") as Data;
  assert.equal(card.text, WORDS);
  assert.equal((await approve(card)).status, "approved");
  assert.deepEqual((await rows("salesOutreachQueue", "old-one")).map((row) => row.trackedLink ?? null), [null]);
  assert.deepEqual(await sentLinks("old-one"), []);
});

test("an approval repeated after its draft went stale moves the same link to the new draft", {skip: !enabled}, async () => {
  await host("move-one");
  await bot.tool("outreach_propose", proposal("move-one", "move-propose-1"));
  const card = await waitingFor("move-one") as Data;
  await approve(card);
  const [first] = await rows("salesOutreachDrafts", "move-one");
  const stopped = async (status: string) => {
    await db.doc(`salesOutreachProposals/${card.proposalId}`).update({status: "approving", draftId: null, reviewedAt: null});
    await db.doc(`salesOutreachDrafts/${first.draftId}`).update({status});
    await db.doc("organizerSalesAccounts/move-one").update({revision: FieldValue.increment(1)});
  };
  // Approved already: the same words must not be queued a second time.
  await stopped("approved");
  await assert.rejects(approve(card), refusal("already_queued"));
  assert.equal((await rows("salesOutreachQueue", "move-one")).length, 1);
  // Stopped before that: the new draft takes the link, and only it has one.
  await db.doc(`salesOutreachQueue/${first.draftId}`).delete();
  // A stop there leaves no receipt of the draft's own approval either.
  const reviews = await db.collection("salesIntelligenceReceipts").where("action", "==", "draft.review").get();
  await Promise.all(reviews.docs.filter((doc) => doc.data().result.draftId === first.draftId).flatMap((doc) =>
    [doc.ref.delete(), db.doc(`adminAuditLogs/sales_intelligence_${doc.id}`).delete()]));
  await stopped("pending_review");
  assert.equal((await approve(card)).status, "approved");
  const [queued, ...others] = await rows("salesOutreachQueue", "move-one");
  assert.deepEqual([others, queued.draftId === first.draftId, queued.trackedLink.url], [[], false, linkIn(card.text)]);
  assert.deepEqual((await sentLinks("move-one")).map((row) => row.messageKey), [queued.draftId]);
});
