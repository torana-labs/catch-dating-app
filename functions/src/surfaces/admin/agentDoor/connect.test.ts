import assert from "node:assert/strict";
import {test} from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {
  startConnection, type StartedConnection,
} from "../../../domain/sales/salesAssistant/assistantDoorTestSupport";
import type {AccessRequest} from "../../../domain/sales/salesAssistant/access";
import {listAssistantConnections} from "../../../domain/sales/salesAssistant/connections";
import type {AssistantGatewayDeps} from "../../../domain/sales/salesAssistant/gateway";
import {salesAssistant} from "../../../entries/salesAssistant/wiring/http";
import {handleMcp, type McpDeps} from "../../../domain/sales/salesAssistant/mcp";
import {
  readConnectionRequest, type StaffCaller,
} from "../../../domain/sales/salesAssistant/oauth";
import {activityPage} from "../../../platform/agentAccess/activity";
import type {AdminRoleClaim} from "../../../platform/access/adminAuth";
import {ADMIN_AGENT_TOOLS} from "../../../platform/generated/adminActionCatalog";
import {FakeFirestore, type FakeData} from
  "../../../platform/testing/fakeFirestore";
import {assistantActivity} from "./activity";
import {
  decideAdminApproval, listAdminApprovals, type AdminApprovalView,
} from "./approvals";
import {ADMIN_AGENT_CALLABLES} from "../../../entries/admin/wiring/agentCallables";
import type {AdminCallable} from "./callables";
import {
  answerConnection, decideConnectRequest, listConnectRequests,
  updateAssistant, waitingConnections,
} from "./connect";
import {adminSession} from "./session";

// Any staff member may connect an assistant. It gets nothing until an Owner
// says yes, never more than its person has, and never anybody else's hosts.

type Data = Record<string, unknown>;
const HOST = "admin.example.test";
const NOW = new Date("2026-12-23T10:00:00.000Z");
const CHANGED = /has changed/u;

/** An Admin team: one Owner, one support person, one in Sales. */
function team() {
  const store = new FakeFirestore({
    "organizers/host-mine": {name: "Example Run Club"},
    "organizerSalesAccounts/host-mine": {organizerId: "host-mine",
      assignedOwnerUid: "seller", classification: "sales_private"},
    "organizerSalesAccounts/host-other": {organizerId: "host-other",
      assignedOwnerUid: "owner", classification: "sales_private"},
  });
  const db = store as unknown as FirebaseFirestore.Firestore;
  const roles: Record<string, AdminRoleClaim[]> = {owner: ["adminOwner"],
    helper: ["support"], seller: ["salesStaff"], other: ["support"]};
  const accounts: string[] = [];
  const getUser = async (uid: string) => ({disabled: false,
    displayName: roles[uid] ? `Example ${uid}` : undefined,
    customClaims: Object.fromEntries((roles[uid] ?? [])
      .map((role) => [role, true]))});
  let at = NOW.getTime();
  const now = () => new Date(at++);
  const deps = {db, now, getUser, allowedHosts: [HOST],
    ensureAccount: async (uid: string) => {
      accounts.push(uid);
    }};
  const as = (uid: string): StaffCaller => ({uid, roles: roles[uid]});
  const ran: Array<{action: string; organizerIds?: readonly string[]}> = [];
  const callables = Object.fromEntries(Object.keys(ADMIN_AGENT_CALLABLES)
    .map((name) => [name, async (): Promise<AdminCallable> => ({
      run: async () => ({ran: name})})]));
  const sales = async (_db: unknown, principal: {
    organizerIds?: readonly string[]}, action: string) => {
    ran.push({action, organizerIds: principal.organizerIds});
    return {items: []};
  };
  const door: McpDeps = {db, now, getUser, allowedHosts: [HOST],
    verifyIdToken: async () => {
      throw new Error("the MCP door never reads Firebase ID tokens");
    },
    executeRead: sales as AssistantGatewayDeps["executeRead"],
    executeAction: sales as AssistantGatewayDeps["executeAction"],
    adminTools: (connection) => adminSession({db, now, getUser,
      callables, ...connection}, connection.clientId)};
  const rows = (prefix: string): Array<[string, FakeData]> =>
    store.paths(prefix).map((path) => [path, store.get(path) ?? {}]);
  return {store, db, deps, roles, accounts, as, ran, door, rows, callables,
    start: () => startConnection(deps),
    ask: async (uid: string, access: AccessRequest) => {
      const started = await startConnection(deps);
      return {started, answer: await answerConnection(deps, as(uid),
        {requestId: started.requestId, decision: "approve", access})};
    },
    approve: (view: AdminApprovalView, uid = "owner") =>
      decideConnectRequest(deps, uid, {approvalId: view.approvalId,
        decision: "approve", previewHash: view.previewHash})};
}
type Team = ReturnType<typeof team>;

