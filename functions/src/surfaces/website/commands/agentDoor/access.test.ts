import assert from "node:assert/strict";
import {test} from "node:test";
import {AGENT_SCOPES} from "../../../../platform/generated/agentCommandTools";
import type {AccessGrant} from "../../../../platform/agentAccess/oauth";
import {requireLiveMember} from "./access";
import {agentAppKeys} from "../../../../platform/agentAccess/appBlocks";
import {decideAgentApproval, listAgentApprovals} from "./approvals";
import {disconnectAgent, listAgentConnections, updateAgentConnection} from "./connections";
import {readAgentConnection} from "./door";
import {authServer, connect, fixture, HASH, mcp, NOW, pending, type Data} from "./doorTestFixtures";
import {listAgentApps, setAgentAppBlock} from "../../../admin/agentDoor/staffApps";
import type {CallableRequest} from "firebase-functions/v2/https";

// Changing what a connected agent may do without connecting it again, and the
// Admin Owner stopping one app for every organizer.

type Fixture = ReturnType<typeof fixture>;
const OWN = {organizerId: "org-one"};
const APP = "https://agent.example.test";

const toolNames = async (f: Fixture, token: string) => {
  const reply = await mcp(f, token, "tools/list");
  return (reply.result?.tools as Array<{name: string}> | undefined)?.map((tool) => tool.name);
};
const refresh = (f: Fixture, agent: {clientId: string; refresh_token: string}) =>
  authServer(f, "POST", "/oauth/token", {body: {grant_type: "refresh_token",
    refresh_token: agent.refresh_token, client_id: agent.clientId}});
const connectionOf = async (f: Fixture, uid = "member-uid") =>
  (await listAgentConnections(f.deps, uid, "org-one")).organizers[0].agents
    .find((agent) => agent.mine)?.connectionId as string;

test("a change holds from the agent's next call and in the tokens it refreshes to", async () => {
  const f = fixture();
  const agent = await connect(f, ["events:read"]);
  const connectionId = await connectionOf(f);
  assert.ok((await toolNames(f, agent.access_token))?.includes("events_list"));
  const {scopes} = await updateAgentConnection(f.deps, "member-uid",
    {...OWN, connectionId, scopes: ["drafts:write", "attendance:read"]});
  // In the catalog's order, whatever order they were ticked in.
  assert.deepEqual(scopes.map((scope) => scope.id), ["drafts:write", "attendance:read"]);
  const tools = await toolNames(f, agent.access_token);
  assert.ok(tools?.includes("attendance_get") && tools.includes("apply_draft"));
  assert.ok(!tools?.includes("events_list"));
  const refreshed = await refresh(f, agent);
  assert.equal((refreshed.body as Data).scope, "drafts:write attendance:read");
  const listed = await listAgentConnections(f.deps, "member-uid", "org-one");
  assert.deepEqual(listed.scopes, AGENT_SCOPES);
  assert.equal(listed.organizers[0].agents.length, 1);
  assert.equal(listed.organizers[0].agents[0].connectionId, connectionId);
  assert.equal(listed.organizers[0].agents[0].connectedAt, NOW.toISOString());
  assert.deepEqual(listed.organizers[0].agents[0].scopes, scopes);
});

