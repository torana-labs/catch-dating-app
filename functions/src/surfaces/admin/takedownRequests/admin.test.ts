/* eslint-disable max-len */
import assert from "node:assert/strict";
import test from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {adminGetTakedownRequestHandler, adminUpdateTakedownRequestHandler} from "./admin";
import {handleListingRequest} from "../../../domain/supply/takedownRequests/intake";
import {projectTakedownRequest} from "../inbox/takedownRequests";
import type {RequestType} from "../../../domain/supply/takedownRequests/model";
import {STAFF_UID, assertContract, harness, validRequests} from "../../../domain/supply/takedownRequests/testHarness";

const clone = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T;

function staff(role = "admin", uid = STAFF_UID) {
  return {uid, token: {[role]: true}};
}

async function filed(type: RequestType = "removeAndDoNotList") {
  const h = harness();
  const result = await handleListingRequest(h.request(), clone(validRequests[type]), h.deps);
  if (!("ok" in result.body)) throw new Error(JSON.stringify(result.body));
  const requestId = result.body.request.requestId;
  let now = new Date("2026-11-18T08:00:00.000Z");
  const deps = {
    firestore: () => h.db.asFirestore(),
    serverTimestamp: () => "server-time" as unknown as FirebaseFirestore.FieldValue,
    now: () => now,
  };
  const call = (data: unknown, auth: unknown = staff()) =>
    ({auth, data, rawRequest: {headers: {}, ip: "203.0.113.4"}}) as unknown as CallableRequest<unknown>;
  const step = (data: Record<string, unknown>, auth: unknown = staff()) =>
    adminUpdateTakedownRequestHandler(call({requestId, ...data}, auth), deps);
  return {h, requestId, deps, call, step, setNow: (value: string) => {
    now = new Date(value);
  }};
}

async function refused(promise: Promise<unknown>, code: string) {
  await assert.rejects(promise, (error: {code?: string}) => {
    assert.equal(error.code, code, String(error));
    return true;
  });
}

test("only Catch staff open and work listing requests", async () => {
  const f = await filed();
  for (const auth of [null, {uid: "member", token: {}}, staff("salesStaff")]) {
    await refused(adminGetTakedownRequestHandler(f.call({requestId: f.requestId}, auth), f.deps), auth ? "permission-denied" : "unauthenticated");
    await refused(f.step({action: "acknowledge"}, auth), auth ? "permission-denied" : "unauthenticated");
  }
  const read = await adminGetTakedownRequestHandler(f.call({requestId: f.requestId}, staff("support")), f.deps);
  assertContract("AdminGetTakedownRequestCallableResponse", read);
  assert.deepEqual([read.canDecide, read.allowedOutcomes, read.caseOutcomes], [false, ["removedAndSuppressed"], ["removedAndSuppressed"]]);
});

test("acknowledge, ask for more with a fixed template, then action with the takedown case id", async () => {
  const f = await filed();
  const acknowledged = await f.step({action: "acknowledge"}, staff("support"));
  assertContract("AdminUpdateTakedownRequestCallableResponse", acknowledged);
  assert.equal(acknowledged.request.status, "acknowledged");
  assert.equal(acknowledged.request.acknowledgedAt, "2026-11-18T08:00:00.000Z");
  await refused(f.step({action: "acknowledge"}), "failed-precondition");
  const asked = await f.step({action: "requestInfo", infoTemplate: "replyFromDomainEmail"}, staff("support"));
  assert.equal(asked.request.status, "verifying");
  assert.deepEqual(asked.request.infoRequests.map((entry) => entry.template), ["replyFromDomainEmail"]);
  // Support cannot decide; an outcome must be the type's and needs the case id.
  await refused(f.step({action: "action", outcome: "removedAndSuppressed", caseId: "TD-0001"}, staff("support")), "permission-denied");
  await refused(f.step({action: "action", outcome: "relabelled", caseId: "TD-0001"}), "invalid-argument");
  await refused(f.step({action: "action", outcome: "removedAndSuppressed"}), "invalid-argument");
  const actioned = await f.step({action: "action", outcome: "removedAndSuppressed", caseId: "TD-0001", note: "Suspended same day"});
  assert.deepEqual([actioned.request.status, actioned.request.outcome, actioned.request.caseId, actioned.request.deciderUid],
    ["actioned", "removedAndSuppressed", "TD-0001", STAFF_UID]);
  assert.deepEqual(actioned.request.history.map((entry) => entry.action), ["received", "acknowledged", "infoRequested", "actioned"]);
  assert.equal(actioned.request.history.at(-1)?.detail, "removedAndSuppressed · TD-0001 · Suspended same day");
  assert.equal(f.h.db.paths("adminAuditLogs/").length, 3, "every step is audited");
  await refused(f.step({action: "decline", declineReason: "duplicate"}), "failed-precondition");
});