/** Connects an assistant for someone, through the Owner when it has to. */
async function connected(t: Team, uid: string, access: AccessRequest) {
  const first = await t.ask(uid, access);
  let {redirectUrl} = first.answer;
  let {started} = first;
  if (!redirectUrl) {
    const [view] = await listConnectRequests(t.deps);
    assert.equal((await t.approve(view)).status, "approved");
    started = await t.start();
    const {assistants} = await readConnectionRequest(t.deps, t.as(uid),
      started.requestId);
    ({redirectUrl} = await answerConnection(t.deps, t.as(uid),
      {requestId: started.requestId, decision: "approve",
        clientId: assistants[0].clientId}));
  }
  return client(t, started, String(redirectUrl));
}

async function client(t: Team, started: StartedConnection,
  redirectUrl: string) {
  const token = await started.redeem(redirectUrl);
  const rpc = async (method: string, params: Data = {}) => {
    const request = started.call("POST", "/mcp", {token,
      body: {jsonrpc: "2.0", id: 1, method, params}});
    assert.equal(await handleMcp(request.req, request.res, t.door), true);
    return (request.reply.body as {result: Data}).result;
  };
  return {
    names: async () => ((await rpc("tools/list")).tools as
      Array<{name: string}>).map(({name}) => name),
    tool: (name: string, args: Data = {}) =>
      rpc("tools/call", {name, arguments: args}),
  };
}

const live = (t: Team) => t.rows("assistantDelegations/")
  .map(([id, data]) => ({id, data}))
  .filter(({data}) => data.revoked === false);

