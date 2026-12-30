import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {contractValidator} from "../../platform/testing/contractTestValidators";
import {request} from "../../platform/testing/programFixtures";
import {FakeFirestore, type FakeData} from
  "../../platform/testing/programFirestore";
import type {PhotoSeverity} from "../safety/moderation/photoScreening";
import {
  addEventHostPhotoHandler, deleteEventHostPhotoHandler,
  type EventHostPhotoDeps, type HostPhotoBucket, listEventHostPhotosHandler,
  MAX_EVENT_GUEST_PHOTOS, MAX_PHOTOS_PER_GUEST,
} from "./eventHostPhotos";
import {reportEventHostPhotoHandler, showEventHostPhotoHandler} from
  "./eventPhotoReview";
import {seededRecords} from "../../platform/testing/storedRecord";

// Photos guests add: only the ones who came, only while the host allows it,
// and nothing doubtful is seen before the host has looked.

const NOW = 1_800_000_000_000;
const DAY = 24 * 60 * 60 * 1000;
const at = (millis: number) => admin.firestore.Timestamp.fromMillis(millis);
const code = (expected: string) => (error: unknown) =>
  (error as {code?: string}).code === expected;
const validDocument = contractValidator("EventHostPhotoDocument");
const validList = contractValidator("EventHostPhotosCallableResponse");
const validFlag = contractValidator("ModerationFlagDocument");
const photoId = (name: string) => name.padEnd(20, "0");

function setup(overrides: Record<string, FakeData | undefined> = {}) {
  const db = new FakeFirestore({
    "events/event-1": {organizerId: "org-1", startTime: at(NOW - 1000),
      endTime: at(NOW + 1000)},
    "eventSuccessPlans/event-1": {eventId: "event-1", guestPhotos: true},
    "organizers/org-1": {name: "Lantern Games", hostUserId: "host",
      ownerUserId: "host", hostUserIds: ["host"]},
    ...Object.fromEntries(["asha", "dev"].map((uid) => [
      `eventBookings/event-1_${uid}`,
      {eventId: "event-1", uid, status: "attended"}])),
    "eventBookings/event-1_booked": {eventId: "event-1", uid: "booked",
      status: "signedUp"},
    ...overrides,
  });
  const files = new Map<string, string>();
  const storage = {down: false};
  const bucket = {file: (path: string) => ({
    getMetadata: async () => {
      if (!files.has(path)) throw new Error("No such object");
      return [{size: "2048", contentType: "image/jpeg",
        metadata: {uploaderUid: files.get(path)}}];
    },
    download: async () => [Buffer.from("staged")],
    save: async () => {
      if (storage.down) throw new Error("socket hang up");
      files.set(path, "server");
    },
    delete: async () => {
      if (storage.down) throw new Error("socket hang up");
      files.delete(path);
    },
    getSignedUrl: async () => [`https://signed.example/${path}`],
  })} as unknown as HostPhotoBucket;
  const clock = {now: NOW};
  const check: {result: PhotoSeverity | Error} = {result: "allow"};
  const deps: EventHostPhotoDeps = {
    firestore: () => db as unknown as FirebaseFirestore.Firestore,
    storageBucket: () => bucket,
    checkRateLimit: async () => undefined,
    now: () => at(clock.now),
    reencode: async () => ({display: Buffer.from("display"),
      thumbnail: Buffer.from("thumbnail"), width: 2048, height: 1536}),
    screen: async () => {
      if (check.result instanceof Error) throw check.result;
      return {severity: check.result, results: {adult: "LIKELY"}};
    },
  };
  const reports: Record<string, unknown>[] = [];
  const call = (data: object, uid: string) =>
    request({eventId: "event-1", ...data}, uid);
  return {db, files, storage, clock, check, reports,
    doc: (name: string) => db.getDoc(`eventHostPhotos/event-1_${
      photoId(name)}`),
    add: (uid: string, name = uid) => {
      const id = photoId(name);
      files.set(uid === "host" ?
        `events/event-1/hostPhotoUploads/${id}/original.jpg` :
        `events/event-1/guestPhotoUploads/${uid}/${id}/original.jpg`, uid);
      return addEventHostPhotoHandler(call({photoId: id}, uid), deps);
    },
    again: (uid: string) => addEventHostPhotoHandler(
      call({photoId: photoId(uid)}, uid), deps),
    list: async (uid: string, includeHeld = true) => {
      const answer = await listEventHostPhotosHandler(
        call(includeHeld ? {includeHeld} : {}, uid), deps);
      assert.ok(validList(answer), JSON.stringify(validList.errors));
      return answer;
    },
    remove: (uid: string, name: string) => deleteEventHostPhotoHandler(
      call({photoId: photoId(name)}, uid), deps),
    show: (uid: string, name: string) => showEventHostPhotoHandler(
      call({photoId: photoId(name)}, uid), deps),
    report: (uid: string, name: string) => reportEventHostPhotoHandler(
      call({photoId: photoId(name), reasonCode: "harassment", notes: " "},
        uid), {...deps, fileReport: async (input) => {
        reports.push({...input});
      }}),
  };
}
const ids = (answer: {photos: readonly {photoId: string}[]}) =>
  answer.photos.map((photo) => photo.photoId.replace(/0+$/u, ""));

