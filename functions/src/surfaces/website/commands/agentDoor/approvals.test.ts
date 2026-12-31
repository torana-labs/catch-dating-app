import assert from "node:assert/strict";
import {test} from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {
  answerPlanRequests, decideAgentApproval, listAgentApprovals, type ApprovalView,
} from "./approvals";
import {disconnectAgent, listAgentConnections} from "./connections";
import {connect, fixture, mcp, NOW, toolText, type Data} from
  "./doorTestFixtures";

// What an agent may ask for but never do: a message to guests waits for the
// member who connected the agent, against the exact preview they saw.

const HASH = "a".repeat(64);
const NEXT = "b".repeat(64);
const INPUT = {eventId: "event-one", body: "Doors open at 7."};
const HOUR = 60 * 60 * 1000;

/** The door with a message command whose preview and answer tests control. */
async function messenger() {
  const f = fixture();
  const command = {hash: HASH, applied: [] as Data[],
    fail: null as HttpsError | null};
  f.deps.handlers = {...f.deps.handlers, prepareEventUpdate: async (request) => {
    const data = request.data as Data;
    const response = {commandId: "message.event-update", effects: [], next: [],
      previewHash: command.hash, receiptId: null, result: {},
      summary: {headline: "Update to 12 guests", lines: ["Text: Doors open at 7."]}};
    if (data.mode === "preview") return {...response, status: "previewed"};
    if (command.fail) throw command.fail;
    if ((data.confirm as Data).previewHash !== command.hash) {
      throw new HttpsError("aborted", "Changed.",
        {reason: "changed_since_preview"});
    }
    command.applied.push({...data, uid: request.auth?.uid});
    return {...response, status: "applied"};
  }};
  const agent = await connect(f, ["messages:write"]);
  const tool = (name: string, args: Data) =>
    mcp(f, agent.access_token, "tools/call", {name, arguments: args});
  const ask = (previewHash = HASH, input: Data = INPUT) =>
    tool("ask_for_approval", {tool: "message_event_update", input, previewHash});
  const decide = (approval: Pick<ApprovalView, "approvalId" | "previewHash">,
    decision: "approve" | "decline" = "approve", uid = "member-uid") =>
    decideAgentApproval(f.deps, {auth: {uid, token: {}}, data: {},
      rawRequest: {headers: {}}} as unknown as CallableRequest<unknown>, uid,
    {approvalId: approval.approvalId, decision, surface: "website",
      previewHash: approval.previewHash});
  const waiting = async (uid = "member-uid") =>
    (await listAgentApprovals(f.deps, uid)).approvals;
  return {f, agent, command, tool, ask, decide, waiting};
}