test("a staff member's assistant waits for the Owner, then works as them",
  async () => {
    const t = team();
    const {answer} = await t.ask("helper",
      {permissions: [], adminPermissions: ["support.inbox"]});
    assert.deepEqual(answer, {redirectUrl: null, askedOwner: true});
    // Nothing exists until the Owner answers.
    assert.deepEqual([t.accounts, live(t), t.rows("assistantClients/")],
      [[], [], []]);
    assert.deepEqual((await waitingConnections(t.deps, "helper"))
      .map(({agentName}) => agentName), ["Example Assistant"]);
    const [view] = await listConnectRequests(t.deps);
    assert.equal(view.summary.headline,
      "Let Example Assistant act for Example helper");
    assert.deepEqual(view.rows.find(({label}) => label === "Their roles"),
      {label: "Their roles", value: "support"});
    // It isn't among what the helper's assistants ask, and they can't
    // answer it as if it were.
    const asked = {...t.deps, callables: t.callables};
    assert.deepEqual((await listAdminApprovals(asked, "helper")).approvals,
      []);
    await assert.rejects(decideAdminApproval(asked, {auth: {uid: "helper",
      token: {support: true}}, data: {}} as unknown as
      CallableRequest<unknown>, "helper", {approvalId: view.approvalId,
      decision: "approve", previewHash: view.previewHash}));
    // Nor can anyone who isn't an Owner now.
    await assert.rejects(t.approve(view, "helper"),
      /Current admin owner required/u);
    assert.deepEqual(live(t), []);

    assert.equal((await t.approve(view)).status, "approved");
    const [{data}] = live(t);
    assert.deepEqual([data.actorUid, data.issuedByUid, data.adminPermissions,
      data.allowedActions], ["helper", "owner", ["support.inbox"], []]);
    await assert.rejects(t.approve(view), /isn't waiting/u);
    assert.deepEqual(await waitingConnections(t.deps, "helper"), []);
  });

test("an assistant with no Sales access sees and does nothing in Sales",
  async () => {
    const t = team();
    const agent = await connected(t, "helper",
      {permissions: [], adminPermissions: ["support.inbox"]});
    const offered = ADMIN_AGENT_TOOLS.filter(({permission, roles}) =>
      permission === "support.inbox" && roles.includes("support"));
    assert.ok(offered.length > 0);
    assert.deepEqual((await agent.names())
      .filter((name) => name !== "approvals_status").sort(),
    offered.map(({name}) => name).sort());
    const refused = await agent.tool("outreach_status");
    assert.equal(refused.isError, true);
    assert.match(JSON.stringify(refused.content), /action_not_allowed/u);
    assert.deepEqual(t.ran, []);
  });

test("nobody asks for more than their own role has", async () => {
  const t = team();
  const beyond: Array<[string, AccessRequest]> = [
    ["helper", {permissions: [], adminPermissions: ["money.refunds"]}],
    ["helper", {permissions: [], adminPermissions: ["safety.cases"]}],
    ["helper", {permissions: ["records"]}],
    ["seller", {permissions: ["send"]}],
    ["seller", {permissions: ["records", "draft"]}],
    ["helper", {permissions: []}],
  ];
  for (const [uid, access] of beyond) {
    await assert.rejects(t.ask(uid, access), /role allows|at least one/u,
      JSON.stringify(access));
  }
  assert.deepEqual(t.rows("agentApprovals/"), []);
  // A role that ended while the request waited is refused at approval.
  await t.ask("helper",
    {permissions: [], adminPermissions: ["support.inbox"]});
  const [view] = await listConnectRequests(t.deps);
  t.roles.helper = ["safetyReviewer"];
  await assert.rejects(t.approve(view), /role allows/u);
  t.roles.helper = [];
  await assert.rejects(t.approve(view), /no longer works in Admin/u);
  assert.deepEqual(live(t), []);
});

test("the Owner approves what they saw, not what was asked later",
  async () => {
    const t = team();
    await connected(t, "helper",
      {permissions: [], adminPermissions: ["support.inbox"]});
    const [{id, data}] = live(t);
    const change = (adminPermissions: string[]) => updateAssistant(t.deps,
      t.as("helper"), {clientId: String(data.clientId), decision: "change",
        delegationId: id.split("/")[1],
        access: {permissions: [], adminPermissions}});
    assert.deepEqual(await change(["support.conversations"]),
      {expiresAt: null, askedOwner: true});
    const [seen] = await listConnectRequests(t.deps);
    await change(["support.inbox", "support.conversations"]);
    const stale = await t.approve(seen);
    assert.equal(stale.status, "changed");
    assert.deepEqual(live(t).map((entry) => entry.id), [id]);
    const views = await listConnectRequests(t.deps);
    assert.equal(views.length, 1, "asking again replaces what waits");
    assert.equal((await t.approve(views[0])).status, "approved");
    assert.deepEqual(live(t).map((entry) => entry.data.adminPermissions),
      [["support.inbox", "support.conversations"]]);
    // A request about access that has been replaced since is refused.
    await assert.rejects(change(["support.inbox"]), CHANGED);
  });

test("renewing never widens what an older delegation allows", async () => {
  const t = team();
  t.roles.operator = ["admin"];
  await connected(t, "operator", {permissions: ["send"]});
  const [{id, data}] = live(t);
  const renew = () => updateAssistant(t.deps, t.as("operator"), {
    clientId: String(data.clientId), delegationId: id.split("/")[1],
    decision: "renew"});
  // The Owner reads which hosts it covers, every host included.
  await renew();
  const [view] = await listConnectRequests(t.deps);
  assert.deepEqual(view.rows.find(({label}) => label === "Sales hosts"),
    {label: "Sales hosts", value: "Every host in Sales"});
  // One from before every-host access: only the outreach queue, no scope.
  await t.db.doc(id).set({...data, hostScope: "named", organizerIds: [],
    allowedActions: (data.allowedActions as string[])
      .filter((action) => action.startsWith("outreach."))});
  await assert.rejects(renew(), /Choose Change access instead/u);
  assert.equal(live(t).length, 1);
});

test("an assistant belongs to the person it acts for", async () => {
  const t = team();
  await connected(t, "helper",
    {permissions: [], adminPermissions: ["support.inbox"]});
  const [{id, data}] = live(t);
  const clientId = String(data.clientId);
  const delegationId = id.split("/")[1];
  const started = await t.start();
  const {requestId} = started;
  assert.deepEqual((await readConnectionRequest(t.deps, t.as("other"),
    requestId)).assistants, []);
  assert.deepEqual((await listAssistantConnections(t.deps, t.as("other")))
    .assistants, []);
  const attempts = [
    () => answerConnection(t.deps, t.as("other"),
      {requestId, decision: "approve", clientId}),
    () => answerConnection(t.deps, t.as("other"), {requestId,
      decision: "approve", clientId, access: {permissions: [],
        adminPermissions: ["support.inbox"]}}),
    // Not even the Owner takes over somebody else's.
    () => answerConnection(t.deps, t.as("owner"),
      {requestId, decision: "approve", clientId}),
    ...(["renew", "revoke"] as const).map((decision) => () =>
      updateAssistant(t.deps, t.as("other"),
        {clientId, delegationId, decision})),
    () => assistantActivity(t.deps, t.as("other"), {clientId}),
  ];
  for (const attempt of attempts) await assert.rejects(attempt());
  assert.deepEqual(live(t).map((entry) => entry.id), [id]);
  // Its person and the Owner see it, and either can end it.
  for (const uid of ["helper", "owner"]) {
    const [row] = (await listAssistantConnections(t.deps, t.as(uid)))
      .assistants;
    assert.deepEqual(row.person, {uid: "helper", name: "Example helper"});
    await assistantActivity(t.deps, t.as(uid), {clientId});
  }
  await updateAssistant(t.deps, t.as("helper"),
    {clientId, decision: "revoke"});
  assert.deepEqual(live(t), []);
});

test("a Sales person's assistant reaches only the hosts assigned to them now",
  async () => {
    const t = team();
    const agent = await connected(t, "seller", {permissions: ["records"]});
    assert.equal(live(t)[0].data.hostScope, "assigned");
    const names = await agent.names();
    for (const name of ["hosts_add", "leads_list", "outreach_next",
      "drafting_generate"]) assert.equal(names.includes(name), false, name);
    const mine = await agent.tool("hosts_get", {organizerId: "host-mine"});
    assert.notEqual(mine.isError, true, JSON.stringify(mine.content));
    assert.deepEqual(t.ran.at(-1),
      {action: "hosts.get", organizerIds: ["host-mine"]});
    const theirs = await agent.tool("hosts_get",
      {organizerId: "host-other"});
    assert.equal(theirs.isError, true);
    // Someone else took the host over: the next call is refused.
    await t.db.doc("organizerSalesAccounts/host-mine")
      .update({assignedOwnerUid: "owner"});
    const after = await agent.tool("hosts_get", {organizerId: "host-mine"});
    assert.equal(after.isError, true);
    assert.equal(t.ran.length, 1);
  });

test("the Owner's assistant has Sales and the rest of Admin as one list",
  async () => {
    const t = team();
    const everything = [...new Set(ADMIN_AGENT_TOOLS
      .map(({permission}) => permission))];
    const agent = await connected(t, "owner", {adminPermissions: everything,
      permissions: ["send", "draft", "demo", "records"]});
    const names = await agent.names();
    assert.equal(new Set(names).size, names.length, "every name is unique");
    assert.ok(names.includes("outreach_status"));
    assert.equal(ADMIN_AGENT_TOOLS.every(({name}) => names.includes(name)),
      true);
    const look = ADMIN_AGENT_TOOLS.find(({rule, inputSchema, permission}) =>
      rule === "look" && !permission.startsWith("sales.") &&
      !(inputSchema as {required?: string[]}).required?.length);
    assert.ok(look);
    await agent.tool("outreach_status");
    await agent.tool(look.name);
    const clientId = String(live(t)[0].data.clientId);
    const page = await activityPage(t.deps, {connectionId: clientId});
    const logged = JSON.stringify(page);
    // Both sides of the door leave the same trace.
    assert.match(logged, /outreach\.status/u);
    assert.ok(logged.includes(look.id), logged);
  });

test("the door holds every secret a tool that runs at once can need",
  async () => {
    const endpoint = (callable: unknown) => {
      const {secretEnvironmentVariables = [], timeoutSeconds} = (callable as
        {__endpoint: {secretEnvironmentVariables?: Array<{key: string}>;
          timeoutSeconds?: unknown}}).__endpoint;
      return {secrets: secretEnvironmentVariables.map(({key}) => key),
        seconds: typeof timeoutSeconds === "number" ? timeoutSeconds : 60};
    };
    // Declared by a callable that shares its handler with an action that
    // asks first. These paths never read the key.
    const spare: Record<string, string[]> = {
      "finance.manage-organizer-bills:list": ["RAZORPAY_KEY_SECRET"],
      "finance.manage-payment-issues:list": ["STRIPE_SECRET_KEY",
        "RAZORPAY_KEY_SECRET"],
      "sales.demo.GetSalesDemoInvitation": ["SALES_DEMO_GRANT_KEY"],
      "sales.demo.WithdrawSalesDemoBlueprint": ["SALES_DEMO_GRANT_KEY"],
    };
    const door = endpoint(salesAssistant);
    for (const tool of ADMIN_AGENT_TOOLS.filter(({rule}) => rule !== "ask")) {
      const needs = endpoint(await ADMIN_AGENT_CALLABLES[tool.callable]());
      assert.deepEqual(needs.secrets.filter((key) =>
        !door.secrets.includes(key) &&
        !spare[tool.id]?.includes(key)), [], tool.id);
      assert.ok(needs.seconds <= door.seconds || spare[tool.id], tool.id);
    }
  });
