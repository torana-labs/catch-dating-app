/* eslint-disable max-len */
import assert from "node:assert/strict";
import test from "node:test";
import {identityLeadId} from "../../organizers/phoneLeads/store";
import {
  firestoreIdentityLookup,
  identityValues,
  needsIdentityLookup,
  resolveImportIdentity,
  type IdentityLookup,
  type MatchCandidate,
} from "./importIdentity";

function lookup({leads = {}, verdict = "none", candidates = []}: {
  leads?: Record<string, string[]>;
  verdict?: "match" | "ambiguous" | "none";
  candidates?: MatchCandidate[];
} = {}): IdentityLookup & {calls: {leadKeys: string[][]; subjects: unknown[]}} {
  const calls = {leadKeys: [] as string[][], subjects: [] as unknown[]};
  return {
    calls,
    async leadOrganizers(keys) {
      calls.leadKeys.push(keys);
      return new Map(keys.filter((key) => leads[key]).map((key) => [key, leads[key]]));
    },
    async match(subject) {
      calls.subjects.push(subject);
      return {verdict, candidates};
    },
  };
}

const strong = (organizerId: string, sharedIdentityKeys = ["instagram:example.club"]): MatchCandidate =>
  ({organizerId, band: "match", sharedIdentityKeys});

test("free-text contact cells give up their emails, handles, links and phones", () => {
  const values = identityValues({
    contact: "DM @example.club or https://www.instagram.com/example.events/ · host@example.com · call +91 98765 43210, site www.example-club.example.",
    city: "Mumbai",
  });
  assert.deepEqual(values.emails, ["host@example.com"]);
  assert.deepEqual(values.instagramHandles.sort(), ["example.club", "https://www.instagram.com/example.events/"]);
  assert.deepEqual(values.links, ["www.example-club.example"]);
  assert.deepEqual(values.phones.map((phone) => phone.replace(/\D/gu, "")), ["919876543210"]);
  assert.equal(values.dialCode, "+91");
  assert.ok(values.markets.length === 1);
});

test("an email's local part is never read as a handle, and short digit runs are not phones", () => {
  const values = identityValues({contact: "write to team@example.com; events on 12 Jan 2027, 7 pm"});
  assert.deepEqual(values.instagramHandles, []);
  assert.deepEqual(values.phones, []);
});

test("cells with several values split on separators", () => {
  const values = identityValues({phone: "98765 43210 / 91234 56789", email: "a@example.com; b@example.com"});
  assert.deepEqual(values.phones, ["98765 43210", "91234 56789"]);
  assert.deepEqual(values.emails, ["a@example.com", "b@example.com"]);
  assert.equal(values.dialCode, null, "no city, no country to complete a number with");
});

test("only rows with no id and some identity need a lookup", () => {
  assert.equal(needsIdentityLookup({organizerId: "org-a", identity: {instagram: "@x"}}), false);
  assert.equal(needsIdentityLookup({organizerId: null, identity: null}), false);
  assert.equal(needsIdentityLookup({organizerId: null, identity: {instagram: " "}}), false);
  assert.equal(needsIdentityLookup({organizerId: null, identity: {instagram: "@example.club"}}), true);
});

test("a row that names its organizer is taken as given and looks nothing up", async () => {
  const fake = lookup();
  assert.deepEqual(await resolveImportIdentity({organizerId: "org-a", name: "Example Club"}, fake),
    {verdict: "given", organizerId: "org-a", method: "row", candidateIds: []});
  assert.equal(fake.calls.subjects.length, 0);
});

test("a phone in a known market resolves through the lead index", async () => {
  const fake = lookup({leads: {"phone:+919876543210": ["org-a"]}});
  const resolution = await resolveImportIdentity({organizerId: null, name: "Example Club",
    identity: {phone: "98765 43210", city: "Mumbai"}}, fake);
  assert.deepEqual(resolution, {verdict: "matched", organizerId: "org-a", method: "lead_index", candidateIds: []});
  assert.deepEqual(fake.calls.leadKeys, [["phone:+919876543210"]]);
});

test("a strong matcher candidate resolves only when it shares an identity key", async () => {
  const keyed = await resolveImportIdentity({organizerId: null, name: "Example Club",
    identity: {instagram: "@example.club"}}, lookup({verdict: "match", candidates: [strong("org-b")]}));
  assert.deepEqual(keyed, {verdict: "matched", organizerId: "org-b", method: "organizer_match", candidateIds: []});

  const nameOnly = await resolveImportIdentity({organizerId: null, name: "Example Club",
    identity: {city: "Mumbai"}}, lookup({verdict: "match", candidates: [strong("org-b", [])]}));
  assert.deepEqual(nameOnly, {verdict: "ambiguous", organizerId: null, method: null, candidateIds: ["org-b"]},
    "a name alone never resolves a row");
});

