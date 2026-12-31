/* eslint-disable max-len */
import assert from "node:assert/strict";
import test from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {FakeFirestore} from "../../../platform/operations/testFirestore";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {BRAND} from "../../../platform/generated/brand";
import {schemaErrorMessages} from "../../../platform/generated/schemaValidationRuntime";
import {adminGetInboxItemHandler, adminListInboxItemsHandler, adminUpdateInboxItemHandler} from "./callables";
import {isHostLead, leadReplyDraft} from "./leads";
import type {InboxItemDocument} from "./model";
import {searchTerms, searchTokens} from "./search";
import {syncInboxSource} from "./store";

const valid = (name: string, value: unknown) => {
  const validator = contractValidator(name);
  assert.equal(validator(value), true, schemaErrorMessages(validator as never).join("; "));
};
type Token = Record<string, boolean>;
const support: Token = {support: true};
const associate: Token = {salesStaff: true};
const owner: Token = {adminOwner: true};

/** Monday 2 Nov 2026, 15:30 in India. */
const start = new Date("2026-11-02T10:00:00.000Z");

function lead(kind: string | null, overrides: Record<string, unknown> = {}) {
  return {source: "website", status: "needs_identity_review", revision: 1, fullName: "Kavya Rao", phone: "+919812345678", city: "mumbai",
    createdAt: "2026-11-02T08:00:00.000Z", ...(kind ? {leadKind: kind, lead: {sourcePage: "/guides/", [kind]: {format: "run_clubs"}}} : {}),
    ...overrides};
}

async function harness() {
  const db = new FakeFirestore();
  const firestore = db as unknown as FirebaseFirestore.Firestore;
  let now = start;
  const deps = {firestore: () => firestore, serverTimestamp: () => "SERVER_TIMESTAMP" as never, now: () => now};
  const setNow = (value: string) => {
    now = new Date(value);
  };
  const request = (data: unknown, token: Token, uid: string) =>
    ({auth: {uid, token}, data, rawRequest: {headers: {}}}) as unknown as CallableRequest<unknown>;
  const add = async (id: string, data: Record<string, unknown>) => {
    db.write(`salesInboundIntents/${id}`, data);
    await syncInboxSource(firestore, "salesInboundIntent", id, data, now);
  };
  const list = async (data: Record<string, unknown> = {}, token = support, uid = "dev") => {
    const page = await adminListInboxItemsHandler(request({scope: "waiting", type: null, city: null, limit: 25, cursor: null, ...data}, token, uid), deps);
    valid("AdminListInboxItemsCallableResponse", page);
    return page;
  };
  const get = async (itemId: string, token = support, uid = "dev") => {
    const detail = await adminGetInboxItemHandler(request({itemId}, token, uid), deps);
    valid("AdminGetInboxItemCallableResponse", detail);
    return detail;
  };
  const update = async (itemId: string, data: Record<string, unknown>, token = support, uid = "dev") => {
    const result = await adminUpdateInboxItemHandler(request({itemId, assigneeUid: null, snoozedUntil: null, note: null, ...data}, token, uid), deps);
    valid("AdminUpdateInboxItemCallableResponse", result);
    return result.item;
  };
  for (const [uid, displayName, role] of [["dev", "Dev Menon", "support"], ["riya", "Riya Sharma", "salesStaff"], ["meher", "Meher Shah", "adminOwner"]]) {
    db.write(`adminRoleAssignments/${uid}`, {displayName, roles: [role], status: "active"});
  }
  await add("guide", lead("guide"));
  await add("alerts", lead("city_alerts", {fullName: "Asha Iyer", phone: "+919700000001", createdAt: "2026-11-02T07:00:00.000Z"}));
  const request1 = {requestId: "req-1", kind: "nomination", market: "mumbai", seed: {name: "Moonmoth", urls: ["https://luma.com/moonmoth"]},
    submittedBy: {role: "associate", uid: "riya", partnerId: null}, submittedAt: "2026-10-28T16:11:00.000Z", origin: null};
  await syncInboxSource(firestore, "supplyIntakeRequest", "req-1", {request: request1, status: "completed", result: {gaps: []},
    createdAt: "2026-10-28T16:11:00.000Z"}, now);
  await syncInboxSource(firestore, "takedownRequest", "td-1", undefined, now);
  return {db, firestore, add, list, get, update, setNow};
}

const ids = (page: {items: Array<{itemId: string}>}) => page.items.map((item) => item.itemId);