test("an agent asks, and only the member who connected it can send, once", async () => {
  const m = await messenger();
  const tools = (await mcp(m.f, m.agent.access_token, "tools/list")).result
    ?.tools as Array<{name: string}>;
  assert.deepEqual(tools.map((tool) => tool.name),
    ["message_event_update", "ask_for_approval", "approvals_status",
      "report_missing_feature"]);
  const asked = (await m.ask()).result?.structuredContent as Data;
  assert.equal(asked.status, "pending");
  assert.match(String(asked.approveUrl), /\/host\/agents\/\?approval=ap_/u);
  assert.deepEqual(m.f.notices, [{kind: "approvalAsked",
    organizerId: "org-one", memberUid: "member-uid",
    agentName: "Example Agent"}]);
  assert.equal(m.command.applied.length, 0);

  // Not the organizer's owner, who didn't connect this agent.
  assert.deepEqual(await m.waiting("owner-uid"), []);
  const [approval] = await m.waiting();
  assert.equal(approval.summary.headline, "Update to 12 guests");
  await assert.rejects(m.decide(approval, "approve", "owner-uid"),
    /isn't waiting/u);

  const done = await m.decide(approval);
  assert.equal(done.status, "approved");
  const [sent] = m.command.applied;
  assert.equal(sent.uid, "member-uid");
  assert.equal(sent.surface, "website");
  assert.deepEqual(sent.input, INPUT);
  assert.equal(sent.idempotencyKey, approval.approvalId);
  await assert.rejects(m.decide(approval), /isn't waiting/u);
  assert.equal(m.command.applied.length, 1);
  assert.deepEqual(await m.waiting(), []);
  const status = (await m.tool("approvals_status", {})).result
    ?.structuredContent as {approvals: Data[]};
  assert.equal(status.approvals[0].status, "approved");
});

test("no tool lets an agent send a message itself", async () => {
  const m = await messenger();
  const applied = await m.tool("apply_draft", {tool: "message_event_update",
    input: INPUT, previewHash: HASH});
  assert.match(toolText(applied), /ask_for_approval/u);
  const drafter = await connect(m.f, ["drafts:write"]);
  const asked = await mcp(m.f, drafter.access_token, "tools/call",
    {name: "ask_for_approval", arguments: {tool: "message_event_update",
      input: INPUT, previewHash: HASH}});
  assert.match(toolText(asked), /needs approval/u);
  assert.equal(m.command.applied.length, 0);
});

test("a changed guest list stops the send and shows the new preview", async () => {
  const m = await messenger();
  await m.ask();
  const [approval] = await m.waiting();
  m.command.hash = NEXT;
  const changed = await m.decide(approval);
  assert.equal(changed.status, "changed");
  assert.equal(changed.approval.previewHash, NEXT);
  assert.equal(m.command.applied.length, 0);
  // The old preview is no longer an answer; the new one is.
  assert.equal((await m.decide(approval)).status, "changed");
  assert.equal((await m.decide(changed.approval)).status, "approved");
  // An agent can't ask with a preview that is out of date either.
  assert.match(toolText(await m.ask(HASH)), /changed since your preview/u);
});

test("a refused send waits again, and one that already started stays approved", async () => {
  const m = await messenger();
  await m.ask();
  const [approval] = await m.waiting();
  m.command.fail = new HttpsError("resource-exhausted", "Too many updates.",
    {reason: "send_limit_reached"});
  await assert.rejects(m.decide(approval), /Too many updates/u);
  assert.equal((await m.waiting())[0].status, "pending");
  m.command.fail = new HttpsError("failed-precondition", "It didn't finish.",
    {reason: "send_unfinished"});
  await assert.rejects(m.decide(approval), /didn't finish/u);
  assert.equal((await m.waiting())[0].status, "approving");
  await assert.rejects(m.decide(approval, "decline"), /approved this already/u);
  m.command.fail = null;
  assert.equal((await m.decide(approval)).status, "approved");
});

test("a request ends after 24 hours, when declined, and when its agent or member goes", async () => {
  const m = await messenger();
  await m.ask();
  const [first] = await m.waiting();
  assert.equal((await m.decide(first, "decline")).status, "declined");
  await assert.rejects(m.decide(first), /isn't waiting/u);

  await m.ask();
  const [second] = await m.waiting();
  m.f.deps.now = () => new Date(NOW.getTime() + 24 * HOUR);
  assert.deepEqual(await m.waiting(), []);
  await assert.rejects(m.decide(second), /isn't waiting/u);

  m.f.deps.now = () => NOW;
  const organizer = m.f.db.get("organizers/org-one") as Data;
  m.f.db.put("organizers/org-one", {...organizer,
    hostUserIds: ["owner-uid"]});
  await assert.rejects(m.decide(second), /isn't waiting/u);
  m.f.db.put("organizers/org-one", organizer);
  const [agent] = (await listAgentConnections(m.f.deps, "member-uid",
    "org-one")).organizers[0].agents;
  await disconnectAgent(m.f.deps, "member-uid", {organizerId: "org-one",
    connectionId: agent.connectionId});
  assert.deepEqual(await m.waiting(), []);
  await assert.rejects(m.decide(second), /isn't waiting/u);
  assert.equal(m.command.applied.length, 0);
});

test("a request goes when the owner stops the host's agents from messaging", async () => {
  const m = await messenger();
  await m.ask();
  const [approval] = await m.waiting();
  const organizer = m.f.db.get("organizers/org-one") as Data;
  m.f.db.put("organizers/org-one", {...organizer,
    hostAgentPermissions: {"member-uid": ["events"]}});
  await assert.rejects(m.decide(approval), /isn't waiting/u);
  assert.equal(m.command.applied.length, 0);
  m.f.db.put("organizers/org-one", organizer);
  assert.equal((await m.decide(approval)).status, "approved");
});

test("asking twice waits once, and 20 requests is the most that wait", async () => {
  const m = await messenger();
  await m.ask();
  await m.ask();
  assert.equal((await m.waiting()).length, 1);
  assert.equal(m.f.notices.length, 1);
  for (let index = 1; index < 20; index++) {
    await m.ask(HASH, {...INPUT, body: `Update ${index}`});
  }
  assert.match(toolText(await m.ask(HASH, {...INPUT, body: "One more"})),
    /already wait/u);
  assert.equal((await m.waiting()).length, 20);
});

test("while an approved send hasn't finished, asking again gives the same request back", async () => {
  const m = await messenger();
  await m.ask();
  const [approval] = await m.waiting();
  m.command.fail = new HttpsError("internal", "It stopped.");
  await assert.rejects(m.decide(approval), /stopped/u);
  const again = (await m.ask()).result?.structuredContent as Data;
  assert.deepEqual([again.approvalId, again.status], [approval.approvalId, "approving"]);
  assert.equal((await m.waiting()).length, 1);
  // It can still be finished a day after it was first asked for.
  m.f.deps.now = () => new Date(NOW.getTime() + 23 * HOUR);
  await assert.rejects(m.decide(approval), /stopped/u);
  m.f.deps.now = () => new Date(NOW.getTime() + 25 * HOUR);
  m.command.fail = null;
  assert.equal((await m.decide(approval)).status, "approved");
});

test("a refusal after an earlier attempt never says nothing was sent", async () => {
  const m = await messenger();
  await m.ask();
  const [approval] = await m.waiting();
  m.command.fail = new HttpsError("internal", "It stopped.");
  await assert.rejects(m.decide(approval), /stopped/u);
  for (const code of ["resource-exhausted", "permission-denied", "not-found"] as const) {
    m.command.fail = new HttpsError(code, "Not now.");
    await assert.rejects(m.decide(approval), /Not now/u);
    assert.equal((await m.waiting())[0].status, "approving", code);
    await assert.rejects(m.decide(approval, "decline"), /approved this already/u);
  }
});

test("a second click while the first is sending is turned away", async () => {
  const m = await messenger();
  await m.ask();
  const [approval] = await m.waiting();
  const send = m.f.deps.handlers.prepareEventUpdate;
  let second: unknown;
  m.f.deps.handlers = {...m.f.deps.handlers, prepareEventUpdate: async (request) => {
    second = await m.decide(approval).catch((error) => error);
    return send(request);
  }};
  assert.equal((await m.decide(approval)).status, "approved");
  assert.equal(((second as HttpsError).details as Data).reason, "send_in_progress");
  assert.equal(m.command.applied.length, 1);
});

test("a disabled account can't approve, and leftover tokens don't hide a request", async () => {
  const m = await messenger();
  await m.ask();
  const [path, grant] = Object.entries(Object.fromEntries(m.f.db.children("agentOAuthGrants")))
    .find(([, data]) => (data as Data).kind === "access") as [string, Data];
  for (let index = 0; index < 12; index++) {
    m.f.db.put(`agentOAuthGrants/0${index}${path}`, {...grant, expiresAt: Timestamp.fromMillis(NOW.getTime() - HOUR)});
  }
  const [approval] = await m.waiting();
  m.f.disabled.add("member-uid");
  await assert.rejects(m.decide(approval), /isn't waiting/u);
  m.f.disabled.clear();
  assert.equal((await m.decide(approval)).status, "approved");
});

test("an agent asks for a saved plan's approval, and only the person's yes runs it", async () => {
  const f = fixture();
  const ran: Array<Data & {uid?: string}> = [];
  f.deps.handlers = {...f.deps.handlers, approveEventPlan: async (request) => {
    const data = request.data as Data;
    ran.push({...data, uid: request.auth?.uid});
    return {commandId: "event.approve-plan", effects: [], next: [],
      previewHash: HASH, receiptId: null, result: {},
      status: data.mode === "preview" ? "previewed" : "applied",
      summary: {headline: "Approving makes it public.", lines: []}};
  }};
  const agent = await connect(f, ["drafts:write"]);
  const tool = (name: string, args: Data) =>
    mcp(f, agent.access_token, "tools/call", {name, arguments: args});
  const listed = (await mcp(f, agent.access_token, "tools/list")).result
    ?.tools as Array<{name: string}>;
  assert.ok(!listed.some(({name}) => name.includes("approve_plan")));
  const input = {eventId: "event-one"};
  const ask = (previewHash: string) => tool("ask_for_approval",
    {tool: "event_plan", input, previewHash});

  // The draft's own hash shows what approving does, and asks nothing yet.
  assert.match(toolText(await ask(NEXT)), /Nothing was asked yet/u);
  assert.equal((await listAgentApprovals(f.deps, "member-uid")).approvals.length, 0);
  // The whole plan has its own page, and the person's list links there too.
  assert.match(toolText(await ask(HASH)), /\/host\/events\/review\/\?eventId=event-one/u);
  const [waiting] = (await listAgentApprovals(f.deps, "member-uid")).approvals;
  assert.equal(waiting.eventId, "event-one");
  assert.ok(ran.every(({mode}) => mode === "preview"));

  // Saving a draft never reaches the approval's command.
  await tool("apply_draft", {tool: "event_plan", input, previewHash: HASH});
  assert.ok(ran.every(({mode}) => mode === "preview"));

  await decideAgentApproval(f.deps, {auth: {uid: "member-uid", token: {}},
    data: {}, rawRequest: {headers: {}}} as unknown as CallableRequest<unknown>,
  "member-uid", {approvalId: waiting.approvalId, decision: "approve",
    surface: "website", previewHash: waiting.previewHash});
  const applied = ran.filter(({mode}) => mode === "apply");
  assert.equal(applied.length, 1);
  assert.equal(applied[0].uid, "member-uid");
  assert.equal(applied[0].surface, "website");
  assert.deepEqual(applied[0].confirm,
    {commandId: "event.approve-plan", previewHash: HASH});
  assert.deepEqual(applied[0].input, {...input, organizerId: "org-one"});
});

test("approving a plan on its own page answers the agent's request for it, and no other", async () => {
  const f = fixture();
  f.db.put("events/event-three", {organizerId: "org-one"});
  f.deps.handlers = {...f.deps.handlers, approveEventPlan: async () => ({commandId: "event.approve-plan", effects: [],
    next: [], previewHash: HASH, receiptId: null, result: {}, status: "previewed",
    summary: {headline: "Approving makes it public.", lines: []}})};
  const agent = await connect(f, ["drafts:write"]);
  const tool = (name: string, args: Data) =>
    mcp(f, agent.access_token, "tools/call", {name, arguments: args});
  for (const eventId of ["event-one", "event-three"]) {
    await tool("ask_for_approval", {tool: "event_plan", input: {eventId}, previewHash: HASH});
  }
  const waiting = async () => (await listAgentApprovals(f.deps, "member-uid")).approvals.map(({eventId}) => eventId);
  await answerPlanRequests(f.deps, "owner-uid", {organizerId: "org-one", eventId: "event-one"});
  await answerPlanRequests(f.deps, "member-uid", {organizerId: "org-two", eventId: "event-one"});
  assert.deepEqual((await waiting()).sort(), ["event-one", "event-three"]);
  await answerPlanRequests(f.deps, "member-uid", {organizerId: "org-one", eventId: "event-one"});
  assert.deepEqual(await waiting(), ["event-three"]);
  const status = JSON.parse(toolText(await tool("approvals_status", {}))) as {approvals: Array<{status: string}>};
  assert.deepEqual(status.approvals.map((item) => item.status).sort(), ["approved", "pending"]);
});
