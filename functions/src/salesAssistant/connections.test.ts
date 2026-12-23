/* eslint-disable max-len */
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {test} from "node:test";
import Ajv from "ajv";
import {Timestamp} from "firebase-admin/firestore";
import {FakeFirestore, type FakeData} from "../shared/testing/fakeFirestore";
import {accessPermissions, accessScope, liveDelegation} from "./access";
import {owner} from "./assistantDoorTestSupport";
import {
  changeAssistantAccess, listAssistantConnections, renewAssistantConnection,
  revokeAssistantConnection,
} from "./connections";

const NOW = new Date("2026-12-22T10:00:00.000Z");
const stamp = (iso: string) => Timestamp.fromDate(new Date(iso));
const OWNER = ["adminOwner"];
const send = accessScope({permissions: ["send"]}, OWNER) as {allowedActions: string[]};

const client = (clientId: string, active = true): FakeData => ({
  schemaVersion: 1, classification: "sales_private", clientId,
  authUid: `assistant-${clientId}`, active, revision: 1,
  createdAt: "2026-12-01T10:00:00.000Z", updatedAt: "2026-12-01T10:00:00.000Z",
  updatedByUid: "owner-uid"});
const delegation = (delegationId: string, clientId: string, expiresAt: string,
  more: FakeData = {}): FakeData => ({
  schemaVersion: 1, classification: "sales_private", delegationId,
  actorUid: "owner-uid", clientId, allowedActions: send.allowedActions,
  organizerIds: [], fieldIds: [], expiresAt, revision: 1, revoked: false,
  issuedAt: "2026-12-01T10:00:00.000Z", issuedByUid: "earlier-owner",
  maxRequestsPerMinute: 30, maxRequestsPerDay: 500, ...more});
const token = (clientId: string, kind: string, createdAt: string,
  expiresAt: string, more: FakeData = {}): FakeData => ({clientId, kind,
  oauthClientId: "app-one", familyId: "family-one", used: false,
  revoked: false, createdAt: stamp(createdAt), expiresAt: stamp(expiresAt),
  ...more});

function fixture(ownerClaims: Record<string, unknown> = {adminOwner: true}) {
  const db = new FakeFirestore({
    "assistantClients/sender": client("sender"),
    "assistantClients/drafter": client("drafter"),
    "assistantClients/gone": client("gone", false),
    "assistantDelegations/send-live": delegation("send-live", "sender",
      "2027-02-01T10:00:00.000Z"),
    "assistantDelegations/draft-ended": delegation("draft-ended", "drafter",
      "2026-12-20T10:00:00.000Z", {organizerIds: ["org-one", "org-two"],
        allowedActions: [...(accessScope({permissions: ["draft"],
          organizerIds: ["org-one"]}, OWNER) as {allowedActions: string[]})
          .allowedActions, "hosts.get"]}),
    "organizers/org-one": {name: "Example Run Club"},
    "assistantOAuthClients/app-one": {clientName: "Example Assistant"},
    "assistantOAuthGrants/old": token("sender", "refresh",
      "2026-12-22T07:00:00.000Z", "2027-01-21T07:00:00.000Z", {used: true}),
    "assistantOAuthGrants/access": token("sender", "access",
      "2026-12-22T09:30:00.000Z", "2026-12-22T10:30:00.000Z"),
    "assistantOAuthGrants/refresh": token("sender", "refresh",
      "2026-12-22T09:30:00.000Z", "2027-01-21T09:30:00.000Z"),
    "assistantOAuthGrants/lapsed": token("drafter", "refresh",
      "2026-11-01T09:30:00.000Z", "2026-12-01T09:30:00.000Z"),
  });
  const deps = {db: db as unknown as FirebaseFirestore.Firestore,
    now: () => NOW, ensureAccount: async () => undefined,
    getUser: async (uid: string) => ({disabled: false,
      customClaims: uid === "owner-uid" ? ownerClaims : {}})};
  return {db, deps};
}

function assertMatchesContract(file: string, doc: unknown) {
  const ajv = new Ajv({strict: false, validateFormats: false,
    validateSchema: false});
  const schema = JSON.parse(readFileSync(resolve(__dirname,
    "../../../contracts/firestore", file), "utf8"));
  assert.equal(ajv.validate(schema, doc), true, ajv.errorsText());
}