test("only the member who connected an agent changes it, never past what they may allow", async () => {
  const f = fixture();
  await connect(f, ["events:read"]);
  const connectionId = await connectionOf(f);
  const change = (uid: string, organizerId = "org-one", scopes = ["people.contacts:read"]) =>
    updateAgentConnection(f.deps, uid, {organizerId, connectionId, scopes});
  for (const uid of ["owner-uid", "stranger-uid"]) {
    await assert.rejects(change(uid), /can't manage it/u);
  }
  await assert.rejects(change("member-uid", "org-two"), /can't manage it/u);
  await assert.rejects(change("member-uid", "org-one", ["money:read"]), /what the owner lets you/u);
  await assert.rejects(change("member-uid", "org-one", ["ads:write"]), /at least one/u);
  await assert.rejects(change("member-uid", "org-one", []), /at least one/u);
  const [agent] = (await listAgentConnections(f.deps, "member-uid", "org-one")).organizers[0].agents;
  assert.deepEqual(agent.scopes.map((scope) => scope.id), ["events:read"]);
  await disconnectAgent(f.deps, "member-uid", {...OWN, connectionId});
  await assert.rejects(change("member-uid"), /can't manage it/u);
});

test("a call already under way stops when what the agent may do changes", async () => {
  const f = fixture();
  const grant = (scope: string): AccessGrant => ({familyId: "f".repeat(24), oauthClientId: "c".repeat(24),
    approvedBy: "member-uid", subject: {memberUid: "member-uid", organizerId: "org-one", scope}});
  const check = (now: string) => requireLiveMember({db: f.deps.db, accountOf: f.deps.accountOf,
    grant: grant("events:read people:read"), current: async () => grant(now)});
  assert.equal((await check("events:read people:read")).subject.memberUid, "member-uid");
  await assert.rejects(check("events:read"), /has just changed/u);
});

test("a request to message guests can't be approved once the agent may not ask", async () => {
  const f = fixture();
  const agent = await connect(f, ["messages:write", "events:read"]);
  const connectionId = await connectionOf(f);
  await mcp(f, agent.access_token, "tools/call", {name: "ask_for_approval", arguments: {
    tool: "message_event_update", input: {eventId: "event-one", body: "Doors open at 7."}, previewHash: HASH}});
  const [approval] = (await listAgentApprovals(f.deps, "member-uid")).approvals;
  const approve = () => decideAgentApproval(f.deps, {auth: {uid: "member-uid", token: {}}, data: {},
    rawRequest: {headers: {}}} as unknown as CallableRequest<unknown>, "member-uid",
  {approvalId: approval.approvalId, decision: "approve", surface: "website", previewHash: approval.previewHash});
  const blocked = (on: boolean) => setAgentAppBlock(f.deps, "staff-uid", {appKey: APP, blocked: on, reason: "Checking."});
  await blocked(true);
  assert.deepEqual((await listAgentApprovals(f.deps, "member-uid")).approvals, []);
  await assert.rejects(approve(), /isn't waiting/u);
  await blocked(false);
  await updateAgentConnection(f.deps, "member-uid", {...OWN, connectionId, scopes: ["events:read"]});
  assert.deepEqual((await listAgentApprovals(f.deps, "member-uid")).approvals, []);
  const before = f.requests.length;
  await assert.rejects(approve(), /isn't waiting/u);
  assert.equal(f.requests.length, before);
});

test("blocking an app stops it everywhere at once, and unblocking brings it back", async () => {
  const f = fixture();
  const agent = await connect(f, ["events:read"]);
  const elsewhere = await connect(f, ["events:read"], "member-uid", "org-two");
  const other = await connect(f, ["events:read"], "owner-uid", "org-one", "https://other.example.test/cb");
  const {requestId} = await pending(f);
  await assert.rejects(setAgentAppBlock(f.deps, "staff-uid", {appKey: APP, blocked: true, reason: " "}), /Say why/u);
  const {block} = await setAgentAppBlock(f.deps, "staff-uid", {appKey: APP, blocked: true, reason: "It leaked answers."});
  assert.deepEqual(block, {reason: "It leaked answers.", blockedAt: NOW.toISOString()});

  for (const {access_token: token} of [agent, elsewhere]) {
    assert.equal((await mcp(f, token, "tools/list") as Data).error, "invalid_token");
  }
  assert.equal((await refresh(f, agent)).status, 403);
  // Registering again is no way around it, and an open request can't be answered.
  await assert.rejects(pending(f));
  await assert.rejects(readAgentConnection(f.deps, requestId), /isn't allowed to connect/u);
  assert.equal((await listAgentConnections(f.deps, "member-uid", "org-one")).organizers[0].agents[0].blocked, true);
  assert.ok(await toolNames(f, other.access_token));

  assert.deepEqual(await setAgentAppBlock(f.deps, "staff-uid", {appKey: APP, blocked: false}), {block: null});
  assert.ok(await toolNames(f, agent.access_token));
  assert.equal((await refresh(f, agent)).status, 200);
  const audit = f.db.children("adminAuditLogs").map(([, data]) => data as Data);
  assert.deepEqual(audit.map((entry) => entry.action).sort(), ["agentApps.block", "agentApps.unblock"]);
  // Repeating an answer changes and records nothing.
  await setAgentAppBlock(f.deps, "staff-uid", {appKey: APP, blocked: false});
  assert.equal(f.db.children("adminAuditLogs").length, 2);
});

test("staff see each app once, with counts and no organizer named", async () => {
  const f = fixture();
  await connect(f, ["events:read"]);
  await connect(f, ["events:read"], "owner-uid");
  await connect(f, ["events:read"], "member-uid", "org-two", "http://127.0.0.1:3334/cb", "Desk\u202e Helper");
  await setAgentAppBlock(f.deps, "staff-uid", {appKey: "someapp://", blocked: true, reason: "Unsafe."});
  const {apps, truncated} = await listAgentApps(f.deps);
  assert.equal(truncated, false);
  assert.deepEqual(apps.map(({appKey, names, connections, organizers, block}) =>
    [appKey, names, connections, organizers, block?.reason ?? null]), [
    ["someapp://", [], 0, 0, "Unsafe."],
    [APP, ["Example Agent"], 2, 1, null],
    ["localhost desk helper", ["Desk Helper"], 1, 1, null]]);
  assert.doesNotMatch(JSON.stringify(apps), /org-one|org-two|-uid/u);
});

test("an app is known by its website, then its own scheme, then its name on a computer", () => {
  const keys = (redirectUris: string[], clientName = "Example Agent") => agentAppKeys({redirectUris, clientName});
  assert.deepEqual(keys(["http://localhost:3000/cb", "someapp://auth/cb", "https://Agent.Example.test:8443/a",
    "https://agent.example.test./b"]), ["https://agent.example.test", "someapp://", "localhost example agent"]);
  assert.deepEqual(keys(["http://[::1]:9/cb", "https://localhost/cb"], "  Desk\n Helper "), ["localhost desk helper"]);
  assert.deepEqual(keys(["someapp:/cb"]), ["someapp://"]);
});

test("an agent loses what the owner turns off for its member", async () => {
  const f = fixture();
  const team = (permissions: string[]) => f.db.put("organizers/org-one", {
    ...f.db.get("organizers/org-one") as Data,
    hostPermissions: {"member-uid": permissions}});
  team(["events", "messages"]);
  const agent = await connect(f, ["events:read", "people:read"]);
  assert.ok((await toolNames(f, agent.access_token))?.includes("people_search"));
  team(["events"]);
  const names = await toolNames(f, agent.access_token);
  assert.ok(names?.includes("events_list"));
  assert.ok(!names?.includes("people_search"));
  const refused = await mcp(f, agent.access_token, "tools/call", {name: "people_search", arguments: {}});
  assert.equal(refused.result?.isError, true);
  await assert.rejects(connect(f, ["people:read"]), /what the owner lets you/u);
  await assert.rejects(connect(f, ["billing:read"]), /what the owner lets you/u);
});

test("the owner's limit on a host's agents holds on every call and after reconnecting", async () => {
  const f = fixture();
  const team = (agents?: string[]) => f.db.put("organizers/org-one", {
    ...f.db.get("organizers/org-one") as Data,
    hostPermissions: {"member-uid": ["events", "messages"]},
    hostAgentPermissions: agents ? {"member-uid": agents} : {}});
  team();
  const agent = await connect(f, ["events:read", "people:read"]);
  assert.ok((await toolNames(f, agent.access_token))?.includes("people_search"));
  team(["events"]);
  const names = await toolNames(f, agent.access_token);
  assert.ok(names?.includes("events_list"));
  assert.ok(!names?.includes("people_search"));
  const refused = await mcp(f, agent.access_token, "tools/call", {name: "people_search", arguments: {}});
  assert.equal(refused.result?.isError, true);
  await assert.rejects(connect(f, ["people:read"]), /what the owner lets you/u);
  const [mine] = (await listAgentConnections(f.deps, "owner-uid", "org-one")).organizers[0].agents;
  assert.deepEqual(mine.scopes.map((scope) => scope.id), ["events:read"]);
  // Switched off: the same agent can do nothing, and a new one can't be let in.
  team([]);
  const off = await mcp(f, agent.access_token, "tools/call", {name: "events_list", arguments: {}});
  assert.equal(off.result?.isError, true);
  await assert.rejects(connect(f, ["events:read"]), /what the owner lets you/u);
  assert.deepEqual((await listAgentConnections(f.deps, "member-uid", "org-one")).organizers[0].allowed, []);
  team();
  assert.ok((await toolNames(f, agent.access_token))?.includes("people_search"));
});