const organizerPath = "organizers/lantern-lane-social";

function seedOrganizer(f: Awaited<ReturnType<typeof filed>>, publishStatus = "published") {
  f.h.db.put(organizerPath, {name: "Lantern Lane Social", publicPage: {slug: "lantern-lane-social", citySlug: "indore",
    canonicalPath: "/organizers/indore/lantern-lane-social/", publishStatus, indexStatus: "noindex", robots: "noindex, follow"}});
}

const audits = (f: Awaited<ReturnType<typeof filed>>) =>
  f.h.db.paths("adminAuditLogs/").map((path) => f.h.db.get(path) as {action: string; targetPath: string;
    before?: Record<string, unknown>; after?: Record<string, unknown>; note?: string});

test("suspending the named organizer takes its page down with the request's history and audit, once", async () => {
  const f = await filed("impersonation");
  seedOrganizer(f);
  const read = await adminGetTakedownRequestHandler(f.call({requestId: f.requestId}), f.deps);
  assert.equal(read.canSuspendOrganizer, true);
  assertContract("AdminGetTakedownRequestCallableResponse", read);
  // Support works the request but cannot take a page down.
  const support = await adminGetTakedownRequestHandler(f.call({requestId: f.requestId}, staff("support")), f.deps);
  assert.equal(support.canSuspendOrganizer, false);
  await refused(f.step({action: "suspendOrganizer"}, staff("support")), "permission-denied");
  assert.equal((f.h.db.get(organizerPath) as {publicPage: {publishStatus: string}}).publicPage.publishStatus, "published");

  const suspended = await f.step({action: "suspendOrganizer", note: "Interim step"});
  assertContract("AdminUpdateTakedownRequestCallableResponse", suspended);
  const page = (f.h.db.get(organizerPath) as {publicPage: Record<string, unknown>}).publicPage;
  assert.deepEqual([page.publishStatus, page.indexStatus, page.robots, page.slug],
    ["suppressed", "noindex", "noindex, follow", "lantern-lane-social"]);
  // A new request is acknowledged by the suspension and stays undecided.
  assert.deepEqual([suspended.request.status, suspended.request.outcome, suspended.request.acknowledgedAt],
    ["acknowledged", null, "2026-11-18T08:00:00.000Z"]);
  assert.deepEqual(suspended.request.history.map((entry) => entry.action), ["received", "organizerSuspended"]);
  assert.equal(suspended.request.history.at(-1)?.detail, "page suspended (was published) · Interim step");
  assertContract("TakedownRequestDocument", clone(f.h.db.get(`takedownRequests/${f.requestId}`)));
  const logs = audits(f);
  assert.deepEqual(logs.map((log) => log.targetPath).sort(), [organizerPath, `takedownRequests/${f.requestId}`]);
  const organizerLog = logs.find((log) => log.targetPath === organizerPath)!;
  assert.deepEqual([organizerLog.action, organizerLog.before, organizerLog.after?.publishStatus, organizerLog.after?.takedownRequestId],
    ["adminUpdateTakedownRequest", {publishStatus: "published"}, "suppressed", f.requestId]);
  const requestLog = logs.find((log) => log.targetPath !== organizerPath)!;
  assert.deepEqual([requestLog.after?.suspendedOrganizerId, requestLog.after?.organizerWritten], ["lantern-lane-social", true]);

  // Pressing it again changes nothing: no history entry, no write, no audit.
  const again = await f.step({action: "suspendOrganizer"});
  assert.deepEqual(again.request.history.map((entry) => entry.action), ["received", "organizerSuspended"]);
  assert.equal(audits(f).length, 2);
  // The decision still follows, with the takedown tool's case id.
  const actioned = await f.step({action: "action", outcome: "pageSuspended", caseId: "TD-0007"});
  assert.equal(actioned.request.status, "actioned");
  await refused(f.step({action: "suspendOrganizer"}), "failed-precondition");
  assert.equal((await adminGetTakedownRequestHandler(f.call({requestId: f.requestId}), f.deps)).canSuspendOrganizer, false);
});

test("a page someone already suppressed is recorded without a second organizer write", async () => {
  const f = await filed();
  seedOrganizer(f, "suppressed");
  await f.step({action: "acknowledge"});
  const recorded = await f.step({action: "suspendOrganizer"});
  assert.deepEqual([recorded.request.status, recorded.request.history.at(-1)?.detail], ["acknowledged", "page already suppressed"]);
  const logs = audits(f);
  assert.equal(logs.length, 2, "acknowledge and the recorded suspension; no organizer audit");
  assert.ok(logs.every((log) => log.targetPath !== organizerPath));
  assert.equal(logs.at(-1)?.after?.organizerWritten, false);
});

