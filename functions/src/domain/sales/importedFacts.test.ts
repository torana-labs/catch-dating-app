import assert from "node:assert/strict";
import test from "node:test";
import {holdsPrivateAddress, publicFactsFromCells, publicText} from
  "./importedFacts";

const cells = (row: Record<string, string>) =>
  Object.entries(row).map(([column, value]) => ({column, value}));

test("public details are found by their column, whatever the sheet calls it",
  () => {
    assert.deepEqual(publicFactsFromCells(cells({"Club Name": "Lantern Walks",
      "City": "Mumbai", "IG link": "https://instagram.com/lantern.walks/",
      "Website": "lantern.example.com"})), {name: "Lantern Walks",
      city: "Mumbai", instagramHandle: "lantern.walks",
      website: normalized("lantern.example.com"), score: null});
  });

test("a cell with several handles, a mail site or a score reads right", () => {
  const found = publicFactsFromCells(cells({
    "contact_instagram": "@lantern.walks; @lantern.other",
    "contact_website": "https://gmail.com; https://lantern.example.com",
    "fit_score": "8", "evidence_url": "https://news.example.org/a"}));
  assert.deepEqual([found.instagramHandle, found.website, found.score],
    ["lantern.walks", normalized("lantern.example.com"), 8]);
  assert.equal(publicFactsFromCells(cells({
    "evidence_url": "https://news.example.org/a"})).website, null,
  "a source is not the host's own site");
});

/** However the shared normalizer writes a website. */
function normalized(value: string): string | null {
  return publicFactsFromCells([{column: "Website", value}]).website;
}

test("a person's name, email and phone are never read as the host's", () => {
  assert.deepEqual(publicFactsFromCells(cells({"Contact name": "Example Person",
    "Email": "person@example.test", "Phone": "+91 98765 43210",
    "Organizer": "+91 98765 43210", "Notes": "Call them"})),
  {name: null, city: null, instagramHandle: null, website: null,
    score: null});
  assert.deepEqual(publicFactsFromCells(null),
    {name: null, city: null, instagramHandle: null, website: null,
      score: null});
});

test("text that holds an address is private, and dates and prices aren't",
  () => {
    for (const text of ["Write to person@example.test", "Call +91 98765 43210",
      "On WhatsApp: 9876543210"]) {
      assert.equal(holdsPrivateAddress(text), true, text);
      assert.equal(publicText(text), null);
    }
    for (const text of ["Every Friday since 2024-05-01", "Tickets are 1,500",
      "Seen 2026-12-20T10:00:00.000Z", "40 people, 12 events"]) {
      assert.equal(holdsPrivateAddress(text), false, text);
    }
  });
