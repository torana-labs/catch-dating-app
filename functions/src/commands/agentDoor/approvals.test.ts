/* eslint-disable max-len */
import assert from "node:assert/strict";
import {test} from "node:test";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {
  decideAgentApproval, listAgentApprovals, type ApprovalView,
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
    ["message_event_update", "ask_for_approval", "approvals_status"]);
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
  assert.match(toolText(applied), /draft tool/u);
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
