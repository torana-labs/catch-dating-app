import {Timestamp} from "firebase-admin/firestore";
import test from "node:test";
import assert from "node:assert/strict";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {contractFile} from "../../../platform/testing/contractFixtures";
import {manageOrganizerOwnerPageHandler, type OwnerPageDeps} from
  "./ownerPage";
import {
  ownerViewOrganizer,
  ownerViewRequest,
  ownerViewTestStore,
} from "../../../domain/insights/organizerInsights/ownerViewTestStore";
import {seededRecords} from
  "../../../platform/testing/storedRecord";

function fixture(send?: (request: CallableRequest<unknown>) =>
  Promise<unknown>) {
  const {db, docs} = ownerViewTestStore(seededRecords({
    "organizers/org-1": ownerViewOrganizer()}));
  const sent: unknown[] = [];
  const deps: OwnerPageDeps = {
    firestore: () => db,
    now: () => new Date("2026-11-30T20:00:00Z"),
    timestampFromDate: (date) => ({toMillis: () => date.getTime()}),
    sendFollowerUpdate: send ?? (async (request) => {
      sent.push(request.data);
      return {};
    }),
    previewPages: async () => ({organizerPage: null, eventPage: null}),
  };
  return {docs, deps, sent};
}

const link = {id: "supper", label: "Lantern Supper", subtitle: null,
  url: "https://lu.ma/supper", icon: "tickets", pinned: true,
  showUntil: Timestamp.fromDate(new Date("2026-12-01T00:00:00.000Z"))};

test("owners and editors replace the links through the link policy",
  async () => {
    const {docs, deps} = fixture();
    for (const uid of ["owner", "manager"]) {
      const result = await manageOrganizerOwnerPageHandler(ownerViewRequest({
        organizerId: "org-1", requestId: `links-${uid}`, action: "setLinks",
        links: [link]}, uid), deps);
      assert.deepEqual(result.links, [link]);
    }
    const stored = docs["organizers/org-1"].ownerLinks as Array<
      Record<string, unknown>>;
    assert.equal(stored.length, 1);
    assert.equal(stored[0].pinned, true);
    await assert.rejects(manageOrganizerOwnerPageHandler(ownerViewRequest({
      organizerId: "org-1", requestId: "r", action: "setLinks",
      links: [{...link, url: "https://bit.ly/x"}]}), deps),
    {code: "invalid-argument"});
    await assert.rejects(manageOrganizerOwnerPageHandler(ownerViewRequest({
      organizerId: "org-1", requestId: "r", action: "setLinks",
      links: [link]}, "visitor"), deps), {code: "permission-denied"});
  });

test("the team previews the page; nobody else learns it exists", async () => {
  const {deps, docs} = fixture();
  const before = JSON.stringify(docs);
  const asked: unknown[][] = [];
  const page = contractFile<Record<string, unknown>>(
    "fixtures/valid/organizer_public_page_doc.json");
  const event = contractFile<Record<string, unknown>>(
    "fixtures/valid/event_public_page_doc.json");
  const limits: string[] = [];
  const previewing: OwnerPageDeps = {...deps,
    checkRateLimit: async (_db, _uid, name) => {
      limits.push(name);
    },
    previewPages: async (_db, ...args) => {
      asked.push(args);
      return {organizerPage: page, eventPage: args[1] ? event : null} as
        unknown as Awaited<ReturnType<OwnerPageDeps["previewPages"]>>;
    }};
  const preview = (uid: string, data: Record<string, unknown> = {}) =>
    manageOrganizerOwnerPageHandler(ownerViewRequest({organizerId: "org-1",
      requestId: "look", action: "preview", ...data}, uid), previewing);
  assert.deepEqual((await preview("owner")).preview,
    {organizerPage: page, eventPage: null});
  assert.deepEqual((await preview("manager", {eventId: "event-1"})).preview,
    {organizerPage: page, eventPage: event});
  const now = deps.now().getTime();
  assert.deepEqual(asked, [["org-1", null, now], ["org-1", "event-1", now]]);
  assert.deepEqual(limits, ["previewOrganizerPage", "previewOrganizerPage"]);
  await assert.rejects(preview("visitor"), {code: "permission-denied"});
  await assert.rejects(preview("owner", {organizerId: "org-missing"}),
    {code: "permission-denied"});
  assert.equal(asked.length, 2);
  assert.equal(JSON.stringify(docs), before);
});

