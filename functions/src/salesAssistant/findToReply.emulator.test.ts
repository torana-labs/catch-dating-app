/* eslint-disable max-len */
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import path from "node:path";
import {after, before, test} from "node:test";
import Ajv from "ajv";
import addFormats from "ajv-formats";
import {deleteApp, initializeApp, type App} from "firebase-admin/app";
import type {Firestore} from "firebase-admin/firestore";
import {executeSalesAction, type SalesServiceDeps} from
  "../admin/sales/service";
import type {SalesMutationAction, SalesPrincipal} from "../admin/sales/types";
import {parsePolicy} from "../admin/salesIntelligence/model";
import {listOutreachDrafts, reviewIntelligenceClause, reviewOutreachDraft,
  saveIntelligencePolicy, type IntelligenceDeps} from
  "../admin/salesIntelligence/service";
import {getEmulatorFirestore} from "../shared/testing/emulatorFirestore";
import {assistant, connect, oauthDeps, type TestDoor} from
  "./assistantDoorTestSupport";
import {changeAssistantAccess} from "./connections";

// One assistant's whole job through the MCP door, on real Firestore
// transactions: find an organizer, add it, research it, draft, wait for a
// person, take the approved message, report it, and log the reply. The Owner
// never names an organizer. Everything here is synthetic.

type Data = Record<string, unknown>;
const enabled = Boolean(process.env.FIRESTORE_EMULATOR_HOST);
const owner: SalesPrincipal = {uid: "run-owner", roles: ["adminOwner"]};
const clear = async () => ({state: "clear" as const});
let app: App;
let db: Firestore;
let clock = new Date("2026-12-21T05:00:00.000Z");

before(() => {
  if (!enabled) return;
  app = initializeApp({projectId: "demo-catch-sales-assistant-run"},
    "sales-assistant-run");
  db = getEmulatorFirestore(app);
});
after(async () => {
  if (app) await deleteApp(app);
});

const door: TestDoor = {get db() {
  return db;
}, now: () => clock, ownerUid: owner.uid};
const service = (): SalesServiceDeps => ({firestore: () => db,
  now: () => clock, outreachSuppression: clear});
const person = async (action: SalesMutationAction, payload: Data) =>
  await executeSalesAction(owner, action, payload, service()) as Data;
const intelligence = (): IntelligenceDeps => ({db, now: () => clock,
  authorize: async () => undefined});

/** The Owner's settings: limits, qualification rules and approved wording. */
async function ownerSettings() {
  await person("outreach.policy.save", {requestId: "run-policy-001",
    expectedRevision: 0, policy: {timeZone: "Asia/Kolkata",
      rampStartsOn: "2026-12-14", startingDailyCap: 1, weeklyIncrease: 0,
      maximumDailyCap: 1, followUpDays: 3}});
  await person("qualification.policy.save", {requestId: "run-qualify-001",
    expectedRevision: 0, policy: {policyId: "run-synthetic", version: "v1",
      rules: [{ruleId: "activity", claimKey: "recurrence",
        sourceTypes: ["public_web"], confidence: ["high"], minimumCount: 1,
        distinctSignalIds: false, distinctSourceRoots: false,
        maxAgeDays: 30}]}});
  await person("outreach.templates.save", {requestId: "run-templates-1",
    expectedRevision: 0, templates: [
      {templateId: "example-capability", kind: "capability",
        text: "Example capability line.", offer: null},
      {templateId: "example-cta", kind: "cta", text: "Example question?",
        offer: null}]});
  await saveIntelligencePolicy(intelligence(), owner, {
    requestId: "run-intel-001", expectedRevision: 0,
    policy: parsePolicy({policyId: "run-intel", version: "v1",
      status: "active", promptVersion: "p1", playbookVersion: "b1",
      priorityBands: {high: 80, medium: 50},
      factors: ["a", "b", "c", "d", "e", "f", "g"].map((id, index) => ({id,
        weight: index === 6 ? 16 : 14, claimKeys: ["recurrence"],
        maxAgeDays: 30}))})});
}

/** What Admin accepts from a callable: its published response contract. */
function fitsContract(name: string, answer: unknown): void {
  const ajv = addFormats(new Ajv({allErrors: true, strict: false}));
  const validate = ajv.compile(JSON.parse(readFileSync(path.resolve(__dirname,
    `../../../contracts/callable_responses/${name}_response.schema.json`),
  "utf8")));
  assert.equal(validate(answer), true, `${name}: ${
    ajv.errorsText(validate.errors)}`);
}

const approve = (draftId: string, expectedContentHash: string,
  recipient: string, requestId: string) =>
  reviewOutreachDraft(intelligence(), owner, {requestId, draftId,
    expectedContentHash, recipient, factualValidity: "verified",
    tone: "approved", channelReadiness: "manual_copy_only"});