test("the list says what each assistant may do, where, and until when", async () => {
  const {deps} = fixture();
  const {assistants} = await listAssistantConnections(deps, owner());
  assert.deepEqual(assistants, [
    // Ended access stays listed so the Owner can renew it.
    {clientId: "drafter", appName: null, connected: false, lastActiveAt: null,
      person: {uid: "owner-uid", name: "owner-uid"}, adminPermissions: [],
      permissions: ["draft"], otherActions: ["hosts.get"],
      missingActions: [],
      organizers: [{organizerId: "org-one", name: "Example Run Club"},
        {organizerId: "org-two", name: null}],
      delegationId: "draft-ended", expiresAt: "2026-12-20T10:00:00.000Z",
      ended: true},
    {clientId: "sender", appName: "Example Assistant", connected: true,
      lastActiveAt: "2026-12-22T09:30:00.000Z", permissions: ["send"],
      person: {uid: "owner-uid", name: "owner-uid"}, adminPermissions: [],
      otherActions: [], missingActions: [], organizers: "queue", delegationId: "send-live",
      expiresAt: "2027-02-01T10:00:00.000Z", ended: false},
  ]);
});

test("access covers every host unless the Owner names some", () => {
  const scoped = (access: Parameters<typeof accessScope>[0]) => {
    const scope = accessScope(access, OWNER);
    assert.ok("allowedActions" in scope);
    return scope;
  };
  const everything: Parameters<typeof accessScope>[0]["permissions"] =
    ["send", "draft", "demo", "records"];
  const wide = scoped({permissions: everything});
  assert.deepEqual([wide.hostScope, wide.organizerIds], ["all", []]);
  assert.ok(wide.allowedActions.includes("hosts.add"));
  assert.deepEqual(accessPermissions(wide.allowedActions, "all"),
    {permissions: everything, otherActions: [], missingActions: []});
  // Finding new hosts can't be limited to named ones.
  const named = scoped({permissions: everything,
    organizerIds: ["org-one", "org-one"]});
  assert.deepEqual([named.hostScope, named.organizerIds],
    ["named", ["org-one"]]);
  for (const action of ["hosts.add", "leads.list", "leads.complete"]) {
    assert.equal(named.allowedActions.includes(action), false, action);
  }
  assert.deepEqual(accessPermissions(named.allowedActions, "named"),
    {permissions: everything, otherActions: [], missingActions: []});
  assert.deepEqual(accessPermissions(["outreach.status", "outreach.next",
    "outreach.confirm"]), {permissions: ["send"], otherActions: [],
    missingActions: ["activities.log"]},
  "older access still reads as sending, and says what it lacks");
  assert.ok("problem" in accessScope({permissions: []}, OWNER));
});

test("the Owner widens live access without revoking the assistant",
  async () => {
    const {db, deps} = fixture();
    const input = {clientId: "sender", delegationId: "send-live",
      access: {permissions: ["send" as const, "records" as const]}};
    const before = {...db.get("assistantDelegations/send-live") as FakeData};
    assert.equal(before.hostScope, undefined);
    const result = await changeAssistantAccess(deps, owner(), input);
    assert.deepEqual(result, {expiresAt: "2027-03-22T10:00:00.000Z"});
    const live = await liveDelegation(deps.db, "sender", NOW);
    assert.equal(live?.data.hostScope, "all");
    assert.deepEqual(live?.data.organizerIds, []);
    assert.equal(live?.data.allowedActions.includes("hosts.add"), true);
    assertMatchesContract("assistant_delegations.schema.json", live?.data);
    assert.equal((db.get("assistantDelegations/send-live") as FakeData)
      .revoked, true, "one live delegation at a time");
    // The connection keeps its tokens: it does not have to sign in again.
    assert.equal((db.get("assistantOAuthGrants/access") as FakeData).revoked,
      false);
    assert.equal((db.get(`adminAuditLogs/assistant_${live?.id}`) as FakeData)
      .action, "assistant.connections.changeAccess");
    // A repeat after a lost answer finds the first change.
    assert.deepEqual(await changeAssistantAccess(deps, owner(), input),
      result);
    // A page opened before the change can't overwrite it.
    await assert.rejects(changeAssistantAccess(deps, owner(),
      {...input, access: {permissions: ["draft"]}}), /has changed/u);
  });