test("message followers sends twice a month, replays reuse a slot",
  async () => {
    const {deps, sent, docs} = fixture();
    const send = (requestId: string) => manageOrganizerOwnerPageHandler(
      ownerViewRequest({organizerId: "org-1", requestId,
        action: "sendFollowerMessage", text: "  New date on Saturday  "}),
      deps);
    // 20:00 UTC on 30 Nov is 1 Dec in India: December's allowance.
    assert.deepEqual((await send("m1")).followerMessages,
      {month: "2026-12", limit: 2, used: 1});
    const replay = await send("m1");
    assert.equal(replay.idempotentReplay, true);
    assert.equal(replay.followerMessages?.used, 1);
    await send("m2");
    await assert.rejects(send("m3"), {code: "resource-exhausted"});
    assert.deepEqual(sent[0], {organizerId: "org-1", requestId: "m1",
      text: "New date on Saturday"});
    assert.deepEqual(
      docs["organizerFollowerMessageQuotas/org-1_202612"].requestIds,
      ["m1", "m2"]);
  });

test("a page that still picks WhatsApp sends the same message, and hears how",
  async () => {
    const {deps, sent, docs} = fixture(async (request) => {
      sent.push(request.data);
      return {activityAvailableCount: 12, whatsapp: {status: "collecting",
        queuedCount: 4, skippedCount: 8, sentCount: 0, deliveredCount: 0,
        failedCount: 0}};
    });
    const result = await manageOrganizerOwnerPageHandler(ownerViewRequest({
      organizerId: "org-1", requestId: "w1", action: "sendFollowerMessage",
      text: "New date", channels: ["app", "whatsapp"]}), deps);
    assert.deepEqual(sent[0], {organizerId: "org-1", requestId: "w1",
      text: "New date"});
    assert.equal(result.followerMessages?.used, 1);
    assert.deepEqual(result.followerMessages?.delivery, {
      appRecipientCount: 12, whatsapp: {status: "collecting", queuedCount: 4,
        skippedCount: 8, sentCount: 0, deliveredCount: 0, failedCount: 0}});
    assert.deepEqual(
      docs["organizerFollowerMessageQuotas/org-1_202612"].requestIds, ["w1"]);
  });

test("a failed send gives its slot back", async () => {
  const {deps, docs} = fixture(async () => {
    throw new HttpsError("resource-exhausted", "Weekly posts used.");
  });
  await assert.rejects(manageOrganizerOwnerPageHandler(ownerViewRequest({
    organizerId: "org-1", requestId: "m1", action: "sendFollowerMessage",
    text: "Hello"}), deps), {code: "resource-exhausted"});
  assert.deepEqual(
    docs["organizerFollowerMessageQuotas/org-1_202612"].requestIds, []);
});

test("the payload must match its action", async () => {
  const {deps} = fixture();
  await assert.rejects(manageOrganizerOwnerPageHandler(ownerViewRequest({
    organizerId: "org-1", requestId: "r", action: "setLinks",
    text: "no links"}), deps), {code: "invalid-argument"});
});

test("photos reorder in place and the first becomes the cover", async () => {
  const {docs, deps} = fixture();
  const photo = (id: string) => ({id, url: `https://img.test/${id}.jpg`,
    storagePath: `organizers/org-1/${id}.jpg`, thumbnailUrl: null,
    thumbnailStoragePath: null, position: 0, createdAt: Timestamp.fromMillis(1),
    updatedAt: Timestamp.fromMillis(1)});
  docs["organizers/org-1"].organizerPhotos = [photo("a"), photo("b")];
  const result = await manageOrganizerOwnerPageHandler(ownerViewRequest({
    organizerId: "org-1", requestId: "p", action: "setPhotoOrder",
    photoIds: ["b", "a"]}, "manager"), deps);
  assert.deepEqual(result.photoIds, ["b", "a"]);
  const stored = docs["organizers/org-1"].organizerPhotos as Array<
    {id: string; position: number}>;
  assert.deepEqual(stored.map((p) => [p.id, p.position]), [["b", 0],
    ["a", 1]]);
  assert.equal(docs["organizers/org-1"].imageUrl, "https://img.test/b.jpg");
  await assert.rejects(manageOrganizerOwnerPageHandler(ownerViewRequest({
    organizerId: "org-1", requestId: "p", action: "setPhotoOrder",
    photoIds: ["b"]}), deps), {code: "failed-precondition"});
});

