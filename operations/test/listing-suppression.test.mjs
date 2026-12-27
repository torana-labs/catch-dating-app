import assert from "node:assert/strict";
import test from "node:test";
import {
  SUPPRESSION_REASONS,
  isSuppressionCaseId,
  suppressionHashes,
  suppressionKeyHash,
  suppressionKeysForCheck,
  suppressionKeysForIdentity,
  suppressionKeysForIntakeCheck,
  suppressionKeysForIntakeRequest,
  usableSuppressionSecret,
} from "../src/workflows/supply-intake/organizer-matching/suppression.mjs";

// Fictional organisers on reserved domains only (RFC 2606 .example).
const SECRET = "test-only-listing-suppression-key-0123456789abcdef";

const caseIdentity = {
  names: ["The Lantern Trail Runners", "Lantern Trail"],
  handles: ["@lanterntrailrunners"],
  urls: ["https://www.instagram.com/lanterntrailrunners/", "https://lu.ma/lantern-trail"],
  domains: ["lantern-trail.example"],
  organizerIds: ["org-lantern-1"],
  slugs: ["lantern-trail-runners"],
};

test("a case identity derives label, link, domain, organiser and slug keys", () => {
  const keys = suppressionKeysForIdentity(caseIdentity);
  for (const key of ["label:lanterntrailrunners", "label:thelanterntrailrunners", "label:lanterntrail",
    "instagram:lanterntrailrunners", "luma:calendar:lantern-trail", "domain:lantern-trail.example",
    "organizer:org-lantern-1", "slug:lantern-trail-runners"]) {
    assert.ok(keys.includes(key), key);
  }
  assert.deepEqual(keys, [...new Set(keys)].sort(), "sorted and unique");
});

test("a nomination by name, handle, link or domain meets the same keys", () => {
  const suppressed = new Set(suppressionKeysForIdentity(caseIdentity));
  const meets = (request) => suppressionKeysForIntakeRequest(request).some((key) => suppressed.has(key));
  const seed = (overrides) => ({seed: {name: null, urls: [], notes: null, categories: [], ...overrides}});
  assert.ok(meets(seed({name: "Lantern Trail Runners"})), "name without the article");
  assert.ok(meets(seed({name: "LANTERN-TRAIL runners!"})), "case and punctuation");
  assert.ok(meets(seed({urls: ["https://instagram.com/LanternTrailRunners?igsh=abc"]})), "instagram link");
  assert.ok(meets(seed({urls: ["https://lantern-trail.example/join"]})), "own domain");
  assert.ok(meets(seed({name: "A new club", notes: "They post as @lantern.trail.runners every week"})), "handle in notes");
  assert.ok(meets(seed({notes: "see https://lu.ma/lantern-trail for dates"})), "link in notes");
  assert.ok(meets({...seed({name: "Anything"}), target: {organizerId: "org-lantern-1"}}), "refresh target");
  assert.equal(meets(seed({name: "Harbour Swim Collective", urls: ["https://harbour-swim.example"]})), false);
  assert.equal(meets(seed({name: "Run"})), false, "short words never match");
});

test("a check finds a listed name inside longer names, addresses and handles", () => {
  const suppressed = new Set(suppressionKeysForIdentity(caseIdentity));
  const meets = (identity) => suppressionKeysForCheck(identity).some((key) => suppressed.has(key));
  for (const names of ["Lantern Trail Runners Mumbai", "Lantern Trail Runners - Sunday Run",
    "Goa chapter of The Lantern Trail Runners"]) assert.ok(meets({names}), names);
  for (const urls of ["https://www.district.in/events/lantern-trail-runners-sunday-5k-dec27-buy-tickets",
    "https://in.bookmyshow.com/sports/the-lantern-trail-runners/ET00000001",
    "https://shop.lantern-trail.example/products/tee",
    "https://www.instagram.com/lanterntrailrunnersgoa/",
    "https://lanterntrailrunners.shop.example/"]) assert.ok(meets({urls}), urls);
  assert.ok(meets({handles: "@lantern.trail.runners.blr"}));
  assert.ok(meets({notes: "Photos: https://www.strava.com/clubs/lantern-trail-runners-goa"}));
  assert.ok(suppressionKeysForIntakeCheck({seed: {name: "Lantern Trail Runners Pune"}})
    .some((key) => suppressed.has(key)));
});

test("a check leaves other organisers, shared sites and mail providers alone", () => {
  const suppressed = new Set(suppressionKeysForIdentity(caseIdentity));
  const meets = (identity) => suppressionKeysForCheck(identity).some((key) => suppressed.has(key));
  assert.equal(meets({names: ["Harbour Swim Collective", "Lantern Festival Walk", "Trail Runners Goa"],
    urls: ["https://www.district.in/events/lantern-festival", "https://harbour-swim.example/lantern/trail"]}), false);
  const keys = suppressionKeysForCheck({urls: ["https://in.bookmyshow.com/x", "https://mail.gmail.com/x"]});
  assert.deepEqual(keys.filter((key) => /^domain:(?:bookmyshow|gmail)\.com$/u.test(key)), []);
  assert.ok(suppressionKeysForCheck({names: "word ".repeat(400), handles: "a".repeat(4_000)}).length < 400,
    "a long text asks a bounded number of questions");
});

test("a case, and the search for records to remove, keep exact keys", () => {
  assert.equal(suppressionKeysForIdentity({names: "Lantern Trail Runners Mumbai"}).includes("label:lanterntrailrunners"),
    false);
  assert.equal(suppressionKeysForIntakeRequest({seed: {name: "Lantern Trail Runners Mumbai"}})
    .includes("label:lanterntrailrunners"), false);
});

test("hashes are keyed: the same key hashes differently under another secret", () => {
  const hash = suppressionKeyHash(SECRET, "label:lanterntrail");
  assert.match(hash, /^[0-9a-f]{64}$/u);
  assert.equal(hash, suppressionKeyHash(`  ${SECRET}\n`, "label:lanterntrail"), "surrounding whitespace is ignored");
  assert.notEqual(hash, suppressionKeyHash(`${SECRET}-other`, "label:lanterntrail"));
  assert.deepEqual(suppressionHashes(SECRET, ["b", "a", "a"]), [suppressionKeyHash(SECRET, "a"),
    suppressionKeyHash(SECRET, "b")].sort());
  assert.throws(() => suppressionKeyHash("short", "label:lanterntrail"), /unavailable/u);
  assert.equal(usableSuppressionSecret(""), false);
  assert.equal(usableSuppressionSecret(undefined), false);
});

test("case ids are opaque and reasons are the takedown request types", () => {
  assert.deepEqual(["TD-0001", "TD-12345", "td-0001", "TD-001", "TD-0001 ", "lantern"].map(isSuppressionCaseId),
    [true, false, false, false, false, false]);
  assert.deepEqual(SUPPRESSION_REASONS, ["removeAndDoNotList", "trademark", "copyright", "privacy", "courtOrder",
    "impersonation"]);
});