test("a guest who came adds a photo everyone there sees", async () => {
  const h = setup();
  const {photo} = await h.add("asha");
  assert.deepEqual([photo.addedBy, photo.mine, photo.status],
    ["guest", true, "shown"]);
  assert.ok(validDocument(h.doc("asha")), JSON.stringify(validDocument.errors));
  const other = await h.list("dev");
  assert.deepEqual([ids(other), other.photos[0].mine, other.canAdd,
    other.guestPhotos], [["asha"], false, true, true]);
  assert.deepEqual([...h.files.keys()].sort(), [
    `events/event-1/hostPhotos/${photoId("asha")}/display.jpg`,
    `events/event-1/hostPhotos/${photoId("asha")}/thumbnail.jpg`]);
});

test("a photo cut off by storage goes through on the next try", async () => {
  const h = setup();
  h.storage.down = true;
  await assert.rejects(h.add("asha"), code("unavailable"));
  assert.equal(h.doc("asha"), undefined);
  h.storage.down = false;
  assert.equal((await h.again("asha")).photo.status, "shown");
  assert.ok(![...h.files.keys()].some((path) => path.includes("Uploads")));
});

test("nobody else can add, and guests can't once the time has passed",
  async () => {
    const h = setup();
    await assert.rejects(h.add("booked"), code("permission-denied"));
    await assert.rejects(h.add("stranger"), code("permission-denied"));
    h.clock.now = NOW + 15 * DAY;
    await assert.rejects(h.add("asha"), code("failed-precondition"));
    assert.equal((await h.list("asha")).canAdd, false);
    assert.equal((await h.list("host")).canAdd, true);

    for (const plan of [undefined, {eventId: "event-1"}]) {
      const closed = setup(seededRecords({"eventSuccessPlans/event-1": plan}));
      await assert.rejects(closed.add("asha"), code("permission-denied"));
      const {canAdd, guestPhotos, access} = await closed.list("asha");
      assert.deepEqual([canAdd, guestPhotos, access],
        [false, false, "guest"]);
      await closed.add("host");
    }
    const early = setup(seededRecords({"events/event-1": {organizerId: "org-1",
      startTime: at(NOW + DAY), endTime: at(NOW + 2 * DAY)}}));
    await assert.rejects(early.add("asha"), code("failed-precondition"));
  });

test("the automatic check comes first: a bad photo is refused, a doubtful " +
  "or unchecked one waits for the host", async () => {
  const h = setup();
  h.check.result = "block";
  await assert.rejects(h.add("asha"), (error: {details?: FakeData}) =>
    error.details?.reason === "photo_refused");
  assert.equal(h.doc("asha"), undefined);
  assert.equal(h.files.size, 0, "nothing is kept, the original included");
  const flag = h.db.getDoc(`moderationFlags/photo_events_event-1_hostPhotos_${
    photoId("asha")}_display_jpg`);
  assert.ok(validFlag(flag), JSON.stringify(validFlag.errors));
  assert.equal(flag?.targetUserId, "asha");

  h.check.result = "flag";
  await h.add("asha", "flagged");
  h.check.result = new Error("offline");
  h.clock.now += 1000;
  const {photo} = await h.add("asha", "unchecked");
  assert.deepEqual([photo.status, photo.heldReason], ["held", null]);
  assert.deepEqual(ids(await h.list("dev")), []);
  assert.deepEqual(ids(await h.list("asha")), ["unchecked", "flagged"]);
  assert.deepEqual((await h.list("host")).photos.map((held) =>
    held.heldReason), ["unscreened", "flagged"]);
  // An app that can't mark a held photo isn't sent one.
  assert.deepEqual(ids(await h.list("host", false)), []);
  // The host's own photos were never held up by the check.
  assert.equal((await h.add("host")).photo.status, "shown");

  await assert.rejects(h.show("asha", "flagged"), code("permission-denied"));
  assert.equal((await h.show("host", "flagged")).photo.status, "shown");
  assert.ok(validDocument(h.doc("flagged")));
  assert.deepEqual(ids(await h.list("dev")), ["host", "flagged"]);
});

