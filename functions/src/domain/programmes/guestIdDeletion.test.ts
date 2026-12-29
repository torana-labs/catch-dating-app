import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {baseSeed, now} from "../../platform/testing/programFixtures";
import {FakeFirestore, type FakeData} from
  "../../platform/testing/programFirestore";
import {deleteDueGuestIds, deleteUnsentGuestIdFiles,
  guestIdDeleteAtMillis} from "./guestIdDeletion";
import {FakeProgramBucket} from "./programAssetFixture";

const DAY = 86_400_000;
const at = (millis: number) => admin.firestore.Timestamp.fromMillis(millis);
const nowMillis = now.toMillis();

const id = (guestId: string, programId = "program-1"): FakeData => ({
  programId, guestId, organizerId: "org-1", householdId: "house-1",
  frontPath: `programs/${programId}/guestIds/${guestId}-front`,
  backPath: `programs/${programId}/guestIds/${guestId}-back`,
  visaPath: null, revision: 1,
});
const stay = (guestId: string, endsAtMillis: number | null,
  status = "checkedOut"): FakeData => ({programId: "program-1", guestId,
  status, endsAt: endsAtMillis === null ? null : at(endsAtMillis)});

function setup(programEndsAtMillis: number,
  docs: Record<string, FakeData>) {
  const base = baseSeed();
  const db = new FakeFirestore({...base,
    "organizerPrograms/program-1": {
      ...base["organizerPrograms/program-1"]!,
      endsAt: at(programEndsAtMillis)},
    ...docs});
  const bucket = new FakeProgramBucket();
  const run = (pageLimit?: number, deadlineMillis = nowMillis + DAY) =>
    deleteDueGuestIds({db: db as never, bucket: bucket.asBucket(),
      now: () => now, deadlineMillis, pageLimit});
  const left = () => ["guest-1", "guest-2", "guest-3"].filter((guestId) =>
    db.getDoc(`programGuestIds/program-1_${guestId}`) !== undefined);
  return {db, bucket, run, left};
}

test("an ID goes three days after that guest's last checkout", async () => {
  const ctx = setup(nowMillis + 10 * DAY, {
    "programGuestIds/program-1_guest-1": id("guest-1"),
    "programGuestIds/program-1_guest-2": id("guest-2"),
    "programGuestIds/program-1_guest-3": id("guest-3"),
    "programStays/a": stay("guest-1", nowMillis - 3 * DAY),
    "programStays/b": stay("guest-2", nowMillis - 3 * DAY + 1),
    // Moved to a second hotel, so the later checkout counts.
    "programStays/c": stay("guest-3", nowMillis - 5 * DAY),
    "programStays/d": stay("guest-3", nowMillis + DAY, "checkedIn"),
  });
  // One at a time, so every page is walked.
  assert.deepEqual(await ctx.run(1), {deleted: 1, failed: 0});
  assert.deepEqual(ctx.left(), ["guest-2", "guest-3"]);
  assert.deepEqual(ctx.bucket.deleted.sort(), [
    "programs/program-1/guestIds/guest-1-back",
    "programs/program-1/guestIds/guest-1-front"]);
});

test("without a dated stay, the program's end counts", () => {
  const due = (stays: FakeData[]) => guestIdDeleteAtMillis({
    stays: stays as never, programEndsAtMillis: nowMillis});
  assert.equal(due([]), nowMillis + 3 * DAY);
  assert.equal(due([stay("g", null)]), nowMillis + 3 * DAY);
  assert.equal(due([stay("g", nowMillis - 9 * DAY, "cancelled")]),
    nowMillis + 3 * DAY);
});

test("an ID whose program is gone is deleted", async () => {
  const ctx = setup(nowMillis, {
    "programGuestIds/gone_guest-1": id("guest-1", "gone")});
  assert.deepEqual(await ctx.run(), {deleted: 1, failed: 0});
  assert.equal(ctx.db.getDoc("programGuestIds/gone_guest-1"), undefined);
});

test("a file that cannot be deleted keeps its record for the next run",
  async () => {
    const ctx = setup(nowMillis - 4 * DAY, {
      "programGuestIds/program-1_guest-1": id("guest-1"),
      "programGuestIds/program-1_guest-2": id("guest-2")});
    const file = ctx.bucket.file.bind(ctx.bucket);
    ctx.bucket.file = (path: string) => path.includes("guest-1-back") ?
      {...file(path), delete: async () => {
        throw new Error("storage is away");
      }} : file(path);
    assert.deepEqual(await ctx.run(), {deleted: 1, failed: 1});
    assert.deepEqual(ctx.left(), ["guest-1"]);
    ctx.bucket.file = file;
    assert.deepEqual(await ctx.run(), {deleted: 1, failed: 0});
    assert.deepEqual(ctx.left(), []);
  });

test("it stops when its time is up", async () => {
  const ctx = setup(nowMillis - 4 * DAY, {
    "programGuestIds/program-1_guest-1": id("guest-1")});
  assert.deepEqual(await ctx.run(undefined, nowMillis),
    {deleted: 0, failed: 0});
  assert.deepEqual(ctx.left(), ["guest-1"]);
});

test("photos never sent go three days after the end, unless IDs are kept",
  async () => {
    const run = async (endedDaysAgo: number, docs: Record<string, FakeData>) => {
      const ctx = setup(nowMillis - endedDaysAgo * DAY, docs);
      const prefixes: string[] = [];
      const bucket = Object.assign(ctx.bucket, {
        deleteFiles: async ({prefix}: {prefix: string}) => {
          prefixes.push(prefix);
        }}).asBucket();
      assert.deepEqual(await deleteUnsentGuestIdFiles(
        {db: ctx.db as never, bucket, now: () => now}), {failed: 0});
      return prefixes;
    };
    assert.deepEqual(await run(3, {}), ["programs/program-1/guestIds/"]);
    assert.deepEqual(await run(2, {}), []);
    assert.deepEqual(await run(3,
      {"programGuestIds/program-1_guest-1": id("guest-1")}), []);
  });