function seedSales(f: Awaited<ReturnType<typeof filed>>) {
  const organizerId = "lantern-lane-social";
  f.h.db.put(`organizerSalesAccounts/${organizerId}`, {organizerId, classification: "sales_private",
    suppressionStatus: "clear", suppressionReason: null, suppressionAt: null, suppressionBy: null, revision: 3});
  const blueprint = (blueprintId: string, state: string) => f.h.db.put(`salesDemoBlueprints/${blueprintId}`,
    {blueprintId, organizerId, state, revision: 2});
  blueprint("blueprint-live", "reviewed");
  blueprint("blueprint-draft", "draft");
  blueprint("blueprint-old", "withdrawn");
  f.h.db.put("salesDemoBlueprints/blueprint-other", {blueprintId: "blueprint-other", organizerId: "another-club",
    state: "reviewed", revision: 1});
  const invitation = (invitationId: string, blueprintId: string, revoked: boolean) =>
    f.h.db.put(`salesDemoInvitations/${invitationId}`, {invitationId, blueprintId, revoked, revision: 1});
  invitation("invite-a", "blueprint-live", false);
  invitation("invite-b", "blueprint-live", false);
  invitation("invite-done", "blueprint-live", true);
  invitation("invite-other", "blueprint-other", false);
}

test("suspending a page also suppresses its Sales account and withdraws its demos and pitch links", async () => {
  const f = await filed("impersonation");
  seedOrganizer(f);
  seedSales(f);
  await f.step({action: "suspendOrganizer"});
  const account = f.h.db.get("organizerSalesAccounts/lantern-lane-social") as Record<string, unknown>;
  assert.deepEqual([account.suppressionStatus, account.suppressionBy, account.revision], ["suppressed", STAFF_UID, 4]);
  assert.match(String(account.suppressionReason), new RegExp(f.requestId));
  const decisions = f.h.db.paths("salesSuppressionDecisions/").map((path) => f.h.db.get(path) as Record<string, unknown>);
  assert.equal(decisions.length, 1);
  assertContract("SalesSuppressionDecisionDocument", clone(decisions[0]));
  const state = (id: string) => (f.h.db.get(`salesDemoBlueprints/${id}`) as {state: string}).state;
  assert.deepEqual(["blueprint-live", "blueprint-draft", "blueprint-old", "blueprint-other"].map(state),
    ["withdrawn", "withdrawn", "withdrawn", "reviewed"]);
  const revoked = (id: string) => (f.h.db.get(`salesDemoInvitations/${id}`) as {revoked: boolean}).revoked;
  assert.deepEqual(["invite-a", "invite-b", "invite-done", "invite-other"].map(revoked), [true, true, true, false]);
  const requestLog = audits(f).find((log) => log.targetPath === `takedownRequests/${f.requestId}`)!;
  assert.deepEqual([requestLog.after?.salesAccountSuppressed, requestLog.after?.salesBlueprintsWithdrawn,
    requestLog.after?.salesInvitationsRevoked], [true, 2, 2]);
  // Pressing it again finds nothing left to switch off.
  const auditCount = audits(f).length;
  await f.step({action: "suspendOrganizer"});
  assert.equal(audits(f).length, auditCount);
});

test("a page already off the site still has its Sales records switched off", async () => {
  const f = await filed();
  seedOrganizer(f, "removed");
  seedSales(f);
  await f.step({action: "suspendOrganizer"});
  await f.step({action: "suspendOrganizer"});
  assert.equal((f.h.db.get("salesDemoInvitations/invite-a") as {revoked: boolean}).revoked, true);
  assert.equal((f.h.db.get("organizerSalesAccounts/lantern-lane-social") as {suppressionStatus: string})
    .suppressionStatus, "suppressed");
  // The organizer page itself is not written a second time.
  assert.equal((f.h.db.get(organizerPath) as {publicPage: {publishStatus: string}}).publicPage.publishStatus, "removed");
});

test("a missing organizer, or one with no public page, refuses the suspension and changes nothing", async () => {
  const f = await filed();
  const before = clone(f.h.db.get(`takedownRequests/${f.requestId}`));
  await refused(f.step({action: "suspendOrganizer"}), "not-found");
  assert.deepEqual(clone(f.h.db.get(`takedownRequests/${f.requestId}`)), before);
  assert.equal(f.h.db.get(organizerPath), undefined);
  assert.equal(audits(f).length, 0);
  f.h.db.put(organizerPath, {name: "Lantern Lane Social"});
  await refused(f.step({action: "suspendOrganizer"}), "failed-precondition");
  assert.deepEqual(f.h.db.get(organizerPath), {name: "Lantern Lane Social"});
  assert.equal(audits(f).length, 0);
});