test("Sales sees host leads only, whatever it asks for, and everyone else's items stay hidden", async () => {
  const h = await harness();
  assert.deepEqual(ids(await h.list()), ["supply-req-1", "enquiry-alerts", "enquiry-guide"]);
  for (const ask of [{}, {leads: false}, {search: "asha"}, {search: "moonmoth"}, {type: "listing"}]) {
    const page = await h.list(ask, associate, "riya");
    assert.ok(ids(page).every((id) => id === "enquiry-guide"), JSON.stringify(ask));
    assert.equal(page.totals.types.listing, 0);
  }
  const page = await h.list({}, associate, "riya");
  assert.deepEqual(ids(page), ["enquiry-guide"]);
  assert.equal(page.totals.types.all, 1);
  assert.equal(page.totals.scopes.waiting, 1);
  await assert.rejects(h.get("enquiry-alerts", associate, "riya"), /not found/);
  await assert.rejects(h.update("enquiry-alerts", {action: "reply"}, associate, "riya"), /not found/);
  // Their own nomination opens, but it is not theirs to work.
  assert.equal((await h.get("supply-req-1", associate, "riya")).canWork, false);
  await assert.rejects(h.update("supply-req-1", {action: "snooze", snoozedUntil: "2026-11-04T00:00:00.000Z"}, associate, "riya"), /not found/);
  await assert.rejects(h.list({}, {financeViewer: true}), /not authorized/);
  assert.deepEqual(ids(await h.list({leads: true}, owner, "meher")), ["enquiry-guide"]);
});

test("each person is offered only what the Sales service would let them do", async () => {
  const h = await harness();
  const offered = async (token: Token, uid: string) => {
    const {lead: offer} = await h.get("enquiry-guide", token, uid);
    return [offer?.canLink, offer?.canFollowUp, offer?.canSendTemplate];
  };
  assert.deepEqual(await offered(support, "dev"), [false, false, true]);
  assert.deepEqual(await offered(associate, "riya"), [false, true, false]);
  assert.deepEqual(await offered(owner, "meher"), [true, true, true]);
  const {lead: offer} = await h.get("enquiry-guide", associate, "riya");
  assert.equal(offer?.intentRevision, 1);
  assert.equal(offer?.whatsapp?.phone, "+919812345678");
  assert.match(offer?.whatsapp?.message ?? "", new RegExp(`^Hi Kavya, this is Riya from ${BRAND.name}\\. You asked for our run clubs guide`, "u"));
  assert.equal((await h.get("supply-req-1")).lead, null);
  await assert.rejects(h.update("enquiry-guide", {action: "followUp", followUpAt: "2026-11-05T04:30:00.000Z"}), /Only Sales/);
  await assert.rejects(h.update("enquiry-guide", {action: "assign", assigneeUid: "dev"}, associate, "riya"), /Ask an admin/);
});

test("the first reply stops the deadline, is timed in working hours, and can be taken back", async () => {
  const h = await harness();
  assert.equal((await h.get("enquiry-guide")).item.replyDueAt, "2026-11-03T08:00:00.000Z");
  h.setNow("2026-11-03T08:30:00.000Z");
  assert.deepEqual((await h.list()).replies, {overdue: 2, weekCount: 0, weekMedianMinutes: null});
  const replied = await h.update("enquiry-guide", {action: "reply"}, associate, "riya");
  assert.deepEqual(replied.firstReply, {at: "2026-11-03T08:30:00.000Z", workingMinutes: 570, byName: "Riya Sharma"});
  assert.equal(replied.replyDueAt, null);
  assert.equal(replied.state.code, "replied");
  assert.equal(replied.status, "waiting");
  assert.deepEqual((await h.list()).replies, {overdue: 1, weekCount: 1, weekMedianMinutes: 570});

  // A second tap keeps the first, and so does the next write of the source.
  h.setNow("2026-11-03T10:00:00.000Z");
  assert.equal((await h.update("enquiry-guide", {action: "reply"})).firstReply?.at, "2026-11-03T08:30:00.000Z");
  await h.add("guide", lead("guide", {fullName: "Kavya R"}));
  const kept = await h.get("enquiry-guide");
  assert.equal(kept.item.firstReply?.byName, "Riya Sharma");
  assert.equal(kept.item.state.code, "replied");
  assert.equal(kept.journey.filter((step) => step.title === "Replied on WhatsApp").length, 1);

  const undone = await h.update("enquiry-guide", {action: "undoReply"}, associate, "riya");
  assert.equal(undone.firstReply, null);
  assert.equal(undone.state.code, "reply_on_whatsapp");
  assert.equal(undone.replyDueAt, "2026-11-03T08:00:00.000Z");
  await assert.rejects(h.update("supply-req-1", {action: "reply"}), /Nobody is waiting/);
});

test("closing a lead with what was said counts as its reply; the week leaves out older ones", async () => {
  const h = await harness();
  await h.update("enquiry-guide", {action: "dismiss", note: "Sent the guide."});
  assert.equal((await h.list()).replies?.weekMedianMinutes, 120);
  h.setNow("2026-11-10T10:00:00.000Z");
  assert.equal((await h.list()).replies?.weekCount, 0);
});

