import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "../../../platform/operations/testFirestore";
import {messageRules} from "../../../platform/messaging/messageTypes";
import {momentToDocument} from "../moments/momentDocuments";
import {eventStartReminder} from "../moments/momentTemplates";
import {remindGuestsWithoutTheApp} from "./reminders";
import type {TellPeopleDeps} from "./tellPeople";

const NOW = Date.UTC(2027, 0, 9, 8);
const MINUTE = 60_000;
const phone = "+919800000001";
const at = (millis: number) => Timestamp.fromMillis(millis);

function setup({on = true, status = "armed", startsIn = 10} = {}) {
  const store = new FakeFirestore();
  let reads = 0;
  store.write("events/event", {organizerId: "org", name: "Lantern Supper",
    status: "active", publicationState: "published",
    startTime: at(NOW + startsIn * MINUTE),
    endTime: at(NOW + 200 * MINUTE)});
  const moment = eventStartReminder({eventId: "event"},
    {armedBy: {approvedByUid: "system", approvedAtMillis: 1}});
  store.write(`organizerMoments/${moment.momentId}`,
    momentToDocument({...moment, status: status as typeof moment.status}, 1,
      true) as Record<string, unknown>);
  const row = (linkedUid: string, more = {}) => ({eventId: "event",
    organizerId: "org", displayName: "Dev Shah", linkedUid, source: "webOtp",
    status: "registered", phoneE164: phone, email: null, ...more});
  store.write("eventAttendees/dev", row("web"));
  store.write("eventAttendees/inside", row("inside", {status: "checkedIn"}));
  store.write("eventAttendees/waiting", row("later", {status: "waitlisted"}));
  // The app's own reminder rings for Asha.
  store.write("eventAttendees/asha", row("app", {source: "catchBooking"}));
  store.write("eventBookings/event_app", {eventId: "event", uid: "app",
    status: "signedUp"});
  store.write("users/app", {uid: "app"});
  store.write("users/app/pushInstallations/phone", {token: "t",
    appRole: "consumer", updatedAt: at(NOW)});
  store.write("users/web/contactPermissions/catch", {senderKind: "catch",
    senderId: "catch", granted: ["whatsapp:eventOperations"], grants: {
      "whatsapp:eventOperations": {status: "optedIn", endpointE164: phone,
        receiptId: "r"}}});
  const queued: string[] = [];
  const deps: TellPeopleDeps = {now: () => NOW,
    config: () => ({lanes: {eventReminder: {whatsapp: on}},
      catchWhatsapp: {wabaId: "1", phoneNumberId: "2"}}),
    account: async (uid) => {
      reads++;
      return {uid, email: null, phoneE164: phone, displayName: null,
        disabled: false};
    },
    deliver: async (_db, id) => {
      queued.push(id);
    }};
  const run = () => remindGuestsWithoutTheApp(store as unknown as Firestore,
    deps);
  const told = () => store.entries()
    .filter(([path]) => path.startsWith("eventRunUpdates/"))
    .map(([, value]) => value.uid);
  return {store, run, told, queued, reads: () => reads};
}

/** Runs as it will once WhatsApp reminders are switched on in the rules. */
async function switchedOn(run: () => Promise<unknown>) {
  const rule = messageRules.eventReminder as {off: readonly string[]};
  const {off} = rule;
  rule.off = [];
  try {
    await run();
  } finally {
    rule.off = off;
  }
}

test("only a guest the app can't remind is reminded, once", () =>
  switchedOn(async () => {
    const h = setup();
    assert.equal(await h.run(), 1);
    assert.equal(await h.run(), 0);
    assert.deepEqual(h.told(), ["web"]);
    assert.equal(h.queued.length, 1);
  }));

test("it waits for the host's reminder time, and a pause stops it", () =>
  switchedOn(async () => {
    for (const options of [{startsIn: 40}, {status: "paused"}]) {
      assert.equal(await setup(options).run(), 0, JSON.stringify(options));
    }
  }));

test("someone who turned reminders off gets none", () =>
  switchedOn(async () => {
    const h = setup();
    h.store.write("users/web", {uid: "web", prefsEventReminders: false});
    assert.equal(await h.run(), 0);
  }));

test("nothing is read, or sent, while it is switched off", async () => {
  const h = setup({on: false});
  assert.equal(await h.run(), 0);
  assert.equal(h.reads(), 0);
  // The rule keeps it off even when an environment's switch is on.
  assert.equal(await setup().run(), 0);
});
