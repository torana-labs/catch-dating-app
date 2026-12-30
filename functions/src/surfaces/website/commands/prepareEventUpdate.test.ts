/* eslint-disable max-len */
import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {sendEventBroadcastHandler} from "../../../domain/events/sendEventBroadcast";
import {blockDocId} from "../../../domain/safety/blocking";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {schemaErrorMessages} from "../../../platform/generated/schemaValidationRuntime";
import {type FcmParams, createActivityForActiveUserIfAbsent} from "../../../platform/push/notifications";
import {type FakeData, FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {guestInstallation} from "../../../platform/testing/pushInstallationFixture";
import {type PrepareEventUpdateDeps, prepareEventUpdateHandler} from "./prepareEventUpdate";
import {seededRecord, seededRecords} from
  "../../../platform/testing/storedRecord";

const NOW = Date.UTC(2026, 10, 18, 8, 0, 0);
const HOUR = 60 * 60 * 1000;
const KEY = "event-update-00001";
const BODY = "Doors open at 7:45. See you tonight.";
const PRIVATE_WRITES = ["eventBroadcasts/", "organizerBroadcastSummaries/", "notifications/", "commandReceipts/"];
const validate = contractValidator("PrepareEventUpdateCallableResponse");

const booking = (uid: string, status = "signedUp") => (seededRecords({[`eventBookings/event-1_${uid}`]: {eventId: "event-1", uid, status}}));
const rosterRow = (id: string, linkedUid: string | null, status = "registered") =>
  (seededRecords({[`eventAttendees/${id}`]: {eventId: "event-1", organizerId: "org-1", linkedUid, status}}));
const block = (from: string, to: string) => (seededRecords({[`blocks/${blockDocId(from, to)}`]: {blockerUserId: from, blockedUserId: to}}));

/** Six bookings of others; two can get the update, and one waits. */
function seed(): Record<string, FakeData> {
  return seededRecords({
    "organizers/org-1": {name: "Driftwood Bay Runners", ownerUserId: "host-1", hostUserId: "host-1",
      hostUserIds: ["host-1", "host-2"], status: "active"},
    "organizers/org-2": {name: "Lantern Street Quiz", ownerUserId: "host-9", hostUserId: "host-9",
      hostUserIds: ["host-9"], status: "active"},
    "events/event-1": {organizerId: "org-1", name: "Sunday sea-face run", status: "active",
      endTime: Timestamp.fromMillis(NOW + 3 * HOUR)},
    ...booking("host-1"), ...booking("guest-1"), ...booking("guest-2", "attended"),
    ...booking("blocked-by-host"), ...booking("blocked-host"), ...booking("deleted-1"), ...booking("missing-1"),
    ...booking("waiting-1", "waitlisted"), ...booking("left-1", "cancelled"),
    "users/host-1": {}, "users/guest-1": {prefsRunStatusUpdates: true}, "users/guest-2": {prefsRunStatusUpdates: false},
    "users/blocked-by-host": {}, "users/blocked-host": {}, "users/deleted-1": {}, "users/waiting-1": {}, "users/late-1": {},
    "deletedUsers/deleted-1": {},
    ...guestInstallation("guest-1", "token-1"), ...guestInstallation("guest-2", "token-2"),
    ...block("host-1", "blocked-by-host"), ...block("blocked-host", "host-1"),
    ...rosterRow("row-guest-1", "guest-1"), ...rosterRow("row-host", "host-1"), ...rosterRow("row-import", null),
    ...rosterRow("row-door", null, "checkedIn"), ...rosterRow("row-no-booking", "someone-else"),
    ...rosterRow("row-cancelled", null, "cancelled"), ...rosterRow("row-waiting", null, "waitlisted"),
  });
}

function harness() {
  const db = new FakeFirestore(seed());
  const clock = {now: NOW};
  const pushes: FcmParams[] = [];
  const limits: string[] = [];
  const hooks: {beforeSend?: () => void; afterSend?: () => void; limitSends?: boolean; failNoticeFor?: string} = {};
  db.now = () => Timestamp.fromMillis(clock.now);
  const sends = {count: 0};
  const deps: PrepareEventUpdateDeps = {
    firestore: () => db.asFirestore(),
    now: () => new Date(clock.now),
    checkRateLimit: (async (_db: unknown, uid: string, action: string, limit: {maxRequests: number; windowMs: number}) => {
      limits.push(`${uid}:${action}:${limit.maxRequests}/${limit.windowMs}`);
    }) as never,
    broadcast: async (request, reviewClaim) => {
      sends.count += 1;
      hooks.beforeSend?.();
      const response = await sendEventBroadcastHandler(request, {
        firestore: () => db.asFirestore(), now: () => new Date(clock.now), invocationId: () => `invocation-${sends.count}`,
        timestampFromDate: (date) => Timestamp.fromDate(date), serverTimestamp: () => Timestamp.fromMillis(clock.now) as never,
        checkRateLimit: (async () => {
          if (hooks.limitSends) throw new HttpsError("resource-exhausted", "Rate limit exceeded for sendEventBroadcast.");
        }) as never,
        createActivityNotification: async (store, params) => {
          if (params.uid === hooks.failNoticeFor) throw new Error("unavailable");
          return createActivityForActiveUserIfAbsent(store, params);
        },
        sendNotification: async (params) => {
          pushes.push(params);
        },
      }, reviewClaim);
      hooks.afterSend?.();
      return response;
    },
  };
  const written = () => PRIVATE_WRITES.flatMap((prefix) => db.paths(prefix));
  const notified = () => db.paths("notifications/").map((path) => path.split("/")[1]);
  const run = async (data: unknown, uid = "host-1", phone = "+919000000003") => {
    const response = await prepareEventUpdateHandler({data, auth: {uid, token: phone ? {phone_number: phone} : {}},
      rawRequest: {headers: {}}} as unknown as CallableRequest<unknown>, deps);
    assert.equal(validate(response), true, schemaErrorMessages(validate as never).join("; "));
    return response;
  };
  return {db, clock, pushes, limits, hooks, sends, written, notified, run};
}

const input = (extra: Record<string, unknown> = {}) => ({eventId: "event-1", audience: "booked", body: BODY, ...extra});
const previewOf = (extra: Record<string, unknown> = {}) =>
  ({mode: "preview", idempotencyKey: KEY, surface: "agent", input: input(extra)});
const applyOf = (previewHash: string, extra: Record<string, unknown> = {}, envelope: Record<string, unknown> = {}) =>
  ({mode: "apply", idempotencyKey: KEY, surface: "website", confirm: {commandId: "message.event-update", previewHash},
    input: input(extra), ...envelope});
const refusal = (code: string, reason?: string) => (error: unknown) => {
  assert.ok(error instanceof HttpsError, String(error));
  assert.equal(error.code, code);
  if (reason) assert.equal((error.details as {reason?: string}).reason, reason);
  return true;
};

test("the preview shows the exact text and counts, writes nothing, and the send reaches exactly those guests", async () => {
  const h = harness();
  const before = h.db.paths();
  const preview = await h.run(previewOf({body: `  ${BODY}\n`}));
  assert.equal(preview.status, "previewed");
  assert.deepEqual(preview.result, {eventId: "event-1", eventName: "Sunday sea-face run", organizerId: "org-1",
    audience: "booked", title: "Update from Driftwood Bay Runners", body: BODY, recipientCount: 2,
    pushCount: 1, unreachableCount: 3, delivery: null, reasons: []});
  assert.equal(preview.summary.headline, "Update to 2 guests of Sunday sea-face run");
  assert.ok(preview.summary.lines.includes(`Text: ${BODY}`));
  assert.deepEqual(h.db.paths(), before, "a preview writes nothing");
  assert.equal(h.sends.count, 0);
  // Apart from the person's own allowance, which an agent can't use up.
  assert.deepEqual(h.limits, ["host-1:agent_prepareEventUpdate:30/60000"]);

  const applied = await h.run(applyOf(preview.previewHash));
  assert.equal(applied.status, "applied");
  assert.deepEqual(h.notified(), ["guest-1", "guest-2"]);
  assert.equal(applied.result.recipientCount, preview.result.recipientCount);
  assert.equal(applied.result.pushCount, preview.result.pushCount);
  assert.deepEqual([applied.result.delivery?.status, applied.result.delivery?.deliveredCount,
    applied.result.delivery?.failedCount], ["completed", 2, 0]);
  assert.deepEqual(h.pushes.map(({token, title, body}) => [token, title, body]),
    [["token-1", preview.result.title, preview.result.body]]);
  const [notice] = h.db.paths("notifications/guest-1/");
  assert.deepEqual([h.db.get(notice)?.title, h.db.get(notice)?.body], [preview.result.title, preview.result.body]);
});

test("each audience counts its own guests and guest-list entries", async () => {
  const h = harness();
  const waiting = await h.run(previewOf({audience: "prospective"}));
  assert.deepEqual([waiting.result.recipientCount, waiting.result.unreachableCount], [1, 1]);
  assert.equal(waiting.summary.headline, "Update to 1 person on the waitlist of Sunday sea-face run");
  const everyone = await h.run(previewOf({audience: "everyone"}));
  assert.deepEqual([everyone.result.recipientCount, everyone.result.unreachableCount], [3, 4]);

  for (let i = 0; i < 1001; i++) h.db.put(`eventAttendees/bulk-${i}`, seededRecord(`eventAttendees/bulk-${i}`, {eventId: "event-1", linkedUid: null, status: "registered"}));
  const long = await h.run(previewOf());
  assert.equal(long.result.unreachableCount, null);
  assert.ok(long.summary.lines.some((line) => line.includes("too long to count")));
});

test("the longest text still fits the summary and the 4 KB receipt, and replays whole", async () => {
  for (const body of ["\u{1F3C3}".repeat(500), "word ".repeat(99) + "end"]) {
    const h = harness();
    const preview = await h.run(previewOf({body}));
    assert.ok(preview.summary.lines.join("").includes(`Text: ${body}`), "the summary has every character");
    await h.run(applyOf(preview.previewHash, {body}));
    const replay = await h.run(applyOf(preview.previewHash, {body}));
    assert.deepEqual([replay.status, replay.result.body], ["replayed", body]);
  }
});

test("an apply needs a confirm, from a person in our own screens", async () => {
  const h = harness();
  const {previewHash} = await h.run(previewOf());
  await assert.rejects(h.run(applyOf(previewHash, {}, {confirm: undefined})), refusal("invalid-argument", "confirm_required"));
  for (const surface of ["agent", "cli", "whatsapp"]) {
    await assert.rejects(h.run(applyOf(previewHash, {}, {surface})), refusal("permission-denied", "approval_required"));
  }
  await assert.rejects(h.run(applyOf(previewHash, {}, {confirm: {commandId: "promotion.create-kit", previewHash}})),
    refusal("invalid-argument", "confirm_command_mismatch"));
  await assert.rejects(h.run(applyOf(previewHash), "host-2"), refusal("aborted", "changed_since_preview"),
    "another manager's preview is not this one's approval");
  assert.deepEqual([h.sends.count, h.written()], [0, []]);
});

test("a change since the preview is refused and nothing is sent", async () => {
  const event = seed()["events/event-1"];
  const changes: Array<[string, (h: ReturnType<typeof harness>) => void, Record<string, unknown>?]> = [
    ["a new booking", (h) => h.db.put("eventBookings/event-1_late-1", seededRecord("eventBookings/event-1_late-1", {eventId: "event-1", uid: "late-1", status: "signedUp"}))],
    ["a guest who left", (h) => h.db.put("eventBookings/event-1_guest-2", seededRecord("eventBookings/event-1_guest-2", {eventId: "event-1", uid: "guest-2", status: "cancelled"}))],
    ["a new block", (h) => h.db.put(`blocks/${blockDocId("guest-1", "host-1")}`, seededRecord(`blocks/${blockDocId("guest-1", "host-1")}`, {blockerUserId: "guest-1", blockedUserId: "host-1"}))],
    ["other text", () => undefined, {body: "Doors open at 8:45."}],
    ["another audience", () => undefined, {audience: "everyone"}],
    ["a new end time", (h) => h.db.put("events/event-1", seededRecord("events/event-1", {...event, endTime: Timestamp.fromMillis(NOW + 4 * HOUR)}))],
    ["a canceled event", (h) => h.db.put("events/event-1", seededRecord("events/event-1", {...event, status: "cancelled"}))],
    ["an event that ended", (h) => {
      h.clock.now = NOW + 4 * HOUR;
    }],
    ["a new organizer name", (h) => h.db.put("organizers/org-1", seededRecord("organizers/org-1", {...seed()["organizers/org-1"], name: "Driftwood Runners"}))],
  ];
  for (const [label, change, extra] of changes) {
    const h = harness();
    const {previewHash} = await h.run(previewOf());
    change(h);
    await assert.rejects(h.run(applyOf(previewHash, extra)), refusal("aborted", "changed_since_preview"), label);
    assert.deepEqual([h.sends.count, h.written()], [0, []], label);
  }
});

test("a booking that lands between the check and the send stops the send", async () => {
  const h = harness();
  const {previewHash} = await h.run(previewOf());
  h.hooks.beforeSend = () => h.db.put("eventBookings/event-1_late-1", seededRecord("eventBookings/event-1_late-1", {eventId: "event-1", uid: "late-1", status: "signedUp"}));
  await assert.rejects(h.run(applyOf(previewHash)), refusal("aborted", "changed_since_preview"));
  assert.deepEqual([h.sends.count, h.written()], [1, []]);
});

test("an exact retry replays and sends once; the key can't carry another approval", async () => {
  const h = harness();
  const {previewHash} = await h.run(previewOf());
  const applied = await h.run(applyOf(previewHash));
  h.db.put("eventBookings/event-1_late-1", seededRecord("eventBookings/event-1_late-1", {eventId: "event-1", uid: "late-1", status: "signedUp"}));
  const replay = await h.run(applyOf(previewHash));
  assert.deepEqual(replay, {...applied, status: "replayed"});
  assert.deepEqual([h.sends.count, h.notified().length, h.pushes.length], [1, 2, 1]);
  const next = await h.run(previewOf({body: "One more thing."}));
  await assert.rejects(h.run(applyOf(next.previewHash, {body: "One more thing."})),
    refusal("already-exists", "idempotency_key_reused"));
  assert.equal(h.notified().length, 2);
});

test("a crash after the send and before the receipt replays, even when the event has since changed", async () => {
  const h = harness();
  const {previewHash} = await h.run(previewOf());
  h.hooks.afterSend = () => {
    h.db.failNextCommit = true;
  };
  await assert.rejects(h.run(applyOf(previewHash)), /injected transaction interruption/u);
  assert.deepEqual([h.notified().length, h.db.paths("commandReceipts/").length], [2, 0]);
  h.db.put("eventBookings/event-1_late-1", seededRecord("eventBookings/event-1_late-1", {eventId: "event-1", uid: "late-1", status: "signedUp"}));
  h.clock.now = NOW + 4 * HOUR;
  await assert.rejects(h.run(applyOf(previewHash, {body: "Different text."})), refusal("already-exists", "idempotency_key_reused"));
  const retry = await h.run(applyOf(previewHash));
  assert.deepEqual([retry.status, retry.result.delivery?.deliveredCount, retry.result.title],
    ["replayed", 2, "Update from Driftwood Bay Runners"]);
  assert.deepEqual([h.sends.count, h.notified().length, h.pushes.length, h.db.paths("commandReceipts/").length], [1, 2, 1, 1]);
});

test("a crash during the send finishes the same frozen audience once", async () => {
  const h = harness();
  const {previewHash} = await h.run(previewOf());
  h.hooks.failNoticeFor = "guest-2";
  h.hooks.afterSend = () => {
    h.db.failNextCommit = true;
  };
  await assert.rejects(h.run(applyOf(previewHash)));
  assert.deepEqual(h.notified(), ["guest-1"]);
  const [path] = h.db.paths("eventBroadcasts/");
  h.db.put(path, {...h.db.get(path), status: "processing"});
  h.hooks.failNoticeFor = undefined;
  h.hooks.afterSend = undefined;
  h.db.put("eventBookings/event-1_late-1", seededRecord("eventBookings/event-1_late-1", {eventId: "event-1", uid: "late-1", status: "signedUp"}));
  await assert.rejects(h.run(applyOf(previewHash)), refusal("aborted", "send_in_progress"));
  h.clock.now = NOW + 4 * HOUR;
  await assert.rejects(h.run(applyOf(previewHash)), refusal("failed-precondition", "send_unfinished"));
  h.clock.now = NOW + HOUR;
  const retry = await h.run(applyOf(previewHash));
  assert.equal(retry.status, "applied");
  assert.deepEqual([h.notified(), h.pushes.length, h.db.paths("eventBroadcasts/").length], [["guest-1", "guest-2"], 1, 1]);
});

test("a send that started and then fails for good is never called unsent", async () => {
  const h = harness();
  const {previewHash} = await h.run(previewOf());
  h.hooks.afterSend = () => {
    throw new HttpsError("permission-denied", "You don't manage this event.");
  };
  await assert.rejects(h.run(applyOf(previewHash)), refusal("permission-denied", "send_unfinished"));
});

test("a partial send says how many got it", async () => {
  const h = harness();
  const {previewHash} = await h.run(previewOf());
  h.hooks.failNoticeFor = "guest-2";
  const applied = await h.run(applyOf(previewHash));
  assert.equal(applied.status, "applied");
  assert.deepEqual([applied.result.recipientCount, applied.result.delivery?.status, applied.result.delivery?.deliveredCount,
    applied.result.delivery?.failedCount], [2, "partial", 1, 1]);
  assert.equal(applied.summary.headline, "Update sent to 1 of 2 guests of Sunday sea-face run");
  assert.ok(applied.summary.lines.includes("We couldn't deliver it to 1."));
});

test("the send's hourly limit is said plainly, and the same approval works later", async () => {
  const h = harness();
  const {previewHash} = await h.run(previewOf());
  h.hooks.limitSends = true;
  await assert.rejects(h.run(applyOf(previewHash)), refusal("resource-exhausted", "send_limit_reached"));
  assert.deepEqual(h.written(), []);
  h.hooks.limitSends = false;
  assert.equal((await h.run(applyOf(previewHash))).status, "applied");
});

test("only a phone-verified manager of the event's organizer can prepare or send", async () => {
  const h = harness();
  const {previewHash} = await h.run(previewOf());
  await assert.rejects(h.run(previewOf(), "guest-1"), refusal("permission-denied"));
  await assert.rejects(h.run(applyOf(previewHash), "host-9"), refusal("permission-denied"), "another organizer's owner");
  await assert.rejects(h.run(previewOf(), "host-1", ""), refusal("failed-precondition", "phone_not_verified"));
  await assert.rejects(h.run(applyOf(previewHash), "host-1", ""), refusal("failed-precondition", "phone_not_verified"));
  await assert.rejects(h.run(previewOf({eventId: "event-9"})), refusal("not-found"));
  await assert.rejects(h.run(previewOf({eventId: "event-1/x"})), refusal("invalid-argument"));
  await assert.rejects(h.run(previewOf({body: "   "})), refusal("invalid-argument"));
  h.db.put("deletedUsers/host-1", seededRecord("deletedUsers/host-1", {}));
  await assert.rejects(h.run(previewOf()), refusal("failed-precondition"));
  assert.deepEqual([h.sends.count, h.written()], [0, []]);
});

test("what the team can fix comes back as a refused preview, and approving it sends nothing", async () => {
  const event = seed()["events/event-1"];
  const cases: Array<[string, (db: FakeFirestore) => void, Record<string, unknown>?]> = [
    ["event_ended", (db) => db.put("events/event-1", seededRecord("events/event-1", {...event, endTime: Timestamp.fromMillis(NOW)}))],
    ["event_cancelled", (db) => db.put("events/event-1", seededRecord("events/event-1", {...event, status: "cancelled"}))],
    ["event_needs_end_time", (db) => db.put("events/event-1", seededRecord("events/event-1", {...event, endTime: undefined}))],
    ["organizer_name_not_allowed", (db) => db.put("organizers/org-1", seededRecord("organizers/org-1", {...seed()["organizers/org-1"], name: "Kill yourself club"}))],
    ["text_not_allowed", () => undefined, {body: "go kill yourself"}],
    ["no_recipients", (db) => db.paths("eventBookings/").forEach((path) => db.remove(path))],
    ["too_many_recipients", (db) => {
      for (let i = 0; i < 501; i++) db.put(`eventBookings/event-1_bulk-${i}`, seededRecord(`eventBookings/event-1_bulk-${i}`, {eventId: "event-1", uid: `bulk-${i}`, status: "signedUp"}));
    }],
  ];
  for (const [reason, change, extra] of cases) {
    const h = harness();
    change(h.db);
    const preview = await h.run(previewOf(extra));
    assert.deepEqual([preview.status, preview.result.reasons], ["refused", [reason]]);
    assert.equal(preview.result.recipientCount, reason === "no_recipients" ? 0 : null, reason);
    const approved = await h.run(applyOf(preview.previewHash, extra));
    assert.deepEqual([approved.status, h.sends.count, h.written()], ["refused", 0, []], reason);
  }
});