test("a follow-up is listed on its day, for whoever has the lead, until the lead closes", async () => {
  const h = await harness();
  const at = "2026-11-05T04:30:00.000Z";
  const set = await h.update("enquiry-guide", {action: "followUp", followUpAt: at, note: "Back from travel"}, associate, "riya");
  assert.equal(set.followUpAt, at);
  assert.equal(set.assigneeName, "Riya Sharma");
  assert.equal((await h.get("enquiry-guide")).journey.at(-1)?.detail, "Thu, 5 Nov · Back from travel");
  assert.deepEqual(ids(await h.list({scope: "followUps"}, associate, "riya")), ["enquiry-guide"]);
  assert.deepEqual(ids(await h.list({scope: "followUps"}, associate, "karan")), []);
  assert.deepEqual(ids(await h.list({scope: "followUps", leads: true}, owner, "meher")), ["enquiry-guide"]);
  await h.add("guide", lead("guide"));
  assert.equal((await h.get("enquiry-guide")).item.followUpAt, at);
  await assert.rejects(h.update("enquiry-guide", {action: "followUp", followUpAt: "2026-11-01T00:00:00.000Z"}, owner, "meher"), /next six months/);
  await assert.rejects(h.update("enquiry-alerts", {action: "followUp", followUpAt: at}, owner, "meher"), /Only a host lead/);
  await h.add("guide", lead("guide", {status: "linked", organizerId: "org-1", linkedAt: "2026-11-02T11:00:00.000Z"}));
  assert.deepEqual(ids(await h.list({scope: "followUps"}, owner, "meher")), []);
});

test("a search covers the whole scope, by any word or the phone number, a page at a time", async () => {
  const h = await harness();
  for (let index = 0; index < 30; index += 1) {
    await h.add(`more-${index}`, lead("demo", {fullName: `Quiz Host ${index}`, phone: `+9198000000${10 + index}`,
      createdAt: new Date(start.getTime() - (100 - index) * 60_000).toISOString()}));
  }
  const first = await h.list({search: "quiz ho", limit: 20});
  assert.equal(first.items.length, 20);
  assert.equal(first.totals.types.all, 30);
  assert.equal(first.items[0].itemId, "enquiry-more-0");
  const second = await h.list({search: "quiz ho", limit: 20, cursor: first.nextCursor});
  assert.deepEqual(ids(second), Array.from({length: 10}, (_, index) => `enquiry-more-${20 + index}`));
  assert.equal(second.nextCursor, null);
  assert.deepEqual(ids(await h.list({search: "98123 45678"})), ["enquiry-guide"]);
  assert.deepEqual(ids(await h.list({search: "+91 98123 45678"})), ["enquiry-guide"]);
  assert.deepEqual(ids(await h.list({search: "kavya quiz"})), []);
  assert.equal((await h.list({search: "moonmoth"})).totals.scopes.waiting, 1);
  await h.update("enquiry-guide", {action: "dismiss", note: "Sent the guide."});
  assert.deepEqual(ids(await h.list({search: "kavya", scope: "done"})), ["enquiry-guide"]);
});

test("an item from before search and deadlines still lists, and the next pass fills it in", async () => {
  const h = await harness();
  const path = "adminInboxItems/enquiry-guide";
  const stored = h.db.read(path) as unknown as InboxItemDocument;
  const {salesLead: _lead, replyDueAt: _due, firstReply: _reply, followUpAt: _follow, searchTokens: _tokens, ...old} = stored; // eslint-disable-line @typescript-eslint/no-unused-vars
  h.db.write(path, old as never);
  assert.equal((await h.list({type: "lead"})).items.at(-1)?.replyDueAt, "2026-11-03T08:00:00.000Z");
  assert.deepEqual(ids(await h.list({}, associate, "riya")), []);
  await h.add("guide", lead("guide"));
  assert.deepEqual(h.db.read(path), {...stored});
});

test("a guest's city alert or guest app link is not Sales'; a host's is", () => {
  assert.equal(isHostLead(lead("city_alerts")), false);
  assert.equal(isHostLead(lead("app_link", {lead: {appLink: {app: "consumer"}}})), false);
  assert.equal(isHostLead(lead("app_link", {lead: {appLink: {app: "host"}}})), true);
  assert.equal(isHostLead(lead(null)), true);
});

test("the ready message names who writes, falls back without names, and fits a booked walkthrough", () => {
  const intent = {sourceKind: "salesInboundIntent" as const};
  assert.match(leadReplyDraft(intent, lead(null, {fullName: null}), null), new RegExp(`^Hi, this is ${BRAND.name}\\. Thank you for asking`, "u"));
  assert.match(leadReplyDraft({sourceKind: "walkthroughBooking"}, {name: "Asha Iyer", slot: {label: "Mon 16 Nov, 11:00 IST"}}, "Dev Menon"),
    /^Hi Asha, this is Dev .*You booked a walkthrough for Mon 16 Nov, 11:00 IST\. Does that time still suit you\?$/u);
});

test("search words are cut to beginnings and a removed item keeps none", async () => {
  assert.deepEqual(searchTerms("  The LANTERN  "), ["lantern", "the"]);
  assert.deepEqual(searchTerms("a"), []);
  assert.ok(searchTokens(["Hillfort Run Club", null]).includes("hillf"));
  const h = await harness();
  await syncInboxSource(h.firestore, "salesInboundIntent", "guide", undefined, start);
  assert.deepEqual((h.db.read("adminInboxItems/enquiry-guide") as unknown as InboxItemDocument).searchTokens, []);
});
