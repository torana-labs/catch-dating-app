import assert from "node:assert/strict";
import test from "node:test";
import type {OrganizerDocument} from "../generated/firestoreAdminTypes";
import {asAgentOf} from "./agentActor";
import {
  agentPermissionsOf,
  agentScopeAllowed,
  nextHostPermissions,
  organizerCan,
  organizerPermissions,
  organizerPermissionsOf,
} from "./organizerPermissions";

const team = (hostPermissions?: Record<string, string[]>) => ({
  ownerUserId: "owner", hostUserId: "owner",
  hostUserIds: ["owner", "door", "new"],
  ...(hostPermissions ? {hostPermissions} : {}),
}) as unknown as OrganizerDocument;

test("the owner can do everything, whatever the map says", () => {
  assert.deepEqual(organizerPermissionsOf(team({owner: []}), "owner"),
    [...organizerPermissions]);
});

test("a host can do only what is named for them", () => {
  const organizer = team({door: ["door"]});
  assert.equal(organizerCan(organizer, "door", "door"), true);
  assert.equal(organizerCan(organizer, "door", "money"), false);
  assert.equal(organizerCan(organizer, "door", ["events", "door"]), true);
  assert.equal(organizerCan(organizer, "door", "member"), true);
});

test("a host with no entry can do nothing but is on the team", () => {
  const organizer = team({door: ["door"]});
  assert.deepEqual(organizerPermissionsOf(organizer, "new"), []);
  assert.equal(organizerCan(organizer, "new", "member"), true);
});

test("someone off the team can do nothing, even when named", () => {
  const organizer = team({gone: ["money"]});
  assert.deepEqual(organizerPermissionsOf(organizer, "gone"), []);
  assert.equal(organizerCan(organizer, "gone", "member"), false);
  assert.equal(organizerCan(organizer, "", "member"), false);
  assert.equal(organizerCan(team({}), "constructor", "events"), false);
});

test("hosts from before permissions lose money and contact details", () => {
  assert.deepEqual(organizerPermissionsOf(team(), "door"),
    ["events", "door", "page", "guests", "messages"]);
});

test("contact details and messages bring guests; unknown names go", () => {
  assert.deepEqual(organizerPermissionsOf(
    team({door: ["messages", "everything"]}), "door"), ["guests", "messages"]);
});

test("a team change writes every host and never the owner", () => {
  const before = team();
  const after = {...before, hostUserIds: ["owner", "door", "added"]} as
    OrganizerDocument;
  assert.deepEqual(nextHostPermissions(before, after, {added: ["door"]}), {
    door: ["events", "door", "page", "guests", "messages"],
    added: ["door"],
  });
  assert.deepEqual(nextHostPermissions(before, after).added, []);
});

test("an agent gets some or all of what its host has, never more", () => {
  const limited = (limit?: string[]) => ({...team({door: ["events", "sales"]}),
    ...(limit ? {hostAgentPermissions: {door: limit, owner: []}} : {}),
  }) as unknown as OrganizerDocument;
  assert.deepEqual(agentPermissionsOf(limited(), "door"), ["events", "sales"]);
  assert.deepEqual(agentPermissionsOf(limited(["events", "money"]), "door"),
    ["events"]);
  assert.deepEqual(agentPermissionsOf(limited([]), "door"), []);
  assert.equal(agentScopeAllowed(limited(["events"]), "door", "money:read"),
    false);
  // A stray entry never limits the owner's own agents.
  assert.equal(agentScopeAllowed(limited([]), "owner", "money:read"), true);
});

test("only the agent's own call is limited, not the host's", async () => {
  const organizer = {...team({door: ["events"], new: ["events"]}),
    hostAgentPermissions: {door: [], new: []}} as unknown as OrganizerDocument;
  assert.equal(organizerCan(organizer, "door", "events"), true);
  await asAgentOf("door", async () => {
    await Promise.resolve();
    assert.equal(organizerCan(organizer, "door", "events"), false);
    assert.equal(organizerCan(organizer, "door", "member"), true);
    // Another host's rights read during the call are still their own.
    assert.equal(organizerCan(organizer, "new", "events"), true);
  });
  assert.equal(organizerCan(organizer, "door", "events"), true);
});
