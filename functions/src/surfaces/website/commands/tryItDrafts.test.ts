import assert from "node:assert/strict";
import test from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {MetaProviderError} from "../../../platform/delivery/organizerWhatsappProvider";
import {FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {schemaErrorMessages} from "../../../platform/generated/schemaValidationRuntime";
import {CATCH_TEMPLATES, type CatchTemplateName} from "../../../domain/messaging/catchMessaging/catchTemplates";
import {getTryItDraftsHandler, sendTryItDraftsLinkHandler, type TryItDraftsDeps} from "./tryItDrafts";
import {keepUntilDate, remindDueTryItDrafts, sendDraftsLink, type DraftsWhatsappDeps} from "./tryItDraftsWhatsapp";
import {TRY_IT_WORKSPACES, type StoredTryItWorkspace} from "./workspace";

// Every name and number below is fictional.

const UID = "visitor-1";
const PHONE = "+919000000002";
const ORGANIZER = "AbCdEfGhIjKlMnOpQrSt";
const EXPIRES = "2026-12-18T08:00:00.000Z";
const validate = {
  drafts: contractValidator("GetTryItDraftsCallableResponse"),
  link: contractValidator("SendTryItDraftsLinkCallableResponse"),
  pointer: contractValidator("TryItWorkspaceDocument"),
};

function valid(validator: ((value: unknown) => boolean) & {errors?: unknown}, value: unknown) {
  assert.equal(validator(value), true, schemaErrorMessages(validator as never).join("; "));
}

function setup(options: {link?: boolean; reminder?: boolean; now?: string; phone?: string | null} = {}) {
  const db = new FakeFirestore();
  let clock = Date.parse(options.now ?? "2026-11-20T08:00:00.000Z");
  let failure: unknown = null;
  const sent: Array<{to: string; template: CatchTemplateName; variables: Record<string, string>; type: string}> = [];
  const whatsapp: DraftsWhatsappDeps = {
    config: () => ({linkEnabled: options.link ?? true, reminderEnabled: options.reminder ?? true, wabaId: "123", phoneNumberId: "456"}),
    db: () => db as unknown as FirebaseFirestore.Firestore,
    nowMillis: () => clock,
    sender: (type) => async () => async (to, template, variables) => {
      if (failure) throw failure;
      sent.push({to, template, variables, type});
      return `wamid.${sent.length}`;
    },
    findUidByPhone: async () => null,
    phoneOf: async () => options.phone === undefined ? PHONE : options.phone,
  };
  const deps: TryItDraftsDeps = {
    firestore: whatsapp.db,
    checkRateLimit: (async () => undefined) as never,
    whatsapp: whatsapp.config,
    sendLink: (uid, phone) => sendDraftsLink(whatsapp, {uid, phone}),
  };
  const seed = (pointer: Partial<StoredTryItWorkspace> = {}, organizer: Record<string, unknown> = {}) => {
    db.put(`organizers/${ORGANIZER}`, {name: "Driftwood Bay Runners", locationMarketId: "in-mh-mumbai", ownerUserId: UID,
      hostUserIds: [UID], publicPage: {publishStatus: "draft"}, ...organizer});
    db.put(`${TRY_IT_WORKSPACES}/${UID}`, {schemaVersion: 1, uid: UID, organizerId: ORGANIZER, generation: 1, state: "active",
      createdVia: {commandId: "workspace.ensure", surface: "website"}, createdAt: "2026-11-18T08:00:00.000Z",
      lastCommandAt: "2026-11-18T08:00:00.000Z", expiresAt: EXPIRES, keptAt: null, keptReason: null, expiredAt: null, ...pointer} as never);
  };
  return {db, deps, whatsapp, sent, seed,
    pointer: () => db.get(`${TRY_IT_WORKSPACES}/${UID}`) as unknown as StoredTryItWorkspace,
    at: (iso: string) => {
      clock = Date.parse(iso);
    },
    fail: (error: unknown) => {
      failure = error;
    }};
}

const call = (auth: unknown = {uid: UID, token: {phone_number: PHONE}}) =>
  ({data: {}, auth, rawRequest: {headers: {}, ip: "198.51.100.7"}}) as unknown as CallableRequest<unknown>;

const event = (name: string, extra: Record<string, unknown> = {}) => ({organizerId: ORGANIZER, name, publicationState: "private",
  status: "active", eventLocalDate: "2026-11-23", eventLocalStartTime: "06:30", ...extra});

test("only a phone-verified caller may open drafts or ask for the link", async () => {
  const {deps, seed} = setup();
  seed();
  for (const handler of [getTryItDraftsHandler, sendTryItDraftsLinkHandler]) {
    await assert.rejects(handler(call(null), deps), {code: "unauthenticated"});
    await assert.rejects(handler(call({uid: UID, token: {}}), deps), {code: "failed-precondition"});
  }
});

test("the drafts a phone made: newest first, with their guests and the date they are kept until", async () => {
  const {db, deps, seed, pointer} = setup();
  seed({tryItEventIds: ["evtOlder", "evtGone", "evtPublished", "evtNewer"], tryItFormIds: ["formOne"]});
  db.put("events/evtOlder", event("Guest list"));
  db.put("events/evtNewer", event("Salt Air Social Run"));
  db.put("eventAttendees/a1", {eventId: "evtNewer"});
  db.put("eventAttendees/a2", {eventId: "evtNewer"});
  db.put("organizerForms/formOne", {organizerId: ORGANIZER, status: "draft", title: "Runner sign-up"});
  const before = pointer();
  const response = await getTryItDraftsHandler(call(), deps);
  valid(validate.drafts, response);
  assert.deepEqual(response, {
    organizer: {organizerId: ORGANIZER, name: "Driftwood Bay Runners", marketId: "in-mh-mumbai", publishStatus: "draft"},
    deletesAt: EXPIRES,
    events: [{eventId: "evtNewer", name: "Salt Air Social Run", localDate: "2026-11-23", localStartTime: "06:30", guestCount: 2},
      {eventId: "evtOlder", name: "Guest list", localDate: "2026-11-23", localStartTime: "06:30", guestCount: 0}],
    forms: [{formId: "formOne", title: "Runner sign-up"}],
    whatsapp: {link: true, reminder: true},
  });
  assert.deepEqual(pointer(), before, "looking does not move the date");
});

test("no date is shown for drafts the sweep would keep", async () => {
  const opened = setup();
  opened.seed();
  opened.db.put(`users/${UID}/pushInstallations/phone`, {appRole: "host"});
  assert.equal((await getTryItDraftsHandler(call(), opened.deps)).deletesAt, null);
  const hosting = setup();
  hosting.seed();
  hosting.db.put("events/evtOwn", event("Made in the app"));
  assert.equal((await getTryItDraftsHandler(call(), hosting.deps)).deletesAt, null);
  const published = setup();
  published.seed({}, {publicPage: {publishStatus: "published"}});
  assert.equal((await getTryItDraftsHandler(call(), published.deps)).deletesAt, null);
});

test("nothing is shown to a caller with no drafts, deleted drafts, or an organizer that is no longer theirs", async () => {
  const none = setup();
  assert.equal((await getTryItDraftsHandler(call(), none.deps)).organizer, null);
  await assert.rejects(sendTryItDraftsLinkHandler(call(), none.deps), {code: "failed-precondition"});
  const expired = setup();
  expired.seed({state: "expired", expiresAt: null});
  assert.equal((await getTryItDraftsHandler(call(), expired.deps)).organizer, null);
  const moved = setup();
  moved.seed({}, {ownerUserId: "someone-else"});
  assert.equal((await getTryItDraftsHandler(call(), moved.deps)).organizer, null);
});

test("the link goes to the caller's own number once, and again only after the drafts change", async () => {
  const {deps, seed, sent, pointer, at, db} = setup();
  seed();
  const first = await sendTryItDraftsLinkHandler(call(), deps);
  valid(validate.link, first);
  assert.equal(first.status, "sent");
  assert.deepEqual(sent, [{to: PHONE, template: "host_drafts_link", type: "hostLeadReply", variables: {organizer_name: "Driftwood Bay Runners"}}]);
  valid(validate.pointer, pointer());
  assert.equal(pointer().linkSentAt, "2026-11-20T08:00:00.000Z");
  assert.equal((await sendTryItDraftsLinkHandler(call(), deps)).status, "already_sent");
  assert.equal(sent.length, 1);
  at("2026-11-22T08:00:00.000Z");
  db.put(`${TRY_IT_WORKSPACES}/${UID}`, {...pointer(), lastCommandAt: "2026-11-22T07:59:00.000Z"} as never);
  assert.equal((await sendTryItDraftsLinkHandler(call(), deps)).status, "sent");
});

test("with the switch off nothing is sent", async () => {
  const {deps, seed, sent, pointer} = setup({link: false});
  seed();
  assert.equal((await sendTryItDraftsLinkHandler(call(), deps)).status, "unavailable");
  assert.equal(sent.length, 0);
  assert.equal(pointer().linkSentAt, undefined);
});

test("a send WhatsApp refused is never called sent, on that press or the next", async () => {
  const {deps, seed, fail, pointer} = setup();
  seed();
  fail(new MetaProviderError("refused", 131026, 400));
  assert.equal((await sendTryItDraftsLinkHandler(call(), deps)).status, "failed");
  fail(null);
  assert.equal((await sendTryItDraftsLinkHandler(call(), deps)).status, "failed");
  assert.equal(pointer().linkSentAt, undefined);
});

const asked = {linkSentAt: "2026-11-20T08:00:00.000Z"};

test("the reminder goes once, one to three days before, to a host who asked for the link", async () => {
  const {whatsapp, seed, sent, at} = setup();
  seed(asked);
  at("2026-12-15T05:47:00.000Z");
  assert.deepEqual(await remindDueTryItDrafts(whatsapp), {}, "more than three days left");
  at("2026-12-16T05:47:00.000Z");
  assert.deepEqual(await remindDueTryItDrafts(whatsapp), {accepted: 1});
  assert.deepEqual(sent, [{to: PHONE, template: "host_drafts_reminder", type: "hostDraftsReminder",
    variables: {organizer_name: "Driftwood Bay Runners", keep_until: "18 December"}}]);
  at("2026-12-17T05:47:00.000Z");
  assert.deepEqual(await remindDueTryItDrafts(whatsapp), {replayed: 1});
  at("2026-12-18T05:47:00.000Z");
  assert.deepEqual(await remindDueTryItDrafts(whatsapp), {}, "too late to be a reminder");
  assert.equal(sent.length, 1);
});

test("the reminder skips hosts who never asked, whose drafts are kept, or who have no phone, and is off by its own switch", async () => {
  const now = "2026-12-16T05:47:00.000Z";
  const never = setup({now});
  never.seed();
  assert.deepEqual(await remindDueTryItDrafts(never.whatsapp), {not_asked: 1});
  const kept = setup({now});
  kept.seed(asked);
  kept.db.put(`users/${UID}/pushInstallations/phone`, {appRole: "host"});
  assert.deepEqual(await remindDueTryItDrafts(kept.whatsapp), {kept: 1});
  const gone = setup({now, phone: null});
  gone.seed(asked);
  assert.deepEqual(await remindDueTryItDrafts(gone.whatsapp), {no_phone: 1});
  const off = setup({now, reminder: false});
  off.seed(asked);
  assert.deepEqual(await remindDueTryItDrafts(off.whatsapp), {});
  for (const {sent} of [never, kept, gone, off]) assert.equal(sent.length, 0);
});

test("both messages say what they are, and the date reads where the organizer is", () => {
  assert.match(CATCH_TEMPLATES.host_drafts_link.text({organizer_name: "Driftwood Bay Runners"}), /private drafts for Driftwood Bay Runners/u);
  assert.match(CATCH_TEMPLATES.host_drafts_reminder.text({organizer_name: "Driftwood Bay Runners", keep_until: "18 December"}),
    /until 18 December, then they're deleted/u);
  assert.equal(keepUntilDate("2026-12-18T20:00:00.000Z", "in-mh-mumbai"), "19 December");
});