test("only page-removal requests that name an organizer can suspend one", async () => {
  for (const type of ["claim", "correctFact"] as const) {
    const f = await filed(type);
    seedOrganizer(f);
    assert.equal((await adminGetTakedownRequestHandler(f.call({requestId: f.requestId}), f.deps)).canSuspendOrganizer, false);
    await refused(f.step({action: "suspendOrganizer"}), "failed-precondition");
    assert.equal((f.h.db.get(organizerPath) as {publicPage: {publishStatus: string}}).publicPage.publishStatus, "published");
  }
  const url = await filed("copyright");
  assert.equal((await adminGetTakedownRequestHandler(url.call({requestId: url.requestId}), url.deps)).canSuspendOrganizer, false);
  await refused(url.step({action: "suspendOrganizer"}), "failed-precondition");
});

test("one appeal within 30 days, decided by someone other than the decider; upheld closes", async () => {
  const f = await filed("trademark");
  await f.step({action: "decline", declineReason: "insufficientBasis"});
  await refused(f.step({action: "decideAppeal", appealDecision: "upheld"}), "failed-precondition");
  const appealed = await f.step({action: "recordAppeal"}, staff("support", "staff-support"));
  assert.equal(appealed.request.status, "appealed");
  assert.equal(appealed.request.appeal?.dueAt, "2026-11-25T08:00:00.000Z");
  await refused(f.step({action: "decideAppeal", appealDecision: "upheld"}), "permission-denied");
  const read = await adminGetTakedownRequestHandler(f.call({requestId: f.requestId}, staff("adminOwner", "owner-1")), f.deps);
  assert.equal(read.canDecideAppeal, true);
  const decided = await f.step({action: "decideAppeal", appealDecision: "upheld"}, staff("adminOwner", "owner-1"));
  assert.deepEqual([decided.request.status, decided.request.appeal?.decision], ["closed", "upheld"]);
  await refused(f.step({action: "recordAppeal"}), "failed-precondition");
});

test("an overturned appeal reopens the request for a new decision, and no second appeal is allowed", async () => {
  const f = await filed("copyright");
  await f.step({action: "decline", declineReason: "couldNotVerify"});
  await f.step({action: "recordAppeal"});
  const overturned = await f.step({action: "decideAppeal", appealDecision: "overturned"}, staff("admin", "staff-2"));
  assert.deepEqual([overturned.request.status, overturned.request.declineReason, overturned.request.deciderUid], ["verifying", null, null]);
  const actioned = await f.step({action: "action", outcome: "materialRemoved"}, staff("admin", "staff-2"));
  assert.equal(actioned.request.status, "actioned");
  await refused(f.step({action: "recordAppeal"}), "failed-precondition");
  const closed = await f.step({action: "close"});
  assert.equal(closed.request.status, "closed");
});

test("the appeal window is 30 days from the decision", async () => {
  const f = await filed("privacy");
  await f.step({action: "action", outcome: "personalDataRemoved"});
  f.setNow("2026-12-19T08:00:00.000Z");
  await refused(f.step({action: "recordAppeal"}), "failed-precondition");
});

test("the request projects to a takedown Inbox item that waits until decided and returns on appeal", async () => {
  const f = await filed();
  const project = () => projectTakedownRequest(f.requestId, f.h.db.get(`takedownRequests/${f.requestId}`) as Record<string, unknown>);
  const received = project();
  assert.ok(received);
  assert.deepEqual([received.type, received.sourceKind, received.lifecycle, received.state.code], ["takedown", "takedownRequest", "open", "acknowledge"]);
  assert.match(received.title, /^Remove and don't list again · LR-[A-Z2-9]{8}$/u);
  assert.match(received.subtitle ?? "", /^Organizer page · due /u);
  assert.equal(received.itemId, `takedown-${f.requestId}`);
  await f.step({action: "acknowledge"});
  assert.equal(project()?.state.code, "verify");
  await f.step({action: "action", outcome: "removedAndSuppressed", caseId: "TD-0042"});
  const done = project();
  assert.deepEqual([done?.lifecycle, done?.state.code, done?.closedAt], ["closed", "actioned", "2026-11-18T08:00:00.000Z"]);
  await f.step({action: "recordAppeal"});
  assert.deepEqual([project()?.lifecycle, project()?.state.code], ["open", "appeal"]);
  assert.deepEqual(project()?.journey.map((step) => step.title), ["Request received", "Acknowledged", "Actioned", "Appeal recorded"]);
});
