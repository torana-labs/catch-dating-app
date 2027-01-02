import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {Firestore} from "firebase-admin/firestore";
import type {TransactionalEmail} from "../../../platform/email/emailProvider";
import {FakeFirestore} from "../../../platform/operations/testFirestore";
import type {FcmParams} from "../../../platform/push/notifications";
import {contractValidator} from
  "../../../platform/testing/contractTestValidators";
import {CATCH_TEMPLATES} from "../catchMessaging/catchTemplates";
import {catchEndpointHash, catchStopId} from
  "../catchMessaging/whatsappReply";
import type {BridgeConfig} from "../transactional/config";
import type {AccountContact} from "../transactional/registry";
import {TransactionalMessageWorker} from "../transactional/worker";
import {renderEventNotice} from "./words";
import {eventChanged, eventNewsDue, placeBooked, placeJustBooked} from
  "./triggers";
import type {TellPeopleDeps} from "./tellPeople";
import type {EventDocument} from
  "../../../platform/generated/firestoreAdminTypes";

// The people an event can have: one with the app, one waiting in the app, one
// who booked on the web and has no profile, one the host brought from
// elsewhere, and one we have no way to reach. Each hears each thing once.

type Data = Record<string, unknown>;
const NOW = Date.UTC(2027, 0, 9, 8);
const HOUR = 3_600_000;
const at = (millis: number) => Timestamp.fromMillis(millis);
const validRecord = contractValidator("EventRunUpdateDocument");
const SCOPE = {wabaId: "1", phoneNumberId: "2"};

const ACCOUNTS: Record<string, AccountContact> = Object.fromEntries((
  [["app", "asha@example.com", null], ["waiting", "ravi@example.com", null],
    ["web", "dev@example.com", "+919800000001"], ["quiet", null, null]] as
    const).map(([uid, email, phoneE164]) => [uid, {uid, email, phoneE164,
  displayName: null, disabled: false}]));

const EVENT = {organizerId: "org", name: "Lantern Supper", status: "active",
  cancelledAt: null, eventTimezone: "Asia/Kolkata",
  startTime: at(NOW + 48 * HOUR), endTime: at(NOW + 51 * HOUR),
  meetingLocation: {name: "Harbour Hall"}, eventFormat: {version: 1,
    activityKind: "openActivity", interactionModel: "openFormat"}};
const row = (displayName: string, linkedUid: string | null, more: Data = {}) =>
  ({eventId: "event", organizerId: "org", displayName, linkedUid,
    source: "webOtp", status: "registered", email: null, phoneE164: null,
    cancelledAt: null, updatedAt: at(NOW), ...more});

function setup({email = true, whatsapp = false, fails = null as unknown} = {}) {
  const store = new FakeFirestore();
  store.write("organizers/org", {name: "Harbour Suppers"});
  store.write("events/event", EVENT);
  store.write("billingNoticeSettings/platform", {schemaVersion: 1, email: {
    provider: "resend", accountId: "acct-1", from: "events@example.com",
    credentialVersion: "projects/p/secrets/email/versions/1"},
  updatedAtMillis: 5});
  const booking = (uid: string, status: string, attendeeId: string) =>
    store.write(`eventBookings/event_${uid}`, {eventId: "event", uid, status,
      organizerId: "org", attendeeId});
  store.write("eventAttendees/asha", row("Asha Rao", "app",
    {source: "catchBooking"}));
  booking("app", "signedUp", "asha");
  booking("waiting", "waitlisted", "missing");
  store.write("eventAttendees/dev", row("Dev Shah", "web"));
  store.write("eventAttendees/mira", row("Mira Sen", null,
    {source: "hostImport", email: "mira@example.com"}));
  store.write("eventAttendees/noor", row("Noor Ali", "quiet"));
  store.write("eventAttendees/gone", row("Isha Jain", "gone",
    {status: "cancelled", cancelledAt: at(NOW - 5 * HOUR)}));
  for (const uid of ["app", "waiting"]) {
    store.write(`users/${uid}`, {uid});
    store.write(`users/${uid}/pushInstallations/phone`, {
      token: `phone-${uid}`, appRole: "consumer", updatedAt: at(NOW)});
  }
  const db = store as unknown as Firestore;
  const emails: TransactionalEmail[] = [];
  const texts: {to: string; template: string;
    variables: Record<string, string>}[] = [];
  const pushes: FcmParams[] = [];
  const clock = {now: NOW};
  const lanes = {email, whatsapp};
  const config = (): BridgeConfig => ({lanes: {bookingConfirmed: lanes,
    eventChanged: lanes, eventCancelled: lanes},
  catchWhatsapp: whatsapp ? SCOPE : null});
  const account = async (uid: string) => ACCOUNTS[uid] ?? null;
  const worker = new TransactionalMessageWorker(db, {
    config, account, now: () => clock.now,
    channels: {
      whatsapp: async () => async (to, template, variables) => {
        texts.push({to, template, variables});
        return `wamid.${texts.length}`;
      },
      email: async () => async (message) => {
        emails.push(message);
        return {kind: "accepted", providerMessageId: `email-${emails.length}`};
      }},
  });
  const deps: TellPeopleDeps = {now: () => clock.now, config, account,
    sendNotification: async (push) => {
      pushes.push(push);
      if (fails) throw fails;
    },
    deliver: (_db, id) => worker.process(id)};
  /** Saves the event and runs its trigger, twice as retries do. */
  const save = async (change: Data) => {
    const before = store.read("events/event")!;
    const after = {...before, ...change};
    store.write("events/event", after);
    const told = await eventChanged(db, "event", before, after, deps);
    assert.equal(await eventChanged(db, "event", before, after, deps), 0);
    return told;
  };
  const cancel = () => save({status: "cancelled", cancelledAt: at(clock.now)});
  const heard = () => [...pushes.splice(0).map(({token}) => token),
    ...emails.splice(0).map(({to}) => String(to)),
    ...texts.splice(0).map(({to}) => to)].sort();
  const records = () => store.entries()
    .filter(([path]) => path.startsWith("eventRunUpdates/"))
    .map(([, value]) => value);
  return {store, db, deps, clock, save, cancel, heard, emails, texts, pushes,
    records, worker};
}

