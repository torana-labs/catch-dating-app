import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {runCallable} from "../../../platform/callables/callable";
import {FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {adminDeps, mark, ownerRequest, testPhone} from
  "../testRecords/testRecordsFixture";
import {adminGetHostSourcesSpec} from "./adminGetHostSources";

const at = (iso: string) => Timestamp.fromDate(new Date(iso));
const attribution = (values: Record<string, string>) => {
  const touch = {capturedAt: "2026-12-10T10:00:00.000Z",
    landingPath: "/run-clubs/", values};
  return {consentedAt: "2026-12-10T10:00:01.000Z", firstTouch: touch,
    lastTouch: touch};
};
const intent = (extra: Record<string, unknown>) => ({source: "website",
  phone: null, email: null, entryRoute: "/", organizerId: null,
  createdAt: at("2026-12-10T10:00:00Z"), ...extra});
const booking = (phone: string, uid: string,
  extra: Record<string, unknown> = {}) => ({phone, verifiedByUid: uid,
  sourcePage: "/start/walkthrough/", createdAt: "2026-12-12T10:00:00.000Z",
  ...extra});
const draft = (uid: string, organizerId: string,
  extra: Record<string, unknown> = {}) => ({uid, organizerId, state: "active",
  keptReason: null, createdAt: "2026-12-13T10:00:00.000Z", ...extra});
const bill = (organizerId: string, totalMinor: number) => ({organizerId,
  status: "sent", totalMinor, lines: []});

function report(seed: Record<string, Record<string, unknown>>,
  accounts: Record<string, string> = {}, data: Record<string, unknown> = {}) {
  const db = new FakeFirestore(seed);
  return runCallable(adminGetHostSourcesSpec(adminDeps(db, accounts)),
    ownerRequest({range: "30d", ...data}));
}

const counts = (result: Awaited<ReturnType<typeof report>>) =>
  Object.fromEntries(result.pages.map((row) => [row.path ?? row.kind,
    [row.counts.leads, row.counts.signedUp, row.counts.paying]]));

test("each person counts once, where they first got in touch", async () => {
  const result = await report({
    "salesInboundIntents/1": intent({phone: "+919000000001",
      leadKind: "guide", entryRoute: "/run-clubs/",
      acquisitionAttribution: attribution({utm_source: "meta",
        utm_medium: "paid_social", utm_campaign: "launch_2026"})}),
    // The same person books two days later.
    "walkthroughBookings/1": booking("+919000000001", "host-1"),
    "walkthroughBookings/2": booking("+919000000002", "host-2"),
    "organizers/org-1": {ownerUserId: "host-1"},
    "organizerBills/1": bill("org-1", 50000),
  }, {"+919000000001": "host-1"});
  assert.deepEqual(result.totals, {leads: 2, signedUp: 1, paying: 1});
  assert.deepEqual(counts(result), {"/run-clubs/": [1, 1, 1],
    "/start/walkthrough/": [1, 0, 0]});
  assert.equal(result.campaignKnown, 1);
  assert.deepEqual(result.campaigns, [{source: "meta", medium: "paid_social",
    campaign: "launch_2026", counts: {leads: 1, signedUp: 1, paying: 1}}]);
});

test("a wedding enquiry stored as the homepage says its page is unknown",
  async () => {
    const result = await report({
      "salesInboundIntents/old": intent({email: "a@example.com",
        programme: "weddings"}),
      "salesInboundIntents/new": intent({email: "b@example.com",
        programme: "weddings", entryRoute: "/weddings/apply/"}),
      "salesInboundIntents/odd": intent({email: "c@example.com",
        entryRoute: "not a path"}),
      "salesInboundIntents/meta": intent({phone: "+919000000003",
        source: "meta_lead_ad", entryRoute: null}),
      "salesInboundIntents/home": intent({phone: "+919000000004",
        leadKind: "app_link"}),
    });
    assert.deepEqual(counts(result), {"/": [1, 0, 0],
      "/weddings/apply/": [1, 0, 0], "metaForm": [1, 0, 0],
      "unknown": [2, 0, 0]});
  });

test("guests, partners and organizers already here are not host leads",
  async () => {
    const result = await report({
      "salesInboundIntents/alerts": intent({phone: "+919000000005",
        leadKind: "city_alerts"}),
      "salesInboundIntents/refer": intent({phone: "+919000000006",
        leadKind: "referral"}),
      "salesInboundIntents/partner": intent({source: "partner"}),
      "tryItWorkspaces/old": draft("old", "org-old",
        {state: "kept", keptReason: "existing_organizer"}),
      "salesInboundIntents/early": intent({phone: "+919000000007",
        leadKind: "guide", createdAt: at("2026-06-01T10:00:00Z")}),
    });
    assert.equal(result.totals.leads, 0);
  });

test("an unfinished draft is a lead but not a sign-up", async () => {
  const seed = {
    "tryItWorkspaces/a": draft("a", "org-a",
      {source: {page: "/supper-clubs/"}}),
    "tryItWorkspaces/b": draft("b", "org-b", {state: "kept",
      keptReason: "owner_kept"}),
    "organizers/org-a": {ownerUserId: "a",
      publicPage: {publishStatus: "draft"}},
    "organizers/org-b": {ownerUserId: "b",
      publicPage: {publishStatus: "draft"}},
  };
  assert.deepEqual(counts(await report(seed)), {"/supper-clubs/": [1, 0, 0],
    "unknown": [1, 1, 0]});
  // Opening the Host app claims it, before the expiry sweep says so.
  assert.deepEqual(counts(await report({...seed,
    "users/a/pushInstallations/1": {appRole: "host"}})),
  {"/supper-clubs/": [1, 1, 0], "unknown": [1, 1, 0]});
});

test("leads marked as tests are left out, and counted as left out",
  async () => {
    const seed = Object.fromEntries([mark("phone", testPhone),
      mark("inboxItem", "enquiry-2"),
      ["salesInboundIntents/1", intent({phone: testPhone,
        leadKind: "guide"})],
      ["salesInboundIntents/2", intent({email: "qa@example.com"})],
      ["walkthroughBookings/1", booking("+919000000008", "host-8")]]);
    const result = await report(seed);
    assert.equal(result.totals.leads, 1);
    assert.equal(result.testLeads, 2);
    const all = await report(seed, {}, {includeTest: true});
    assert.equal(all.totals.leads, 3);
    assert.equal(all.testLeads, 0);
  });