test("the team keeps up to five notes on the page, with one pinned",
  async () => {
    const {docs, deps} = fixture();
    let minute = 0;
    const timed: OwnerPageDeps = {...deps,
      now: () => new Date(Date.UTC(2026, 11, 1, 9, minute))};
    const run = (fields: Record<string, unknown>, uid = "owner") =>
      manageOrganizerOwnerPageHandler(ownerViewRequest({
        organizerId: "org-1", requestId: "n0", ...fields}, uid), timed);
    const texts = (result: {notes?: Array<{text: string}>}) =>
      result.notes?.map((note) => note.text);

    const first = await run({action: "addNote",
      text: "  Bring a light layer.  "}, "manager");
    assert.deepEqual(first.notes?.map(({text, pinned, createdAt}) =>
      ({text, pinned, createdAt})), [{text: "Bring a light layer.",
      pinned: false, createdAt: "2026-12-01T09:00:00.000Z"}]);
    // A retry keeps the one note, even after its page changed.
    minute = 5;
    const retry = await run({action: "addNote",
      text: "Bring a light layer."});
    assert.equal(retry.idempotentReplay, true);
    assert.deepEqual(retry.notes, first.notes);

    minute = 10;
    await run({action: "addNote", requestId: "n1", text: "We start late.",
      pinned: true});
    minute = 20;
    const third = await run({action: "addNote", requestId: "n2",
      text: "Parking is full.", pinned: true});
    assert.deepEqual(texts(third), ["Parking is full.", "We start late.",
      "Bring a light layer."]);
    assert.deepEqual(third.notes?.map((note) => note.pinned),
      [true, false, false]);
    const oldest = third.notes![2].id;
    const moved = await run({action: "pinNote", noteId: oldest,
      pinned: true});
    assert.deepEqual(texts(moved), ["Bring a light layer.",
      "Parking is full.", "We start late."]);
    assert.equal((await run({action: "pinNote", noteId: oldest,
      pinned: false})).notes?.some((note) => note.pinned), false);

    for (const requestId of ["n3", "n4"]) {
      await run({action: "addNote", requestId, text: `Note ${requestId}.`});
    }
    await assert.rejects(run({action: "addNote", requestId: "n5",
      text: "One too many."}), {code: "failed-precondition"});
    const left = await run({action: "removeNote", noteId: oldest});
    assert.equal(left.notes?.length, 4);
    // Removing it again is the same answer, not an error.
    assert.equal((await run({action: "removeNote", noteId: oldest}))
      .notes?.length, 4);
    await assert.rejects(run({action: "pinNote", noteId: oldest,
      pinned: true}), {code: "not-found"});

    const stored = docs["organizers/org-1"].publicNotes as Array<
      Record<string, unknown>>;
    assert.deepEqual(Object.keys(stored[0]).sort(),
      ["createdAt", "id", "pinned", "text"]);
  });

test("a note is refused for its words, its shape or who sent it",
  async () => {
    const {docs, deps} = fixture();
    const add = (fields: Record<string, unknown>, uid = "owner") =>
      manageOrganizerOwnerPageHandler(ownerViewRequest({
        organizerId: "org-1", requestId: "n", action: "addNote",
        text: "See you Sunday.", ...fields}, uid), deps);
    await assert.rejects(add({text: "you should kill yourself"}),
      {code: "invalid-argument"});
    await assert.rejects(add({text: "Seed listing for owner review"}),
      {code: "failed-precondition"});
    await assert.rejects(add({text: "x".repeat(501)}),
      {code: "invalid-argument"});
    await assert.rejects(add({text: "   "}), {code: "invalid-argument"});
    await assert.rejects(add({}, "visitor"), {code: "permission-denied"});
    await assert.rejects(manageOrganizerOwnerPageHandler(ownerViewRequest({
      organizerId: "org-1", requestId: "n", action: "pinNote",
      noteId: "note-1"}), deps), {code: "invalid-argument"});
    assert.equal(docs["organizers/org-1"].publicNotes, undefined);
  });