test("a cancelled event reaches everyone with a place once, one way each",
  async () => {
    const h = setup();
    assert.equal(await h.cancel(), 3);
    const [mail] = h.emails;
    assert.equal(mail.subject, "Event cancelled: Lantern Supper");
    assert.match(mail.text, /^Hi Dev,\n\nYour Lantern Supper from Harbour Hall has been cancelled\./u);
    assert.deepEqual(h.pushes[0], {type: "eventCancelled",
      title: "Event cancelled",
      body: "Your Lantern Supper from Harbour Hall has been cancelled.",
      eventId: "event", organizerId: "org", token: "phone-app"});
    // Not Mira, whom the host brought, nor Isha, who had already left.
    assert.deepEqual(h.heard(),
      ["dev@example.com", "phone-app", "phone-waiting"]);
    assert.equal(h.store.read("notifications/app/items/eventCancelled_event")
      ?.title, "Event cancelled");
    for (const record of h.records()) {
      assert.ok(validRecord(record), JSON.stringify(validRecord.errors));
    }
  });

test("a refund that empties a place first doesn't cost the guest the news",
  async () => {
    const h = setup();
    h.store.write("eventAttendees/dev", row("Dev Shah", "web",
      {status: "cancelled", cancelledAt: at(NOW + 1)}));
    await h.cancel();
    assert.ok(h.heard().includes("dev@example.com"));
  });

test("a change says what holds now, and each change is told once",
  async () => {
    const h = setup();
    await h.save({planChangeRevision: 1,
      meetingLocation: {name: "Garden Room"}});
    assert.equal(h.emails[0].subject,
      "Event details changed: Lantern Supper");
    assert.match(h.emails[0].text, /Where: Garden Room/u);
    assert.deepEqual(h.heard(),
      ["dev@example.com", "phone-app", "phone-waiting"]);
    await h.save({planChangeRevision: 2, name: "Lantern Feast"});
    assert.equal(h.heard().length, 3);
    // A new description isn't news.
    assert.equal(await h.save({description: "Bring a jacket."}), 0);
    assert.deepEqual(h.heard(), []);
  });

test("a change that waited is dropped once a later one replaces it",
  async () => {
    const h = setup();
    const {deliver} = h.deps;
    h.deps.deliver = async () => undefined;
    await h.save({planChangeRevision: 1});
    h.deps.deliver = deliver;
    await h.save({planChangeRevision: 2});
    h.clock.now += 60_000;
    await h.worker.processDue();
    assert.deepEqual(h.emails.map(({to}) => to), ["dev@example.com"]);
  });

test("a web booking is confirmed by email, and again if booked again",
  async () => {
    const h = setup();
    const book = async (before: Data | undefined, after: Data) => {
      h.store.write("eventAttendees/dev", after);
      const told = await placeBooked(h.db, "dev", before, after, h.deps);
      assert.equal(await placeBooked(h.db, "dev", before, after, h.deps), 0);
      return told;
    };
    const booked = row("Dev Shah", "web", {partySize: 3});
    assert.equal(await book(undefined, booked), 1);
    assert.equal(h.emails[0].subject, "You're booked: Lantern Supper");
    assert.match(h.emails[0].text, /Your Lantern Supper from Harbour Hall is confirmed\./u);
    assert.match(h.emails[0].text, /Places: 3/u);
    assert.match(h.emails[0].text, /When: Mon, January 11, 1:30 PM GMT\+5:30/u);
    const left = {...booked, status: "cancelled"};
    assert.equal(await book(booked, left), 0);
    assert.equal(await book(left, {...booked, updatedAt: at(NOW + HOUR)}), 1);
    assert.equal(h.emails.length, 2);
  });