test("a reported photo is hidden until the host looks at it", async () => {
  const h = setup();
  await h.add("asha");
  await assert.rejects(h.report("booked", "asha"), code("permission-denied"));
  await assert.rejects(h.report("asha", "asha"), code("failed-precondition"));
  assert.equal((await h.report("dev", "asha")).hidden, true);
  assert.deepEqual(h.reports, [{reporterUserId: "dev", reporterRole: "guest",
    targetUserId: "asha", source: "eventPhoto", reasonCode: "harassment",
    contextId: `event-1_${photoId("asha")}`, organizerId: "org-1",
    eventId: "event-1"}]);
  assert.deepEqual(ids(await h.list("dev")), []);
  assert.equal((await h.list("host")).photos[0].heldReason, "reported");
  // Who can no longer see it can't tell that it is still there.
  await assert.rejects(h.report("dev", "asha"), code("not-found"));
  await h.show("host", "asha");
  assert.equal((await h.report("dev", "asha")).hidden, false);
  assert.equal(h.reports.length, 2);
  assert.deepEqual(ids(await h.list("dev")), ["asha"]);
});

test("guests take back their own photo; the host removes any", async () => {
  const h = setup();
  await h.add("asha");
  await h.add("dev");
  await h.add("host");
  await assert.rejects(h.remove("dev", "asha"), code("permission-denied"));
  await assert.rejects(h.remove("dev", "host"), code("permission-denied"));
  assert.equal((await h.remove("asha", "asha")).deleted, true);
  assert.equal((await h.remove("host", "dev")).deleted, true);
  assert.deepEqual(ids(await h.list("dev")), ["host"]);
  assert.equal(h.files.size, 2);
});

test("taking a photo back can be finished after storage cuts out", async () => {
  const h = setup();
  await h.add("asha");
  h.storage.down = true;
  await assert.rejects(h.remove("asha", "asha"), code("unavailable"));
  h.storage.down = false;
  await assert.rejects(h.remove("stranger", "asha"),
    code("permission-denied"));
  assert.equal(h.files.size, 2);
  assert.equal((await h.remove("asha", "asha")).deleted, false);
  assert.equal(h.files.size, 0);
});

test("each guest, and all guests together, have a limit apart from the host's",
  async () => {
    const photos = (count: number, uid: (index: number) => string) =>
      Object.fromEntries(Array.from({length: count}, (_, index) => {
        const id = `photo${String(index).padStart(15, "0")}`;
        return [`eventHostPhotos/event-1_${id}`, {eventId: "event-1",
          organizerId: "org-1", photoId: id, uploadedByUid: uid(index),
          displayStoragePath: `events/event-1/hostPhotos/${id}/display.jpg`,
          thumbnailStoragePath:
            `events/event-1/hostPhotos/${id}/thumbnail.jpg`,
          addedBy: "guest", createdAtMillis: index, width: 4, height: 3}];
      }));
    const mine = setup(photos(MAX_PHOTOS_PER_GUEST, () => "asha"));
    await assert.rejects(mine.add("asha"), code("resource-exhausted"));
    assert.equal((await mine.list("asha")).canAdd, false);
    await mine.add("dev");
    const full = setup(photos(MAX_EVENT_GUEST_PHOTOS, (index) =>
      `someone${index}`));
    await assert.rejects(full.add("asha"), code("resource-exhausted"));
    await full.add("host");
  });

test("a photo id that belongs to someone else gives nothing away", async () => {
  const h = setup();
  await h.add("asha", "same");
  await assert.rejects(h.add("dev", "same"), code("already-exists"));
  assert.equal(h.doc("same")?.uploadedByUid, "asha");
});