test("an assistant with no named organizer goes from finding a host to its reply",
  {skip: !enabled}, async () => {
    await ownerSettings();
    const token = await connect(door,
      {permissions: ["send", "draft", "demo", "records"]});
    const bot = assistant(door, token);

    // It has no way to approve, export, merge, or lift a hold.
    const tools = await bot.names();
    assert.ok(tools.includes("hosts_add") && tools.includes("outreach_next"));
    assert.deepEqual(tools.filter((name) =>
      /review|approve|suppress|contactability|export|merge|policy|import/iu
        .test(name)), []);
    const start = await bot.tool("outreach_status");
    assert.equal((start.next as Data).reason, "nothing_drafted");

    // Find: Sales doesn't know this organizer yet, so add it.
    assert.deepEqual((await bot.tool("hosts_search",
      {query: "@example.lantern"})).rows, []);
    const add = {requestId: "run-add-0001", name: "Quiet Lantern Walks",
      city: "Mumbai", instagram: "https://instagram.com/Example.Lantern/",
      sourceUrl: "https://example.com/quiet-lantern",
      summary: "Runs night walks."};
    const added = await bot.tool("hosts_add", add);
    assert.equal(added.status, "created");
    const organizerId = added.organizerId as string;
    assert.deepEqual(await bot.tool("hosts_add", add), added);
    assert.deepEqual([(await bot.tool("hosts_add",
      {...add, requestId: "run-add-0002"})).status], ["exists"]);
    const publicHost = (await db.doc(`organizers/${organizerId}`).get()).data();
    assert.notEqual(publicHost?.appVisibility, "discoverable", "no public page");
    assert.deepEqual(((await bot.tool("hosts_search",
      {query: "@example.lantern"})).rows as Data[])
      .map((row) => row.organizerId), [organizerId]);
    assert.deepEqual(((await bot.tool("hosts_search",
      {city: "Mumbai", limit: 5})).rows as Data[])
      .map((row) => row.organizerId), [organizerId]);

    // Research: people, evidence, a summary and a deal.
    const contact = {organizerId, expectedRevision: 0,
      contact: {displayName: "Example Person"}};
    assert.equal(await bot.refused("contacts_upsert", {...contact,
      requestId: "run-person-000", relationship: {role: "Founder",
        decisionInfluence: "unknown", primary: true, endpoints: [
          {kind: "email", value: "person@example.test",
            verificationStatus: "unverified"}]}}), "endpoints_are_private");
    const saved = await bot.tool("contacts_upsert", {...contact,
      requestId: "run-person-001", relationship: {role: "Founder",
        decisionInfluence: "unknown", primary: true}});
    const contactId = (saved.contact as Data).contactId as string;
    const propose = (requestId: string, more: Data) =>
      bot.tool("evidence_propose", {organizerId, requestId,
        sourceType: "public_web", confidence: "high",
        sourceRef: "https://example.com/quiet-lantern",
        observedAt: "2026-12-20T10:00:00.000Z", ...more});
    const proposals = [
      await propose("run-proof-0001", {claimKey: "recurrence",
        excerpt: "Walks on the first Friday of each month."})];
    assert.equal(await bot.refused("evidence_propose", {organizerId, contactId,
      requestId: "run-proof-0002", claimKey: "identity",
      sourceType: "public_web", confidence: "high",
      sourceRef: "https://example.com/quiet-lantern",
      observedAt: "2026-12-20T10:00:00.000Z"}), "person_evidence_private");
    let host = await bot.tool("hosts_get", {organizerId});
    assert.deepEqual((host.holds as Data[]).map((hold) => hold.code),
      ["not_qualified", "no_reviewed_contact"]);
    await bot.tool("hosts_update", {organizerId, requestId: "run-host-0001",
      expectedRevision: (host.account as Data).revision,
      patch: {summary: "Runs monthly night walks.",
        nextAction: "Draft a first message"}});
    host = await bot.tool("hosts_get", {organizerId});
    assert.equal(await bot.refused("hosts_update", {organizerId,
      requestId: "run-host-0002",
      expectedRevision: (host.account as Data).revision,
      patch: {researchStatus: "qualified"}}), "owner_review_required");
    const deal = await bot.tool("opportunities_upsert", {organizerId,
      requestId: "run-deal-0001", expectedRevision: 0, fields: {
        motion: "first_workflow_pilot", stage: "ready_to_contact",
        ownerUid: owner.uid, nextStep: "Send the first message",
        nextStepAt: "2026-12-22T05:00:00.000Z"}});
    const opportunityId = (deal.opportunity as Data).opportunityId as string;

    // A person checks the evidence, the host and the contact. They also add
    // a private address, which the assistant must never see.
    const accepted = [];
    for (const [index, row] of proposals.entries()) {
      const proposal = row.proposal as Data;
      accepted.push(await person("evidence.reviewProposal", {organizerId,
        proposalId: proposal.proposalId, expectedRevision: proposal.revision,
        requestId: `run-accept-00${index}`, decision: "accept",
        reason: "Checked the page."}));
    }
    accepted.push(await person("evidence.add", {organizerId, contactId,
      requestId: "run-person-proof", claimKey: "identity",
      sourceType: "public_web", confidence: "high",
      sourceRef: "https://example.com/quiet-lantern",
      observedAt: "2026-12-20T10:00:00.000Z",
      excerpt: "Named as the founder."}));
    const evidenceIds = accepted.map((row) =>
      (row.evidence as Data).evidenceId as string);
    await person("hosts.update", {organizerId, requestId: "run-qualified-1",
      expectedRevision: (host.account as Data).revision,
      patch: {researchStatus: "qualified"}});
    const relationship = await person("contacts.upsert", {organizerId,
      contactId, requestId: "run-address-01", expectedRevision: 1,
      contact: {displayName: "Example Person"}, relationship: {
        role: "Founder", decisionInfluence: "unknown", primary: true,
        endpoints: [
          {kind: "email", value: "private.person@example.test",
            verificationStatus: "unverified"},
          {kind: "phone", value: "+919876543210",
            verificationStatus: "unverified"},
          {kind: "instagram", value: "@Private.Sample",
            verificationStatus: "unverified"},
          {kind: "website", value: "https://private-person.example.test",
            verificationStatus: "unverified"}]}});
    await person("contacts.setContactability", {organizerId, contactId,
      requestId: "run-contact-01", status: "draft_reviewed",
      expectedRevision: (relationship.relationship as Data).revision,
      reason: "Public role checked.", evidenceId: evidenceIds[1]});
    host = await bot.tool("hosts_get", {organizerId});
    assert.deepEqual(host.holds, []);
    assert.deepEqual((host.channels as {people: Data[]}).people, [{contactId,
      channels: ["email", "phone", "instagram", "website"], reviewed: true}]);
    await bot.tool("contacts_list", {organizerId});

    // Draft: its own observation waits for a person; templates don't.
    const clause = (requestId: string, clauseId: string, kind: string,
      more: Data) => bot.tool("drafting_saveClause", {requestId, clauseId,
      organizerId, expectedRevision: 0, kind, evidenceIds: [],
      validUntil: "2027-01-20T00:00:00.000Z", permission: "not_required",
      ...more});
    await clause("run-clause-001", "run-observation", "observation",
      {text: "You run a night walk every month.",
        evidenceIds: [evidenceIds[0]]});
    await clause("run-clause-002", "run-capability", "capability",
      {text: "Example capability line.", templateId: "example-capability",
        evidenceIds: [evidenceIds[0]]});
    await clause("run-clause-003", "run-cta", "cta",
      {text: "Example question?", templateId: "example-cta"});
    const draft = (requestId: string) => ({requestId, sourceRequest: {
      organizerId, contactId, opportunityId,
      observationIds: ["run-observation"], capabilityIds: ["run-capability"],
      referenceIds: [], ctaIds: ["run-cta"], channel: "message",
      purpose: "first_message"}});
    await bot.refused("drafting_generate", draft("run-draft-0000"));
    await reviewIntelligenceClause(intelligence(), owner, {
      requestId: "run-clause-ok1", clauseId: "run-observation",
      expectedRevision: 1, decision: "approve"});
    await bot.tool("drafting_generate", draft("run-draft-0001"));
    let status = await bot.tool("outreach_status");
    assert.equal((status.next as Data).reason, "awaiting_approval");
    assert.deepEqual((await bot.tool("outreach_next",
      {requestId: "run-next-0000", limit: 5})).items, [],
    "nothing leaves before a person approves the exact text");

    // The Owner sees the exact message in one queue, and sends it back.
    const queue = await listOutreachDrafts(intelligence(), owner, {}) as
      {waiting: number; approvals: Data[]};
    assert.equal(queue.waiting, 1);
    fitsContract("admin_sales_outreach_list", queue);
    const [card] = queue.approvals;
    assert.deepEqual([card.organizerId, card.problem], [organizerId, null]);
    fitsContract("admin_sales_outreach_review", await reviewOutreachDraft(
      intelligence(), owner, {requestId: "run-reject-001", draftId: card.draftId,
        expectedContentHash: card.contentHash, decision: "reject",
        reason: "Mention the next walk."}));
    const rejected = (await bot.tool("drafting_drafts",
      {status: "rejected"})).rows as Data[];
    assert.deepEqual(rejected.map((row) => [row.draftId, row.reason]),
      [[card.draftId, "Mention the next walk."]]);
    status = await bot.tool("outreach_status");
    assert.equal((status.next as Data).reason, "drafts_rejected");

    // A new draft, edited by the Owner, then approved word for word.
    clock = new Date("2026-12-21T05:10:00.000Z");
    await bot.tool("drafting_generate", draft("run-draft-0002"));
    const [again] = (await listOutreachDrafts(intelligence(), owner, {}) as
      {approvals: Data[]}).approvals;
    assert.notEqual(again.draftId, card.draftId);
    const words = "You run a night walk every month.\n\nCan we help with " +
      "the next one?";
    const edited = await reviewOutreachDraft(intelligence(), owner, {
      requestId: "run-edit-0001", draftId: again.draftId,
      expectedContentHash: again.contentHash, decision: "edit", text: words}) as
      Data;
    fitsContract("admin_sales_outreach_review", edited);
    await assert.rejects(approve(String(again.draftId),
      String(again.contentHash), "example.lantern", "run-approve-00"),
    /changed since review/u, "approval binds the text that was read");
    await assert.rejects(approve(String(again.draftId),
      String(edited.exactContentHash), "someone.else", "run-approve-01"),
    /recipient changed/iu, "and the recipient");
    fitsContract("admin_sales_outreach_review", await approve(
      String(again.draftId), String(edited.exactContentHash),
      "example.lantern", "run-approve-02"));
    const approvedRow = ((await bot.tool("drafting_drafts",
      {status: "approved"})).rows as Data[])[0];
    assert.equal(approvedRow.text, undefined,
      "approved words come only through the queue");

    // Hand out, survive a restart, report once.
    const next = {requestId: "run-next-0001", limit: 5};
    const handed = await bot.tool("outreach_next", next);
    const [item] = handed.items as Data[];
    assert.deepEqual([item.text, item.instagramHandle, item.recipientType],
      [words, "example.lantern", "organizer_account"]);
    status = await bot.tool("outreach_status");
    assert.deepEqual((status.inHand as Data[]).map((row) =>
      [row.draftId, row.text, row.leaseExpired]),
    [[again.draftId, words, false]]);
    assert.equal(await bot.refused("activities_log", {organizerId,
      requestId: "run-log-early", type: "outreach_sent_manual",
      channel: "instagram_dm", attestation: "sent_elsewhere_by_actor",
      occurredAt: "2026-12-21T05:10:00.000Z", note: "Sent it."}),
    "message_in_hand", "one message is recorded once");
    const report = {requestId: "run-confirm-01", organizerId,
      draftId: again.draftId, outcome: "sent",
      occurredAt: "2026-12-21T05:11:00.000Z"};
    const confirmed = await bot.tool("outreach_confirm", report);
    assert.equal((confirmed.message as Data).opportunityStage, "contacted");
    assert.deepEqual(await bot.tool("outreach_confirm", report), confirmed);
    const due = (await bot.tool("tasks_list", {status: "open",
      dueBefore: "2026-12-25T00:00:00.000Z"})).rows as Data[];
    assert.deepEqual(due.map((task) => [task.kind, task.organizerId]),
      [["follow_up", organizerId]]);

    // The organizer replies.
    clock = new Date("2026-12-21T05:50:00.000Z");
    const reply = {organizerId, requestId: "run-reply-0001", type: "reply",
      occurredAt: "2026-12-21T05:40:00.000Z", note: "They'd like a demo."};
    const logged = await bot.tool("activities_log", reply);
    assert.equal(logged.opportunityStage, "in_conversation");
    assert.equal((logged.closedTaskIds as string[]).length, 1);
    assert.deepEqual(await bot.tool("activities_log", reply), logged);
    const activities = await db.collection("salesActivities")
      .where("organizerId", "==", organizerId).get();
    assert.deepEqual(activities.docs.map((doc) => doc.data().type).sort(),
      ["outreach_sent_manual", "reply"], "retries doubled nothing");

    // Nothing it was ever told holds a person's address.
    const heard = bot.answers.join("\n");
    for (const secret of ["private.person", "9876543210", "Private.Sample",
      "private-person"]) {
      assert.equal(heard.includes(secret), false, secret);
    }

    // The Owner narrows it to other hosts: the same token stops here.
    const live = (await db.collection("assistantDelegations")
      .where("revoked", "==", false).get()).docs[0];
    await changeAssistantAccess(oauthDeps(door),
      {uid: owner.uid, roles: ["adminOwner"]}, {
        clientId: live.data().clientId, delegationId: live.id,
        access: {permissions: ["records", "draft"],
          organizerIds: ["another-host"]}});
    assert.equal((await bot.names()).includes("hosts_add"), false);
    await bot.refused("hosts_get", {organizerId});
    await bot.refused("drafting_catalog", {organizerId});
    assert.deepEqual((await bot.tool("hosts_search",
      {query: "@example.lantern"})).rows, []);
  });