test("only a place someone took themselves, on the web, is confirmed", () => {
  const booked = row("Dev Shah", "web");
  const cases: [Data | undefined, Data, boolean][] = [
    [undefined, booked, true],
    [{...booked, linkedUid: null, source: "hostImport"},
      {...booked, source: "hostImport"}, true],
    [{...booked, status: "waitlisted"}, booked, true],
    [booked, {...booked, displayName: "Dev S."}, false],
    [{...booked, status: "checkedIn"}, booked, false],
    [undefined, {...booked, source: "catchBooking"}, false],
    [undefined, {...booked, source: "providerSync"}, false],
    [undefined, {...booked, linkedUid: null, source: "hostImport"}, false],
    [undefined, {...booked, status: "waitlisted"}, false],
  ];
  for (const [before, after, expected] of cases) {
    assert.equal(placeJustBooked(before, after), expected,
      JSON.stringify([before, after]));
  }
});

test("someone let in once it has begun isn't told they are coming",
  async () => {
    const h = setup();
    h.clock.now = NOW + 49 * HOUR;
    assert.equal(await placeBooked(h.db, "dev", undefined,
      row("Dev Shah", "web"), h.deps), 0);
  });

test("an event that is already cancelled, new or deleted is no news", () => {
  assert.equal(eventNewsDue(undefined, EVENT), null);
  assert.equal(eventNewsDue(EVENT, undefined), null);
  assert.equal(eventNewsDue({...EVENT, status: "cancelled"},
    {...EVENT, status: "cancelled", planChangeRevision: 9}), null);
});

test("someone who silenced the app still gets news they must know by email",
  async () => {
    const h = setup();
    h.store.write("users/app", {uid: "app", prefsRunStatusUpdates: false});
    await h.cancel();
    assert.deepEqual(h.heard(),
      ["asha@example.com", "dev@example.com", "phone-waiting"]);
  });

test("a dead phone hands over to email; a lost answer does not", async () => {
  const dead = setup({fails: Object.assign(new Error("gone"),
    {code: "messaging/registration-token-not-registered"})});
  await dead.cancel();
  dead.pushes.length = 0;
  assert.deepEqual(dead.heard(),
    ["asha@example.com", "dev@example.com", "ravi@example.com"]);
  const lost = setup({fails: new Error("timeout")});
  await lost.cancel();
  lost.pushes.length = 0;
  assert.deepEqual(lost.heard(), ["dev@example.com"]);
});

test("with email off the app works as before and nobody counts as told",
  async () => {
    const h = setup({email: false});
    assert.equal(await h.cancel(), 2);
    assert.deepEqual(h.heard(), ["phone-app", "phone-waiting"]);
    assert.equal(h.records().length, 2);
  });

test("practice events never write to an inbox", async () => {
  const h = setup();
  h.store.write("events/event", {...EVENT, synthetic: true});
  await h.cancel();
  assert.deepEqual(h.heard(), ["phone-app", "phone-waiting"]);
});

test("a deleted or disabled account hears nothing", async () => {
  const h = setup();
  h.store.write("deletedUsers/web", {uid: "web"});
  await h.cancel();
  assert.ok(!h.heard().includes("dev@example.com"));
});

test("WhatsApp comes before email only with a yes, and never after a no",
  async () => {
    const phone = "+919800000001";
    const grant = (status: string) => ({senderKind: "catch",
      senderId: "catch", granted: status === "optedIn" ?
        ["whatsapp:eventOperations"] : [], grants: {
        "whatsapp:eventOperations": {status,
          endpointE164: phone, receiptId: null}}});
    const run = async (prepare: (h: ReturnType<typeof setup>) => void) => {
      const h = setup({whatsapp: true});
      prepare(h);
      await h.cancel();
      return h;
    };
    // messageRules keeps WhatsApp off, whatever an environment's config says.
    const off = await run((h) => h.store.write(
      "users/web/contactPermissions/catch", grant("optedIn")));
    assert.deepEqual(off.texts, []);
    assert.ok(off.heard().includes("dev@example.com"));
    const stopped = await run((h) => {
      h.store.write("users/web/contactPermissions/catch", grant("optedIn"));
      h.store.write("catchWhatsappEndpointStops/" +
        catchStopId(SCOPE, catchEndpointHash(phone)), {stopped: true});
    });
    assert.deepEqual(stopped.texts, []);
    assert.ok(stopped.heard().includes("dev@example.com"));
  });

test("every WhatsApp template gets exactly the words it asks for", () => {
  for (const kind of ["booked", "changed", "cancelled", "reminder"] as const) {
    const {whatsapp} = renderEventNotice({kind, eventId: "event",
      event: {...EVENT, name: "Lantern\n  Supper"} as unknown as EventDocument,
      organizerName: null, guestName: null, waiting: false, places: 1});
    const {snapshot, text} = CATCH_TEMPLATES[whatsapp!.template];
    assert.deepEqual(Object.keys(whatsapp!.variables).sort(),
      [...snapshot.variableNames].sort(), kind);
    const said = text(whatsapp!.variables);
    assert.doesNotMatch(said, /undefined/u);
    // Nothing may touch the end of a link, or a tap opens the wrong page.
    assert.doesNotMatch(said, /https:\S+[.,](?:\s|$)/u);
    assert.match(said, /Lantern Supper/u);
    assert.match(said, /Reply STOP/u);
  }
});