test("access changes only for a current Owner and an active assistant",
  async () => {
    const access = {permissions: ["send" as const]};
    const former = fixture({admin: true});
    await assert.rejects(changeAssistantAccess(former.deps, owner(),
      {clientId: "sender", delegationId: "send-live", access}),
    /Current admin owner/u);
    const {db, deps} = fixture();
    await assert.rejects(changeAssistantAccess(deps, owner(),
      {clientId: "sender", delegationId: "draft-ended", access}),
    /has changed/u);
    await assert.rejects(changeAssistantAccess(deps, owner(),
      {clientId: "sender", delegationId: "send-live",
        access: {permissions: []}}), /Tick at least one/u);
    await revokeAssistantConnection(deps, owner(), {clientId: "sender"});
    await assert.rejects(changeAssistantAccess(deps, owner(),
      {clientId: "sender", delegationId: "send-live", access}),
    /has changed/u);
    assert.equal((db.get("assistantDelegations/send-live") as FakeData)
      .hostScope, undefined);
  });

test("renewing keeps the same access for 90 days from now, once", async () => {
  const {db, deps} = fixture();
  const input = {clientId: "drafter", delegationId: "draft-ended"};
  const renewed = await renewAssistantConnection(deps, "owner-uid", input);
  assert.deepEqual(renewed, {expiresAt: "2027-03-22T10:00:00.000Z"});
  // A repeat after a lost answer finds the first renewal.
  assert.deepEqual(await renewAssistantConnection(deps, "owner-uid", input),
    renewed);
  const live = await liveDelegation(deps.db, "drafter", NOW);
  const before = db.get("assistantDelegations/draft-ended") as FakeData;
  assert.equal(before.revoked, true);
  assert.deepEqual(live?.data.allowedActions, before.allowedActions);
  assert.deepEqual(live?.data.organizerIds, before.organizerIds);
  // It keeps acting for the person it acted for.
  assert.equal(live?.data.actorUid, before.actorUid);
  assertMatchesContract("assistant_delegations.schema.json", live?.data);
  assert.equal((db.get(`adminAuditLogs/assistant_${live?.id}`) as FakeData)
    .action, "assistant.connections.renew");
});

test("a renewal never revives revoked access or another assistant's", async () => {
  const {deps} = fixture();
  await assert.rejects(renewAssistantConnection(deps, "owner-uid",
    {clientId: "drafter", delegationId: "send-live"}), /has changed/u);
  await revokeAssistantConnection(deps, owner(), {clientId: "drafter"});
  await assert.rejects(renewAssistantConnection(deps, "owner-uid",
    {clientId: "drafter", delegationId: "draft-ended"}), /has changed/u);
  assert.equal(await liveDelegation(deps.db, "drafter", NOW), null);
  // Someone who is no longer an Owner can't renew.
  const former = fixture({admin: true});
  await assert.rejects(renewAssistantConnection(former.deps, "owner-uid",
    {clientId: "drafter", delegationId: "draft-ended"}),
  /Current admin owner/u);
});

test("revoking ends the account, its access and its tokens", async () => {
  const {db, deps} = fixture();
  await revokeAssistantConnection(deps, owner(), {clientId: "sender"});
  const account = db.get("assistantClients/sender") as FakeData;
  assert.equal(account.active, false);
  assertMatchesContract("assistant_clients.schema.json", account);
  const ended = db.get("assistantDelegations/send-live") as FakeData;
  assert.equal(ended.revoked, true);
  assertMatchesContract("assistant_delegations.schema.json", ended);
  for (const id of ["access", "refresh"]) {
    assert.equal((db.get(`assistantOAuthGrants/${id}`) as FakeData).revoked,
      true);
  }
  // Another assistant keeps its access.
  assert.equal((db.get("assistantClients/drafter") as FakeData).active, true);
  assert.deepEqual((await listAssistantConnections(deps, owner())).assistants
    .map((row) => row.clientId), ["drafter"]);
  assert.equal((db.get("adminAuditLogs/assistant_revoke_sender_2") as FakeData)
    .action, "assistant.connections.revoke");
  // Revoking again changes nothing; an unknown account is an error.
  await revokeAssistantConnection(deps, owner(), {clientId: "sender"});
  assert.equal((db.get("assistantClients/sender") as FakeData).revision, 2);
  await assert.rejects(revokeAssistantConnection(deps, owner(),
    {clientId: "nobody"}), /not found/u);
});
