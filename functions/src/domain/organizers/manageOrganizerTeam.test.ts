import assert from "node:assert/strict";
import test from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {FakeFirestore} from "../../platform/testing/fakeFirestore";
import {addOrganizerManagerHandler, removeOrganizerManagerHandler,
  setOrganizerHostPermissionsHandler, transferOrganizerOwnershipHandler} from
  "./manageOrganizerTeam";

type Row = Record<string, unknown>;
const everything = ["events", "door", "page", "guests", "contacts",
  "messages", "sales", "money"];

function team(organizer: Row = {}) {
  const profile = {displayName: "Kabir Rao", avatarUrl: null};
  const db = new FakeFirestore({
    "organizers/club-1": {ownerUserId: "owner", hostUserId: "owner",
      hostUserIds: ["owner", "host"], hostProfiles: [], ...organizer},
    "hostProfiles/host": profile, "hostProfiles/new": profile,
  });
  const deps = {firestore: () => db as unknown as
    FirebaseFirestore.Firestore};
  const call = (handler: (request: CallableRequest<unknown>,
    options: typeof deps) => Promise<unknown>, uid: string, data: Row) =>
    handler({auth: {uid, token: {}}, data: {organizerId: "club-1", ...data},
      rawRequest: {headers: {}}} as unknown as CallableRequest<unknown>, deps);
  const read = async (path: string) =>
    (await db.doc(path).get()).data() as Row | undefined;
  return {call,
    limits: async () =>
      (await read("organizers/club-1"))?.hostAgentPermissions,
    held: async () => (await read("organizers/club-1"))?.hostPermissions,
    rules: async (uid: string) => ((await read(
      `accessGrants/organizer__club-1__${uid}`))?.reach as Row | undefined)
      ?.organizerPermissions};
}
const refused = (promise: Promise<unknown>, code = "permission-denied") =>
  assert.rejects(promise, (error) => (error as {code?: string}).code === code);

test("a new host starts with nothing, or with what the owner chose",
  async () => {
    const f = team({hostPermissions: {host: ["door"]}});
    await f.call(addOrganizerManagerHandler, "owner", {uid: "new"});
    assert.deepEqual(await f.held(), {host: ["door"], new: []});
    assert.deepEqual(await f.rules("new"), []);
    assert.deepEqual(await f.rules("owner"), everything);

    const chosen = team({hostPermissions: {host: ["door"]}});
    await chosen.call(addOrganizerManagerHandler, "owner",
      {uid: "new", permissions: ["messages"]});
    assert.deepEqual(await chosen.held(),
      {host: ["door"], new: ["guests", "messages"]});
    // Adding someone already here keeps what they have.
    await chosen.call(addOrganizerManagerHandler, "owner", {uid: "host"});
    assert.deepEqual((await chosen.held() as Row).host, ["door"]);
    // An invite for them is refused and changes nothing.
    await refused(chosen.call(addOrganizerManagerHandler, "owner",
      {uid: "host", permissions: []}), "already-exists");
    assert.deepEqual((await chosen.held() as Row).host, ["door"]);
  });

test("the owner changes one host, and rules see it at once", async () => {
  const f = team();
  assert.deepEqual(await f.call(setOrganizerHostPermissionsHandler, "owner",
    {uid: "host", permissions: ["contacts", "door"], agentPermissions: null}),
  {permissions: ["door", "guests", "contacts"], agentPermissions: null});
  assert.deepEqual(await f.rules("host"), ["door", "guests", "contacts"]);
  await f.call(setOrganizerHostPermissionsHandler, "owner",
    {uid: "host", permissions: [], agentPermissions: null});
  assert.deepEqual(await f.held(), {host: []});
  assert.deepEqual(await f.rules("host"), []);
});

test("a team change leaves an untouched host's older app working", async () => {
  const f = team({hostUserIds: ["owner", "host", "leaving"]});
  // Adding and removing others writes everyone's list, but the rules' record
  // of an untouched host still names none, so their app still reads guests.
  await f.call(addOrganizerManagerHandler, "owner", {uid: "new"});
  await f.call(removeOrganizerManagerHandler, "owner", {uid: "leaving"});
  assert.deepEqual((await f.held() as Row).host,
    ["events", "door", "page", "guests", "messages"]);
  assert.equal(await f.rules("host"), undefined);
  assert.deepEqual(await f.rules("new"), []);
  // The owner's own choice for that host is named at once, and stays named.
  await f.call(setOrganizerHostPermissionsHandler, "owner",
    {uid: "host", permissions: ["door"], agentPermissions: null});
  assert.deepEqual(await f.rules("host"), ["door"]);
  const back = ["events", "door", "page", "guests", "messages"];
  await f.call(setOrganizerHostPermissionsHandler, "owner",
    {uid: "host", permissions: back, agentPermissions: null});
  await f.call(removeOrganizerManagerHandler, "owner", {uid: "new"});
  assert.deepEqual(await f.rules("host"), back);
});

test("no host changes permissions, not even their own", async () => {
  const f = team({hostPermissions: {host: everything}});
  const change = (uid: string, target: string, permissions = ["door"]) =>
    f.call(setOrganizerHostPermissionsHandler, uid,
      {uid: target, permissions, agentPermissions: null});
  await refused(change("host", "host"));
  await refused(change("stranger", "host"));
  await refused(change("owner", "owner"), "failed-precondition");
  await refused(change("owner", "stranger"), "not-found");
  await refused(change("owner", "host", ["everything"]), "invalid-argument");
});

test("leaving takes permissions along; a past owner keeps everything",
  async () => {
    const f = team({hostPermissions: {host: ["door"]}});
    await f.call(transferOrganizerOwnershipHandler, "owner", {uid: "host"});
    assert.deepEqual(await f.held(), {owner: everything});
    assert.deepEqual(await f.rules("host"), everything);
    await f.call(removeOrganizerManagerHandler, "host", {uid: "owner"});
    assert.deepEqual(await f.held(), {});
    assert.equal(await f.rules("owner"), undefined);
  });

test("the owner limits a host's agents without changing the host", async () => {
  const f = team({hostPermissions: {host: ["events", "money"]}});
  const set = (agentPermissions: string[] | null) =>
    f.call(setOrganizerHostPermissionsHandler, "owner",
      {uid: "host", permissions: ["events", "money"], agentPermissions});
  assert.deepEqual(await set(["events"]),
    {permissions: ["events", "money"], agentPermissions: ["events"]});
  assert.deepEqual(await f.limits(), {host: ["events"]});
  assert.deepEqual(await f.rules("host"), ["events", "money"]);
  await set([]);
  assert.deepEqual(await f.limits(), {host: []});
  await set(null);
  assert.deepEqual(await f.limits(), {});
  // It goes when the host leaves, or becomes the owner.
  await set([]);
  await f.call(removeOrganizerManagerHandler, "owner", {uid: "host"});
  assert.deepEqual(await f.limits(), {});
});
