import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {Firestore} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import type {TransactionalEmail} from "../../../platform/email/emailProvider";
import type {
  EventContestDocument,
  EventSuccessAssignmentDocument,
  EventSuccessPlanDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {FakeFirestore} from "../../../platform/operations/testFirestore";
import type {FcmParams} from "../../../platform/push/notifications";
import {contractValidator} from
  "../../../platform/testing/contractTestValidators";
import type {BridgeConfig} from "../transactional/config";
import type {AccountContact} from "../transactional/registry";
import {TransactionalMessageWorker} from "../transactional/worker";
import {type PhotosReadyDeps, tellEventGuestsPhotosReadyHandler} from
  "./photosReady";
import {boardChanged, groupChanged, planChanged} from "./triggers";
import {seededRecord} from
  "../../../platform/testing/storedRecord";

// Four kinds of guest: one with the app, one who signed in on the website and
// added an email, one the host only has an email for, and one nobody can
// reach. Each hears each thing once.

type Data = Record<string, unknown>;
const NOW = Date.UTC(2027, 0, 9, 8);
const MINUTE = 60_000;
const validRecord = contractValidator("EventRunUpdateDocument");
const off = {email: false, whatsapp: false};
const config = (email: boolean): BridgeConfig => ({lanes: {
  guestPaymentReceipt: off, hostMembershipRenewalReminder: off,
  paymentRequest: off, eventRunUpdate: {email, whatsapp: false},
}, catchWhatsapp: null});

const ACCOUNTS: Record<string, AccountContact> = Object.fromEntries([
  ["app", "asha@example.com"], ["web", "dev@example.com"], ["quiet", null],
].map(([uid, email]) => [uid, {uid, email, phoneE164: null,
  displayName: null, disabled: false} as AccountContact]));

const GUESTS: Record<string, Data> = {
  asha: {displayName: "Asha Rao", linkedUid: "app"},
  dev: {displayName: "Dev Shah", linkedUid: "web"},
  mira: {displayName: "Mira Sen", linkedUid: null, email: "mira@example.com"},
  noor: {displayName: "Noor Ali", linkedUid: "quiet"},
};

function setup({plan = {}, event = {}, enabled = true, email = true}: {
  plan?: Data; event?: Data; enabled?: boolean; email?: boolean;
} = {}) {
  const store = new FakeFirestore();
  store.write("organizers/org", seededRecord("organizers/org", {name: "Lantern Games", hostUserId: "host",
    ownerUserId: "host", hostUserIds: ["host"]}));
  store.write("events/event", seededRecord("events/event", {organizerId: "org", name: "Lantern Cup",
    status: "active", eventTimezone: "America/New_York",
    startTime: Timestamp.fromMillis(NOW - MINUTE),
    endTime: Timestamp.fromMillis(NOW + 300 * MINUTE),
    eventFormat: {version: 1, activityKind: "openActivity",
      interactionModel: "teamRotations"},
    runtimeAccess: {enabled: true, publicRuntimeId: "runtime1-public-page-01"}, ...event}));
  store.write("eventSuccessPlans/event", seededRecord("eventSuccessPlans/event", {eventId: "event",
    organizerId: "org", status: "live", selectedModuleIds: ["micro_pods"],
    entry: {kind: "pair", minMembers: 1, maxMembers: 2, placeSolo: true},
    progression: {kind: "knockout", thirdPlace: false, matchMinutes: 20,
      changeoverMinutes: 5},
    result: {kind: "match", allowDraw: false},
    messages: ["start", "upNext", "results"], structureConfig: {}, ...plan}));
  store.write("billingNoticeSettings/platform", seededRecord("billingNoticeSettings/platform", {schemaVersion: 1, email: {
    provider: "resend", accountId: "acct-1", from: "events@example.com",
    credentialVersion: "projects/p/secrets/email/versions/1"},
  updatedAtMillis: 5}));
  for (const [id, row] of Object.entries(GUESTS)) {
    store.write(`eventAttendees/${id}`, seededRecord(`eventAttendees/${id}`, {eventId: "event", organizerId: "org",
      status: "checkedIn", ...row}));
  }
  store.write("users/app", seededRecord("users/app", {uid: "app"}));
  store.write("users/app/pushInstallations/phone", seededRecord("users/app/pushInstallations/phone", {token: "phone-1",
    appRole: "consumer", updatedAt: Timestamp.fromMillis(NOW)}));
  store.write("eventEntries/lanterns", seededRecord("eventEntries/lanterns", {eventId: "event", kind: "pair",
    name: "Lanterns", attendeeIds: ["asha", "dev"]}));
  store.write("eventEntries/rivers", seededRecord("eventEntries/rivers", {eventId: "event", kind: "pair",
    name: "Rivers", attendeeIds: ["mira", "noor"]}));

  const db = store as unknown as Firestore;
  const emails: TransactionalEmail[] = [];
  const pushes: FcmParams[] = [];
  const clock = {now: NOW};
  const account = async (uid: string) => ACCOUNTS[uid] ?? null;
  const worker = new TransactionalMessageWorker(db, {
    config: () => config(email), account, now: () => clock.now,
    channels: {whatsapp: async () => null, email: async () =>
      async (message) => {
        emails.push(message);
        return {kind: "accepted", providerMessageId: `email-${emails.length}`};
      }},
  });
  const deps: PhotosReadyDeps = {
    enabled: () => enabled, now: () => clock.now, config: () => config(email),
    account, firestore: () => db, checkRateLimit: async () => undefined,
    sendNotification: async (push) => {
      pushes.push(push);
    },
    deliver: (_db, id) => worker.process(id),
  };
  /** Who heard what since the last look. */
  const heard = () => {
    const all = [
      ...pushes.splice(0).map(({token, body}) => [token, body]),
      ...emails.splice(0).map(({to, text}) => [to, text.split("\n")[2]]),
    ];
    return Object.fromEntries(all) as Record<string, string>;
  };
  const records = () => store.entries()
    .filter(([path]) => path.startsWith("eventRunUpdates/"))
    .map(([, value]) => value);
  return {store, db, deps, clock, heard, emails, pushes, records};
}

type Contest = EventContestDocument["contests"][number];
const side = (entryId: string) => ({entryId, fromContestId: null,
  takes: null});
const contest = (change: Partial<Contest> = {}): Contest => ({
  id: "knockout-1", stage: "knockout", poolIndex: null, roundIndex: 0,
  order: 0, sides: [side("lanterns"), side("rivers")], status: "scheduled",
  resourceUnitId: "c2", startsAtMillis: NOW + 10 * MINUTE,
  endsAtMillis: NOW + 30 * MINUTE, notBeforeMillis: null,
  chosenResourceUnitId: null, reports: [], scores: null, winnerEntryId: null,
  ...change} as Contest);
const board = (change: Partial<EventContestDocument> = {}) => ({
  eventId: "event", organizerId: "org", revision: 1,
  shownAt: Timestamp.fromMillis(NOW), revealedAt: null,
  progression: {kind: "knockout", thirdPlace: false, matchMinutes: 20,
    changeoverMinutes: 5}, result: {kind: "match", allowDraw: false},
  entries: [["lanterns", "Lanterns"], ["rivers", "Rivers"]]
    .map(([entryId, name]) => ({entryId, name, withdrawn: false})),
  resources: [{id: "c1", label: "Court 1"}, {id: "c2", label: "Court 2"}],
  contests: [contest()], placings: [], ...change,
}) as unknown as EventContestDocument;

/** Saves the board and runs what its trigger runs, twice as retries do. */
async function save(h: ReturnType<typeof setup>,
  before: EventContestDocument | undefined, after: EventContestDocument) {
  h.store.write("eventContests/event",
    seededRecord("eventContests/event", after as unknown as Data));
  const told = await boardChanged(h.db, "event", before, after, h.deps);
  assert.equal(await boardChanged(h.db, "event", before, after, h.deps), 0);
  return told;
}

test("each kind of guest hears each thing once, the one way that reaches them",
  async () => {
    const h = setup();
    const hidden = board({shownAt: null});
    assert.equal(await save(h, undefined, hidden), 0);

    const shown = board();
    assert.equal(await save(h, hidden, shown), 3);
    assert.deepEqual(h.heard(), {
      "phone-1": "You're playing with Dev. First match 3:10 AM, Court 2.",
      "dev@example.com":
        "You're playing with Asha. First match 3:10 AM, Court 2.",
      "mira@example.com":
        "You're playing with Noor. First match 3:10 AM, Court 2.",
    });

    const called = board({contests: [contest({status: "called"})]});
    await save(h, shown, called);
    assert.deepEqual(h.heard(), {
      "phone-1": "You're on now on Court 2 against Rivers.",
      "dev@example.com": "You're on now on Court 2 against Rivers.",
      "mira@example.com": "You're on now on Court 2 against Lanterns.",
    });
    // Called off and on again, nobody hears it twice; a new court is news.
    await save(h, called, shown);
    await save(h, shown, called);
    assert.deepEqual(h.heard(), {});
    const moved = board({contests: [contest({status: "called",
      resourceUnitId: "c1"})]});
    await save(h, called, moved);
    assert.equal(h.heard()["phone-1"],
      "You're on now on Court 1 against Rivers.");

    const final = board({contests: [contest({status: "final"})],
      placings: [{entryId: "lanterns", place: 1}, {entryId: "rivers",
        place: 2}]});
    await save(h, moved, final);
    assert.deepEqual(h.heard(), {
      "phone-1": "The results are out. You finished 1st of 2.",
      "dev@example.com": "The results are out. You finished 1st of 2.",
      "mira@example.com": "The results are out. You finished 2nd of 2.",
    });
    for (const record of h.records()) {
      assert.ok(validRecord(record), JSON.stringify(validRecord.errors));
    }
  });

test("an email says which event it is, and how to follow it", async () => {
  const h = setup();
  await save(h, undefined, board());
  const {subject, text} = h.emails.find(({to}) => to === "dev@example.com")!;
  assert.equal(subject, "Lantern Cup: your start time");
  assert.match(text, /^Hi Dev,/u);
  assert.match(text, /https:\/\/\S+runtime1/u);
  assert.match(text, /for Lantern Games\.$/u);
  assert.equal(h.pushes[0].eventId, "event");
});

test("a team hears when it presents, and who is next is told in time",
  async () => {
    const h = setup({plan: {
      entry: {kind: "team", minMembers: 1, maxMembers: 4, placeSolo: true},
      progression: {kind: "turns", turnMinutes: 5, changeoverMinutes: 1},
      result: {kind: "judged", minimumMark: 1, maximumMark: 10}}});
    h.store.write("eventEntries/lanterns", seededRecord("eventEntries/lanterns", {eventId: "event", kind: "team",
      name: "Lanterns", attendeeIds: ["asha", "dev"]}));
    const turn = (order: number, entryId: string, change = {}) => contest({
      id: `turn-${order}`, stage: "turn", order, sides: [side(entryId)],
      resourceUnitId: "c1", startsAtMillis: NOW + (order + 1) * 10 * MINUTE,
      ...change});
    const judged = {result: {kind: "judged" as const, minimumMark: 1,
      maximumMark: 10}};
    const shown = board({...judged,
      contests: [turn(0, "rivers"), turn(1, "lanterns")]});
    await save(h, undefined, shown);
    assert.equal(h.heard()["phone-1"],
      "Your team is Lanterns, with Dev. You're on stage at 3:20 AM.");
    const called = board({...judged, contests: [
      turn(0, "rivers", {status: "called"}), turn(1, "lanterns")]});
    await save(h, shown, called);
    assert.deepEqual(h.heard(), {
      "phone-1": "You're on stage next. Come to the stage.",
      "dev@example.com": "You're on stage next. Come to the stage.",
      "mira@example.com": "You're on stage now."});
    // Judges' marks stay secret until the host reveals them.
    const marked = board({...judged, contests: [
      turn(0, "rivers", {status: "final"}),
      turn(1, "lanterns", {status: "final"})]});
    await save(h, called, marked);
    assert.deepEqual(h.heard(), {});
    await save(h, marked, {...marked, revealedAt: Timestamp.fromMillis(NOW),
      placings: [{entryId: "lanterns", place: 1}]} as EventContestDocument);
    assert.deepEqual(h.heard(), {
      "phone-1": "The results are out. Lanterns finished 1st of 2.",
      "dev@example.com": "The results are out. Lanterns finished 1st of 2.",
      "mira@example.com": "The results are out."});
  });

test("nothing goes out that nobody chose, or that can't be sent", async () => {
  for (const options of [
    {enabled: false},
    {plan: {messages: undefined}},
    {plan: {messages: ["results"]}},
    // The host reveals these groups on screen, so a message would spoil it.
    {plan: {selectedModuleIds: ["micro_pods", "live_reveal"]}},
    {event: {status: "cancelled"}},
    {event: {synthetic: true}},
  ]) {
    const h = setup(options);
    assert.equal(await save(h, undefined, board()), 0, JSON.stringify(options));
    assert.deepEqual(h.heard(), {});
    assert.deepEqual(h.records(), []);
  }
  // Turning event updates off in the app silences the phone, not the email.
  const muted = setup();
  muted.store.write("users/app", seededRecord("users/app", {uid: "app", prefsRunStatusUpdates: false}));
  await save(muted, undefined, board());
  assert.ok("asha@example.com" in muted.heard());
  // With email off, only the app is left, and nobody is marked as told.
  const h = setup({email: false});
  assert.equal(await save(h, undefined, board()), 1);
  assert.deepEqual(Object.keys(h.heard()), ["phone-1"]);
  assert.equal(h.records().length, 1);
});

test("someone who gave up their place, or booked twice, isn't told twice",
  async () => {
    const h = setup();
    h.store.write("eventAttendees/mira", seededRecord("eventAttendees/mira", {eventId: "event",
      ...GUESTS.mira, status: "cancelled"}));
    h.store.write("eventAttendees/asha2", seededRecord("eventAttendees/asha2", {eventId: "event",
      ...GUESTS.asha, status: "registered"}));
    h.store.write("eventEntries/rivers", seededRecord("eventEntries/rivers", {eventId: "event", kind: "pair",
      name: "Rivers", attendeeIds: ["mira", "asha2"]}));
    await save(h, undefined, board());
    assert.equal(h.pushes.length, 1);
    assert.deepEqual(Object.keys(h.heard()).sort(),
      ["dev@example.com", "phone-1"]);
  });

test("a call that goes out late is dropped", async () => {
  const h = setup();
  const shown = board({contests: [contest({status: "called"})]});
  h.deps.deliver = async () => undefined;
  await save(h, undefined, shown);
  h.clock.now += 20 * MINUTE;
  const queued = h.store.entries().find(([path, row]) =>
    path.startsWith("deliveryMessages/") && row.status !== "delivered")!;
  const emails: unknown[] = [];
  const result = await new TransactionalMessageWorker(h.db, {
    config: () => config(true), now: () => h.clock.now,
    account: async (uid) => ACCOUNTS[uid], channels: {
      whatsapp: async () => null,
      email: async () => async (message) => {
        emails.push(message);
        return {kind: "accepted", providerMessageId: "email-late"};
      }},
  }).process(queued[0].split("/")[1]);
  assert.equal(result.status, "done");
  assert.deepEqual(emails, []);
});

test("an event without matches tells each guest their group and next court",
  async () => {
    const h = setup({plan: {
      entry: {kind: "person", minMembers: 1, maxMembers: 1, placeSolo: true},
      progression: {kind: "rounds"}, result: {kind: "points"}}});
    const base = {eventId: "event", organizerId: "org", uid: "app",
      moduleId: "micro_pods", unitLabel: "Table 3", peerUids: ["web"]};
    const show = async (after: Data, before?: Data) => {
      h.store.write(
        `eventSuccessAssignments/event_${after.moduleId as string}_app`,
        seededRecord(`eventSuccessAssignments/event_${after.moduleId as string}_app`, after));
      const args = [before, after] as unknown as
        [EventSuccessAssignmentDocument, EventSuccessAssignmentDocument];
      await groupChanged(h.db, ...args, h.deps);
      assert.equal(await groupChanged(h.db, ...args, h.deps), 0);
      return h.heard();
    };
    assert.deepEqual(await show(base),
      {"phone-1": "You're in Table 3, with Dev."});
    const slot = (roundIndex: number) => ({roundIndex,
      label: `Round ${roundIndex + 1}`, courtIndex: 1, peerUid: "web",
      partnerUid: "web", opponentUids: ["quiet", "quiet-two"]});
    const round1 = {...base, moduleId: "guided_rotations",
      rotationSlots: [slot(0)]};
    assert.deepEqual(await show(round1),
      {"phone-1": "Round 1: Court 2, with Dev, against Noor."});
    assert.deepEqual(await show({...round1,
      rotationSlots: [slot(0), slot(1)]}, round1),
    {"phone-1": "Round 2: Court 2, with Dev, against Noor."});

    const plan = h.store.read("eventSuccessPlans/event") as unknown as
      EventSuccessPlanDocument;
    const done = {...plan, status: "complete"} as EventSuccessPlanDocument;
    assert.equal(await planChanged(h.db, "event", plan, done, h.deps), 0);
    h.store.write("eventSuccessStandings/event", seededRecord("eventSuccessStandings/event", {eventId: "event"}));
    assert.equal(await planChanged(h.db, "event", plan, done, h.deps), 3);
    assert.equal(await planChanged(h.db, "event", plan, done, h.deps), 0);
    assert.equal(h.heard()["phone-1"], "The results are out.");
  });

test("the host tells the guests who came that the photos are ready",
  async () => {
    const h = setup({plan: {messages: undefined}});
    h.store.write("eventAttendees/dev", seededRecord("eventAttendees/dev", {eventId: "event", ...GUESTS.dev,
      status: "registered"}));
    const press = (action: string, uid = "host") =>
      tellEventGuestsPhotosReadyHandler({auth: {uid, token: {}},
        data: {eventId: "event", action}} as CallableRequest<unknown>, h.deps);
    const refused = (reason: string) => (error: {details?: Data}) =>
      error.details?.reason === reason;
    assert.deepEqual(await press("view"), {eventId: "event", available: true,
      newlyTold: 0, toldAtMillis: null});
    await assert.rejects(press("send", "app"), {code: "permission-denied"});
    h.store.write("eventHostPhotos/one", seededRecord("eventHostPhotos/one", {eventId: "event", status: "held"}));
    await assert.rejects(press("send"), refused("no_photos"));
    h.store.write("eventHostPhotos/two", seededRecord("eventHostPhotos/two", {eventId: "event"}));
    assert.deepEqual(await press("send"), {eventId: "event", available: true,
      newlyTold: 2, toldAtMillis: NOW});
    assert.deepEqual(h.heard(), {
      "mira@example.com": "The photos from the event are ready to see.",
      "phone-1": "The photos from the event are ready to see."});
    assert.equal((await press("send")).newlyTold, 0);
    // Someone checked in late still hears it when the host presses again.
    h.store.write("eventAttendees/dev", seededRecord("eventAttendees/dev", {eventId: "event", ...GUESTS.dev,
      status: "checkedIn"}));
    assert.equal((await press("send")).newlyTold, 1);
    assert.deepEqual(Object.keys(h.heard()), ["dev@example.com"]);

    const silent = setup({enabled: false});
    await assert.rejects(tellEventGuestsPhotosReadyHandler({
      auth: {uid: "host", token: {}}, data: {eventId: "event", action: "send"},
    } as CallableRequest<unknown>, silent.deps), refused("messages_off"));
  });
