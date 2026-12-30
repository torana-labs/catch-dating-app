import {seededRecord} from
  "../../../../platform/testing/storedRecord";
import assert from "node:assert/strict";
import {test} from "node:test";
import {listAgentActivity} from "./activity";
import {AGENT_ACTIVITY} from "../../../../platform/agentAccess/activity";
import {listAgentConnections} from "./connections";
import {connect, fixture, mcp, NOW, toolText, type Data} from
  "./doorTestFixtures";
import {CALLS_PER_MINUTE, EXPORTS_PER_DAY, PEOPLE_PER_DAY, readMeter,
  UNUSUAL_FLOOR} from "./limits";
import {revokeStrandedAgents, strandedAgents} from "./revocation";

// Every call an agent makes leaves one line, with no guest's data in it; the
// limits hold; and an agent stops with the person or organizer behind it.

const DAY = 24 * 60 * 60 * 1000;

const entries = (f: ReturnType<typeof fixture>) =>
  f.db.children(AGENT_ACTIVITY).map(([, data]) => data as Data);

async function connectionOf(f: ReturnType<typeof fixture>) {
  return (await listAgentConnections(f.deps, "member-uid", "org-one"))
    .organizers[0].agents[0].connectionId;
}

test("each call is logged with how it ended, never what was in it", async () => {
  const f = fixture();
  const {access_token: token} = await connect(f, ["drafts:write", "events:read"]);
  const input = {eventId: "event-one", links: [{label: "Private wording"}]};
  await mcp(f, token, "tools/call", {name: "promotion_create_kit", arguments: input});
  await mcp(f, token, "tools/call", {name: "apply_draft", arguments: {
    tool: "promotion_create_kit", input, previewHash: "a".repeat(64)}});
  await mcp(f, token, "tools/call", {name: "events_get", arguments: {eventId: "event-two"}});
  assert.deepEqual(entries(f).map((entry) => `${entry.action}:${entry.outcome}`).sort(),
    ["events.get:refused", "promotion.create-kit:previewed",
      "promotion.create-kit:saved"]);
  assert.doesNotMatch(JSON.stringify(entries(f)), /Private wording|\+91/u);
  // A tool the agent wasn't given isn't a call, so it isn't logged.
  await mcp(f, token, "tools/call", {name: "money_summary", arguments: {}});
  assert.equal(entries(f).length, 3);
});