test("the lead index and the matcher must agree", async () => {
  const resolution = await resolveImportIdentity({organizerId: null, name: "Example Club",
    identity: {email: "host@example.com", instagram: "@example.club"}},
  lookup({leads: {"email:host@example.com": ["org-a"]}, verdict: "match", candidates: [strong("org-b")]}));
  assert.deepEqual(resolution, {verdict: "ambiguous", organizerId: null, method: null, candidateIds: ["org-a", "org-b"]});

  const agreeing = await resolveImportIdentity({organizerId: null, name: "Example Club",
    identity: {email: "host@example.com", instagram: "@example.club"}},
  lookup({leads: {"email:host@example.com": ["org-a"]}, verdict: "match", candidates: [strong("org-a")]}));
  assert.equal(agreeing.organizerId, "org-a");
  assert.equal(agreeing.method, "lead_index");
});

test("a number seen with two organizers is ambiguous", async () => {
  const resolution = await resolveImportIdentity({organizerId: null, name: "Example Club",
    identity: {phone: "+91 98765 43210"}}, lookup({leads: {"phone:+919876543210": ["org-b", "org-a"]}}));
  assert.deepEqual(resolution, {verdict: "ambiguous", organizerId: null, method: null, candidateIds: ["org-a", "org-b"]});
});

test("weak matcher candidates go to review; nothing at all is unmatched", async () => {
  const review = await resolveImportIdentity({organizerId: null, name: "Example Club", identity: {instagram: "@example.club"}},
    lookup({verdict: "ambiguous", candidates: [{organizerId: "org-c", band: "review", sharedIdentityKeys: []}]}));
  assert.equal(review.verdict, "ambiguous");
  assert.deepEqual(review.candidateIds, ["org-c"]);

  const none = await resolveImportIdentity({organizerId: null, name: "Example Club", identity: {instagram: "@example.club"}}, lookup());
  assert.deepEqual(none, {verdict: "unmatched", organizerId: null, method: null, candidateIds: []});
});

test("handles and links reach the matcher as keys; phones and emails do not", async () => {
  const fake = lookup();
  await resolveImportIdentity({organizerId: null, name: "Example Club", identity: {
    instagram: "@Example.Club", website: "https://linktr.ee/example.club", email: "host@example.com", city: "Mumbai"}}, fake);
  const subject = fake.calls.subjects[0] as {identityKeys: string[]; markets: string[]};
  assert.deepEqual(subject.identityKeys.filter((key) => key.startsWith("instagram:")), ["instagram:example.club"]);
  assert.ok(subject.identityKeys.some((key) => key.startsWith("url:")), "a link-in-bio page keys its whole URL");
  assert.equal(subject.identityKeys.some((key) => key.startsWith("email:")), false);
  assert.equal(subject.markets.length, 1);
});

test("the Firestore lookup runs the real matcher over the organizer inventory and reads lead entries", async () => {
  const secret = "test-listing-suppression-key-0123456789abcdef";
  const leadId = await identityLeadId("email:host@example.com", secret);
  const organizers = [
    {id: "org-ig", data: {name: "Example Club", instagramHandle: "example.club", publicPage: {citySlug: "mumbai"}}},
    {id: "org-other", data: {name: "Another Collective", instagramHandle: "another.collective"}},
    {id: "org-gone", data: {name: "Example Club", instagramHandle: "example.club", archived: true}},
  ];
  const leads: Record<string, unknown> = {[`organizerPhoneLeads/${leadId}`]: {entries: {
    "sales_crm_verified__org-mail": {organizerId: "org-mail", source: "sales_crm_verified"}}}};
  let inventoryReads = 0;
  const db = {
    collection: (name: string) => ({
      doc: (id: string) => ({path: `${name}/${id}`}),
      where: () => ({limit: () => ({get: async () => ({docs: []})})}),
      select: () => ({limit: () => ({get: async () => {
        inventoryReads += 1;
        return {docs: organizers.map((doc) => ({id: doc.id, data: () => doc.data}))};
      }})}),
    }),
    getAll: async (...refs: Array<{path: string}>) => refs.map((ref) => ({exists: ref.path in leads,
      data: () => leads[ref.path]})),
  } as unknown as FirebaseFirestore.Firestore;
  const lookup = firestoreIdentityLookup(db, {secret});

  const byHandle = await resolveImportIdentity({organizerId: null, name: "Example Club",
    identity: {instagram: "https://www.instagram.com/example.club/", city: "Mumbai"}}, lookup);
  assert.deepEqual(byHandle, {verdict: "matched", organizerId: "org-ig", method: "organizer_match", candidateIds: []});

  const byEmail = await resolveImportIdentity({organizerId: null, name: "Brand New Club",
    identity: {email: "HOST@example.com"}}, lookup);
  assert.deepEqual(byEmail, {verdict: "matched", organizerId: "org-mail", method: "lead_index", candidateIds: []});

  const nameOnly = await resolveImportIdentity({organizerId: null, name: "Another Collective",
    identity: {city: "Mumbai"}}, lookup);
  assert.notEqual(nameOnly.verdict, "matched", "a name alone never resolves a row");
  assert.equal(inventoryReads, 1, "the inventory is read once per lookup");
});
