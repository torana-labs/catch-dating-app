/* eslint-disable max-len */
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {
  MAIL_PROVIDERS,
  NATIONAL_NUMBER_DIGITS,
  identityKeyKind,
  identityKeys,
  instagramProfileUrl,
  normalizeEmail,
  normalizePhone,
} from "./identityKeys";
import {identityLeadId, phoneLeadId} from "./store";

const SECRET = "test-listing-suppression-key-0123456789abcdef";

test("phones with a country code are taken as written", () => {
  for (const [raw, expected] of [
    ["+91 98765 43210", "+919876543210"],
    ["+(91) 98765-43210", "+919876543210"],
    ["0091 98765 43210", "+919876543210"],
    ["tel:+919876543210", "+919876543210"],
    ["+977 984 1234567", "+9779841234567"],
  ] as const) {
    assert.equal(normalizePhone(raw), expected, raw);
    assert.equal(normalizePhone(raw, {dialCode: "+91"}), expected, `${raw} with a market`);
  }
});

test("a phone without its country code is completed only when its length leaves no doubt", () => {
  const india = {dialCode: "+91"};
  for (const [raw, expected] of [
    ["98765 43210", "+919876543210"],
    ["098765 43210", "+919876543210"],
    ["022 2345 6789", "+912223456789"],
    // A 12-digit number starting 91 is the country code plus a national number (a WhatsApp link).
    ["919876543210", "+919876543210"],
    ["0919876543210", "+919876543210"],
    // A national number that happens to start with 91 stays national.
    ["9198765432", "+919198765432"],
    ["123456789", null],
    ["98765 43210 ext 12", null],
    ["98765 43210 / 91234 56789", null],
    ["", null],
  ] as const) {
    assert.equal(normalizePhone(raw, india), expected, raw);
  }
  assert.equal(normalizePhone("9841234567", {dialCode: "+977"}), "+9779841234567");
  assert.equal(normalizePhone("98765 43210"), null, "no market: never guessed");
  assert.equal(normalizePhone("98765 43210", {dialCode: "+44"}), null, "unknown country: never guessed");
  assert.equal(normalizePhone(42 as never), null);
});

test("every catalog country has a national number length", () => {
  const catalog = JSON.parse(fs.readFileSync(path.resolve(__dirname, "..", "..", "..", "..", "..",
    "contracts", "catalogs", "markets.json"), "utf8")) as {countries: Array<{dialCode: string}>};
  for (const country of catalog.countries) {
    assert.ok(NATIONAL_NUMBER_DIGITS[country.dialCode], `${country.dialCode} needs a length`);
  }
});

test("emails are one trimmed, lowercased address or nothing", () => {
  assert.equal(normalizeEmail(" Hello@Example.COM "), "hello@example.com");
  assert.equal(normalizeEmail("mailto:host@example.com"), "host@example.com");
  for (const bad of ["not-an-email", "host@example", "a@x.com, b@y.com", "a b@example.com", "<host@example.com>", 7]) {
    assert.equal(normalizeEmail(bad as never), null, String(bad));
  }
});

test("only valid handles become profile URLs", () => {
  assert.equal(instagramProfileUrl("@Example.Club "), "https://www.instagram.com/example.club/");
  assert.equal(instagramProfileUrl("example_club"), "https://www.instagram.com/example_club/");
  for (const bad of ["example..club", ".example", "example.", "has space", "https://instagram.com/example.club", ""]) {
    assert.equal(instagramProfileUrl(bad), null, bad);
  }
});

test("handles and links key the way Supply Intake does", async () => {
  const keys = await identityKeys({
    instagramHandles: ["@Example.Club", "https://www.instagram.com/example.club/?hl=en"],
    links: ["https://www.example-club.example/events", "lu.ma/example-club"],
  });
  assert.deepEqual(keys, ["domain:example-club.example", "instagram:example.club",
    "luma:calendar:example-club"]);
});

test("pages on shared hosts never collapse to the shared domain", async () => {
  const keys = await identityKeys({links: [
    "https://linktr.ee/example.club", "linktr.ee/other.club", "https://forms.gle/AbC123",
  ]});
  assert.equal(keys.some((key) => key === "domain:linktr.ee" || key === "domain:forms.gle"), false);
  assert.equal(new Set(keys).size, 3, "two link-in-bio pages stay two keys");
  assert.ok(keys.every((key) => key.startsWith("url:")));
});

test("an email in a link field is not a website", async () => {
  const keys = await identityKeys({links: ["someone@example.com"]});
  assert.equal(keys.includes("domain:example.com"), false);
});

test("identity keys combine, dedupe and sort; bad values drop out", async () => {
  const keys = await identityKeys({
    phones: ["98765 43210", "+91 98765 43210", "123"],
    emails: ["Host@Example.com", "host@example.com", "nope"],
  }, {dialCode: "+91"});
  assert.deepEqual(keys, ["email:host@example.com", "phone:+919876543210"]);
  assert.deepEqual(keys.map(identityKeyKind), ["email", "phone"]);
  assert.equal(identityKeyKind("luma:calendar:example-club"), "luma:calendar");
  assert.equal(identityKeyKind("url:https://linktr.ee/example.club"), "url");
});

test("a phone key's lead id is the existing phone lead id; other kinds hash apart", async () => {
  const phone = await identityLeadId("phone:+919876543210", SECRET);
  assert.ok(phone);
  assert.equal(phone, await phoneLeadId("+919876543210", SECRET));
  const email = await identityLeadId("email:host@example.com", SECRET);
  assert.ok(email);
  assert.notEqual(email, phone);
  assert.equal(email?.includes("host"), false, "the id never holds the address");
  assert.equal(await identityLeadId("email:host@example.com", "short"), null, "no usable key, no id");
  assert.equal(await identityLeadId("no-namespace", SECRET), null);
});

test("a mail provider's site is nobody's identity, on either side of the match", async () => {
  const intake = fs.readFileSync(path.resolve(__dirname, "../../../../../operations/src/workflows/supply-intake/organizer-matching/normalize.mjs"), "utf8");
  const listed = /MAIL_HOSTS = new Set\(\[([^\]]+)\]/u.exec(intake)?.[1].match(/"[^"]+"/gu)?.map((host) => host.slice(1, -1));
  assert.deepEqual(listed?.sort(), [...MAIL_PROVIDERS].sort(), "both lists name the same providers");
  assert.deepEqual(await identityKeys({instagramHandles: ["gmail.com"], links: ["https://gmail.com/"]}), []);
});
