/* eslint-disable max-len */
import assert from "node:assert/strict";
import test from "node:test";
import {FieldValue} from "firebase-admin/firestore";
import {buildImportedOrganizer, importedOrganizerId, planNewOrganizers} from "./importOrganizers";

test("ids are stable per source row and never collide across sources", () => {
  assert.equal(importedOrganizerId("source-a", "row-2"), importedOrganizerId("source-a", "row-2"));
  assert.notEqual(importedOrganizerId("source-a", "row-2"), importedOrganizerId("source-b", "row-2"));
  assert.match(importedOrganizerId("source-a", "row-2"), /^import-[a-f0-9]{24}$/u);
});

test("a row needs a city and an identity key; a name alone plans nothing", async () => {
  const {plans, refusals} = await planNewOrganizers("source-a", [
    {sourceRowId: "row-2", name: "Example Club", identity: {instagram: "@example.club", city: "Mumbai"}},
    {sourceRowId: "row-3", name: "No City", identity: {instagram: "@lantern.nocity"}},
    {sourceRowId: "row-4", name: "Name Only", identity: {city: "Mumbai"}},
    {sourceRowId: "row-5", name: "Nothing", identity: null},
  ]);
  assert.deepEqual([...plans.keys()], ["row-2"]);
  assert.deepEqual(Object.fromEntries(refusals), {"row-3": "new_organizer_needs_city",
    "row-4": "new_organizer_needs_identity", "row-5": "new_organizer_needs_identity"});
  const plan = plans.get("row-2");
  assert.equal(plan?.instagramHandle, "example.club");
  assert.equal(plan?.market.dialCode, "+91");
});

test("rows of one batch that share a key in one market become one organizer", async () => {
  const {plans} = await planNewOrganizers("source-a", [
    {sourceRowId: "row-2", name: "Example Club", identity: {instagram: "@example.club", city: "Mumbai"}},
    {sourceRowId: "row-3", name: "Example Club Socials", identity: {contact: "DM @Example.Club", city: "Mumbai"}},
    {sourceRowId: "row-4", name: "Example Club", identity: {instagram: "@example.club", city: "Pune"}},
  ]);
  assert.equal(plans.get("row-2"), plans.get("row-3"));
  assert.deepEqual(plans.get("row-2")?.sourceRowIds, ["row-2", "row-3"]);
  assert.notEqual(plans.get("row-4"), plans.get("row-2"), "another market is another organizer");
});

test("two Instagram accounts with one phone are two organizers; a row with only the phone joins one", async () => {
  const phone = "98765 43210";
  const {plans} = await planNewOrganizers("source-a", [
    {sourceRowId: "row-2", name: "Example Club", identity: {instagram: "@example.club", phone, city: "Mumbai"}},
    {sourceRowId: "row-3", name: "Lantern Readers", identity: {instagram: "@lantern.readers", phone, city: "Mumbai"}},
  ]);
  assert.notEqual(plans.get("row-2"), plans.get("row-3"));
  assert.equal(plans.get("row-3")?.instagramHandle, "lantern.readers");
  const shared = await planNewOrganizers("source-a", [
    {sourceRowId: "row-2", name: "Example Club", identity: {instagram: "@example.club", phone, city: "Mumbai"}},
    {sourceRowId: "row-3", name: "Example Club", identity: {phone, city: "Mumbai"}},
  ]);
  assert.equal(shared.plans.get("row-2"), shared.plans.get("row-3"));
});

test("only real web links become sources; Instagram stays the handle", async () => {
  const {plans} = await planNewOrganizers("source-a", [{sourceRowId: "row-2", name: "Example Club",
    identity: {city: "Mumbai", website: "example-club.example/events; https://www.instagram.com/example.club/; not a link; mailto:host@example.com"}}]);
  assert.deepEqual(plans.get("row-2")?.links, ["https://example-club.example/events"]);
});

test("the organizer is private supply: no public page, hidden, unclaimed, unverified", async () => {
  const {plans} = await planNewOrganizers("source-a", [{sourceRowId: "row-2", name: "  Example Club ",
    identity: {instagram: "@example.club", website: "https://example-club.example", phone: "98765 43210", email: "host@example.com", city: "Mumbai"}}]);
  const plan = plans.get("row-2");
  assert.ok(plan);
  const organizer = buildImportedOrganizer(plan, {actorUid: "employee-1", timestamp: FieldValue.serverTimestamp(),
    now: new Date("2026-12-20T00:00:00.000Z")});
  assert.equal("publicPage" in organizer, false, "no public page at all");
  assert.equal(organizer.name, "Example Club");
  assert.equal(organizer.appVisibility, "hidden");
  assert.equal(organizer.ownerUserId, null);
  assert.deepEqual(organizer.hostUserIds, []);
  assert.equal(organizer.ownership?.state, "programmatic");
  assert.equal(organizer.claim?.state, "unclaimed");
  assert.deepEqual(organizer.provenance, {origin: "import", sourceConfidence: "low", verificationStatus: "unverified", lastVerifiedAt: null});
  assert.equal(organizer.instagramHandle, "example.club");
  assert.equal(organizer.phoneNumber, null, "contact details stay in the private import lineage");
  assert.equal(organizer.email, null);
  assert.equal(organizer.locationMarketId, plan.market.marketId);
  assert.deepEqual(organizer.publicSources?.map((source) => source.href), ["https://example-club.example/"]);
});

test("a shared mail or listing site never joins two hosts, and the row's first handle is the host's", async () => {
  const {plans} = await planNewOrganizers("source-a", [
    {sourceRowId: "row-2", name: "Lantern Walks", identity: {city: "Mumbai", instagram: "@lantern.walks; @ember.example",
      website: "https://gmail.com; https://mytribe.in/lantern"}},
    {sourceRowId: "row-3", name: "Harbor Readers", identity: {city: "Mumbai", instagram: "@harbor.example",
      website: "https://gmail.com; https://mytribe.in/harbor"}},
  ]);
  assert.notEqual(plans.get("row-2"), plans.get("row-3"));
  assert.equal(plans.get("row-2")?.instagramHandle, "lantern.walks");
  assert.deepEqual(plans.get("row-3")?.links.filter((link) => new URL(link).hostname === "gmail.com"), []);
});