test("the member and the owner see 30 days of it, a page at a time; nobody else does", async () => {
  const f = fixture();
  const {access_token: token} = await connect(f, ["events:read"]);
  const connectionId = await connectionOf(f);
  const read = () => mcp(f, token, "tools/call", {name: "events_list", arguments: {}});
  await read();
  await read();
  const input = {organizerId: "org-one", connectionId};
  const seeded = entries(f)[0];
  for (let index = 0; index < 30; index++) {
    const at = new Date(NOW.getTime() - (index + 1) * DAY);
    f.db.put(`${AGENT_ACTIVITY}/old-${index}`, {...seeded,
      activityId: `old-${index}`,
      at: (seeded.at as {constructor: {fromDate(date: Date): unknown}})
        .constructor.fromDate(at)});
  }
  const first = await listAgentActivity(f.deps, "owner-uid", input);
  assert.equal(first.entries.length, 25);
  const rest = await listAgentActivity(f.deps, "member-uid",
    {...input, cursor: first.nextCursor as string});
  // Two today and 29 days before; the one 30 days old is out.
  assert.equal(first.entries.length + rest.entries.length, 31);
  assert.equal(rest.nextCursor, null);
  assert.equal(new Set([...first.entries, ...rest.entries]
    .map((entry) => entry.activityId)).size, 31);
  await assert.rejects(listAgentActivity(f.deps, "stranger-uid", input),
    /can't manage it/u);
  await assert.rejects(listAgentActivity(f.deps, "member-uid",
    {...input, cursor: "nonsense"}), /first page/u);
});

test("a minute, a day of people and a day of files each have a limit", async () => {
  const f = fixture();
  const {access_token: token} = await connect(f, ["events:read"]);
  for (let index = 0; index < CALLS_PER_MINUTE; index++) {
    await mcp(f, token, "tools/call", {name: "events_list", arguments: {}});
  }
  const flooded = await mcp(f, token, "tools/call",
    {name: "events_list", arguments: {}});
  assert.match(toolText(flooded), /Too many calls/u);
  assert.equal(entries(f).length, CALLS_PER_MINUTE);

  const alerts: number[] = [];
  const meter = () => readMeter(f.deps, {familyId: "f".repeat(43),
    organizerId: "org-one", unusual: async (people) => {
      alerts.push(people);
    }}).meter;
  f.db.put("organizerAudienceSummaries/org-one", {contactCount: 300});
  await meter().people(300);
  assert.deepEqual(alerts, []);
  await meter().people(1);
  await meter().people(50);
  // Once a day, when it passes everyone the organizer has.
  assert.deepEqual(alerts, [301]);
  await assert.rejects(meter().people(PEOPLE_PER_DAY), /daily limit/u);
  for (let index = 0; index < EXPORTS_PER_DAY; index++) {
    await meter().exportFile();
  }
  await assert.rejects(meter().exportFile(), /daily limit/u);
  f.deps.now = () => new Date(NOW.getTime() + DAY);
  await meter().exportFile();
  assert.ok(UNUSUAL_FLOOR < 300);
});

test("a suspended account and a suspended organizer stop an agent at once", async () => {
  const f = fixture();
  const {access_token: token} = await connect(f, ["events:read"]);
  const read = async () => mcp(f, token, "tools/call",
    {name: "events_list", arguments: {}});
  f.disabled.add("member-uid");
  assert.match(toolText(await read()), /can't use their account/u);
  f.disabled.clear();
  assert.notEqual((await read()).result?.isError, true);
  const organizer = f.db.get("organizers/org-one") as Data;
  f.db.put("organizers/org-one", seededRecord("organizers/org-one", {...organizer,
    publicPage: {...(organizer.publicPage as Data | undefined),
      publishStatus: "suppressed"}}));
  assert.match(toolText(await read()), /suspended/u);
  await assert.rejects(connect(f, ["events:read"]), /suspended/u);
  // An organizer whose page was never published isn't suspended.
  f.db.put("organizers/org-one", seededRecord("organizers/org-one", {...organizer,
    publicPage: {...(organizer.publicPage as Data | undefined),
      publishStatus: "draft"}}));
  assert.notEqual((await read()).result?.isError, true);
});

test("leaving the team kills an agent's tokens for good, and only theirs", async () => {
  const f = fixture();
  await connect(f, ["events:read"]);
  await connect(f, ["events:read"], "owner-uid");
  await connect(f, ["events:read"], "member-uid", "org-two");
  const live = () => f.db.children("agentOAuthGrants")
    .filter(([, grant]) => grant.revoked === false && grant.used === false)
    .map(([, grant]) => `${grant.memberUid}@${grant.organizerId}`);
  const before = f.db.get("organizers/org-one") as Data;
  const after = {...before, hostUserIds: ["owner-uid"]};
  const left = strandedAgents(before, after);
  assert.deepEqual(left, new Set(["member-uid"]));
  assert.equal(strandedAgents(before, {...before, name: "New name"}), null);
  assert.equal(strandedAgents(undefined, before), null);
  assert.equal(strandedAgents(before, undefined), "everyone");
  assert.equal(strandedAgents(before, {...before,
    publicPage: {publishStatus: "removed"}}), "everyone");

  // They were already back on the team when this ran: it still ends the agent.
  assert.ok(await revokeStrandedAgents(f.deps.db, "org-one", left!, NOW) > 0);
  assert.deepEqual([...new Set(live())].sort(),
    ["member-uid@org-two", "owner-uid@org-one"]);
  assert.equal(await revokeStrandedAgents(f.deps.db, "org-one", left!, NOW), 0);
  // An agent connected after they came back isn't touched by a late retry.
  f.deps.now = () => new Date(NOW.getTime() + 1000);
  await connect(f, ["events:read"]);
  assert.equal(await revokeStrandedAgents(f.deps.db, "org-one", left!, NOW), 0);
  assert.ok(live().includes("member-uid@org-one"));
  await revokeStrandedAgents(f.deps.db, "org-one", "everyone", f.deps.now());
  assert.deepEqual([...new Set(live())], ["member-uid@org-two"]);
});

test("a refused agent that keeps calling can't fill the log", async () => {
  const f = fixture();
  const {access_token: token} = await connect(f, ["events:read"]);
  f.disabled.add("member-uid");
  for (let index = 0; index < 70; index++) {
    await mcp(f, token, "tools/call", {name: "events_list", arguments: {}});
  }
  assert.equal(entries(f).length, 60);
});
