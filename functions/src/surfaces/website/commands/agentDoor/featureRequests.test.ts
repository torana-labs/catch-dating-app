import assert from "node:assert/strict";
import test from "node:test";
import {connect, fixture, mcp, NOW, toolText, type Data} from
  "./doorTestFixtures";
import {listFeatureRequests} from "../../../admin/agentFeatureRequests";
import {AGENT_FEATURE_REQUESTS, REPORT_MISSING_FEATURE} from
  "./featureRequests";
import {REPORTS_PER_DAY} from "./limits";
import {seededRecord} from
  "../../../../platform/testing/storedRecord";

type Fixture = ReturnType<typeof fixture>;

const report = (f: Fixture, token: string, args: Data) =>
  mcp(f, token, "tools/call", {name: REPORT_MISSING_FEATURE, arguments: args});
const saved = async (f: Fixture) =>
  (await f.db.collection(AGENT_FEATURE_REQUESTS).get()).docs
    .map((doc) => doc.data() as Data);

test("any connection can report, without contact details", async () => {
  const f = fixture();
  const agent = await connect(f, ["events:read"]);
  const reply = await report(f, agent.access_token, {fit: "partly",
    request: "  Run a chess ladder. Reply to asha@example.com or " +
      "+91 98000 00001.  ", eventKind: "chess ladder",
    offered: "A quiz night with scores."});
  assert.equal((reply.result?.structuredContent as Data).reported, true);
  const [record] = await saved(f);
  assert.equal(record.request,
    "Run a chess ladder. Reply to [hidden] or [hidden].");
  assert.equal(record.organizerId, "org-one");
  assert.equal(record.agentName, "Example Agent");
  assert.equal(record.fit, "partly");
  assert.ok(!JSON.stringify(record).includes("member-uid"));

  // The activity log says a report was sent, never what it said.
  const [entry] = (await f.db.collection("agentDoorActivity").get()).docs
    .map((doc) => doc.data() as Data);
  assert.equal(entry.action, "feature.request");
  assert.equal(entry.outcome, "saved");
  assert.ok(!JSON.stringify(entry).includes("chess"));
});

test("the same report is kept once for each organizer", async () => {
  const f = fixture();
  const one = await connect(f);
  const two = await connect(f, ["drafts:write"], "member-uid", "org-two");
  const args = {fit: "nothing", request: "Run a knockout bracket."};
  await report(f, one.access_token, args);
  await report(f, one.access_token, args);
  await report(f, two.access_token, args);
  assert.deepEqual((await saved(f)).map((item) => item.organizerId).sort(),
    ["org-one", "org-two"]);
});

test("a report that isn't filled in is refused and not kept", async () => {
  const f = fixture();
  const {access_token: token} = await connect(f);
  for (const [args, why] of [
    [{fit: "nothing"}, /what the person wanted/u],
    [{fit: "nothing", request: "   "}, /1 to 1000/u],
    [{fit: "nothing", request: "x".repeat(1001)}, /1 to 1000/u],
    [{fit: "maybe", request: "A bracket"}, /nothing, partly, declined/u],
    [{fit: "nothing", request: "A bracket", organizerId: "org-two"},
      /Leave out organizerId/u],
  ] as Array<[Data, RegExp]>) {
    const reply = await report(f, token, args);
    assert.equal(reply.result?.isError, true);
    assert.match(toolText(reply), why);
  }
  assert.deepEqual(await saved(f), []);
});

test("one connection sends a limited number of reports a day", async () => {
  const f = fixture();
  const {access_token: token} = await connect(f);
  for (let index = 0; index < REPORTS_PER_DAY; index++) {
    const reply = await report(f, token,
      {fit: "nothing", request: `Request ${index}`});
    assert.notEqual(reply.result?.isError, true);
  }
  const over = await report(f, token, {fit: "nothing", request: "One more"});
  assert.match(toolText(over), /daily limit/u);
  assert.equal((await saved(f)).length, REPORTS_PER_DAY);
});

test("a disconnected member's agent can't report", async () => {
  const f = fixture();
  const {access_token: token} = await connect(f);
  f.disabled.add("member-uid");
  await report(f, token, {fit: "nothing", request: "A bracket"});
  assert.deepEqual(await saved(f), []);
});

test("the Owner reads reports newest first, a page at a time", async () => {
  const f = fixture();
  f.db.put("organizers/org-one", seededRecord("organizers/org-one", {name: "Harbor Lane Runners"}));
  const {Timestamp} = await import("firebase-admin/firestore");
  for (let index = 0; index < 27; index++) {
    const id = index.toString(16).padStart(64, "0");
    const path = `${AGENT_FEATURE_REQUESTS}/${id}`;
    f.db.put(path, seededRecord(path, {featureRequestId: id,
      organizerId: index === 26 ? "org-gone" : "org-one",
      agentName: "Example Agent", request: `Request ${index}`,
      eventKind: null, fit: "nothing", offered: null,
      at: Timestamp.fromMillis(NOW.getTime() + index * 1000)}));
  }
  const first = await listFeatureRequests(f.deps, {});
  assert.equal(first.requests.length, 25);
  assert.equal(first.requests[0].request, "Request 26");
  assert.equal(first.requests[0].organizerName, null);
  assert.equal(first.requests[1].organizerName, "Harbor Lane Runners");
  const second = await listFeatureRequests(f.deps,
    {cursor: first.nextCursor as string});
  assert.deepEqual(second.requests.map((item) => item.request),
    ["Request 1", "Request 0"]);
  assert.equal(second.nextCursor, null);
  await assert.rejects(listFeatureRequests(f.deps, {cursor: "f".repeat(64)}),
    /first page/u);
});
