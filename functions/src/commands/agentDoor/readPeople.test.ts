/* eslint-disable max-len */
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import path from "node:path";
import {test} from "node:test";
import Ajv from "ajv";
import {Timestamp} from "firebase-admin/firestore";
import {FakeFirestore, FakeQuery} from "../../shared/testing/fakeFirestore";
import {CONTACT_DETAILS_SCOPE, type AgentReadContext, type Data} from
  "./readKit";
import {exportPeople, getPerson, hideContacts, personName, searchPeople,
  type PeopleExportDeps} from "./readPeople";
import {AgentDoorRefusal} from "./refusal";

// The people reads run the Host app's own handlers against one in-memory
// Firestore, so what they hide is hidden from real rows.

const NOW = new Date("2026-12-23T10:30:00.000Z");
const at = (value: string) => Timestamp.fromDate(new Date(value));
const VIP = "a".repeat(32);

// The shared fake has no startAt/endAt, which the app's name search uses on
// its first order.
type Ranged = FakeQuery & {state: {orders: Array<[string, string]>}};
Object.assign(FakeQuery.prototype, {
  startAt(this: Ranged, value: string) {
    return this.where(this.state.orders[0][0], ">=", value);
  },
  endAt(this: Ranged, value: string) {
    return this.where(this.state.orders[0][0], "<=", value);
  },
});

interface Seed {
  name: string; phone?: string | null; email?: string | null; seen: string;
  attended?: number; organizerId?: string; tags?: string[]; whatsapp?: string;
}

function person(id: string, seed: Seed): Record<string, Data> {
  const organizerId = seed.organizerId ?? "org-one";
  return {
    [`organizerContacts/${id}`]: {organizerId, displayName: seed.name,
      displayNameOverride: null, searchName: seed.name.toLowerCase(),
      linkedUid: "secret-uid", phoneE164: seed.phone ?? null,
      email: seed.email ?? null, identityState: "verified",
      identityConfidence: "verified", primarySource: "hostManual",
      ambiguousCandidateContactIds: ["secret-candidate"],
      lastSeenAt: at(seed.seen), manualTagIds: seed.tags ?? [],
      revision: 987654, mergedIntoContactId: null, deletedAt: null,
      hiddenAt: null},
    [`organizerContactTraits/${id}`]: {organizerId, contactId: id,
      expectedEventCount: 3, attendedEventCount: seed.attended ?? 0,
      cancelledEventCount: 1, noShowCount: 1, importedEventCount: 0,
      attendanceRate: 0.5, segmentIds: ["regular"], lastAttendedAt: null,
      whatsappStatus: seed.whatsapp ?? "unknown", smsStatus: "unknown",
      sourceCoverage: "exact"},
  };
}

function fixture() {
  return new FakeFirestore({
    "organizers/org-one": {ownerUserId: "owner-uid", hostProfiles: [],
      hostUserIds: ["owner-uid", "member-uid"]},
    "organizers/org-two": {ownerUserId: "member-uid", hostProfiles: [],
      hostUserIds: ["member-uid"]},
    "organizerContactTagVocabularies/org-one": {organizerId: "org-one",
      tags: [{tagId: VIP, label: "VIP", normalizedLabel: "vip",
        createdByUid: "secret-uid", createdAt: at("2026-01-01")}]},
    ...person("asha", {name: "Asha Rao", phone: "+919800000011",
      email: "asha@guests.example", seen: "2026-12-20", attended: 2,
      tags: [VIP], whatsapp: "optedIn"}),
    ...person("nameless", {name: "+91 98000 00012", phone: "+919800000012",
      seen: "2026-12-19", attended: 5}),
    ...person("mailed", {name: "asha.k@guests.example",
      email: "asha.k@guests.example", seen: "2026-12-18"}),
    ...person("zoya", {name: "Zoya", seen: "2026-12-17", attended: 1}),
    ...person("elsewhere", {name: "Asha Elsewhere", seen: "2026-12-20",
      organizerId: "org-two"}),
    "organizerContactNotes/n1": {organizerId: "org-one", contactId: "asha",
      authorUid: "secret-uid", body: "Call 98000 00011 or asha@guests.example after 2026-12-24",
      revision: 987654, createdAt: at("2026-12-01"),
      updatedAt: at("2026-12-01")},
    "organizerContactEventEdges/e1": edge("supper", {checkedIn: true,
      status: "checkedIn", eventStartAt: at("2026-12-10T14:00:00Z"),
      revenueAmountMinor: 7654321, revenueCurrency: "INR",
      revenueSource: "hostImport", revenueAllocation: "perAttendee"}),
    "organizerContactEventEdges/e2": edge("walk", {status: "registered",
      eventStartAt: at("2026-12-05T14:00:00Z")}),
    "organizerWhatsappMessages/m1": {organizerId: "org-one",
      contactId: "asha", text: "secret message text",
      occurredAt: at("2026-12-02")},
  });
}

function edge(eventId: string, more: Data): Data {
  return {organizerId: "org-one", contactId: "asha", eventId,
    attendeeId: "secret-attendee", displayName: "Asha Rao",
    eventDisplayName: `Event ${eventId}`, linkedUid: "secret-uid",
    phoneE164: "+919800000011", email: null, source: "hostImport",
    expected: true, registered: true, cancelled: false, checkedIn: false,
    eventEndAt: null, registeredAt: null, cancelledAt: null,
    checkedInAt: null, ...more};
}

function run(db: FakeFirestore, options: {contacts?: boolean;
  organizerId?: string; refuse?: boolean} = {}) {
  const counted: Array<number | "file"> = [];
  const count = async (value: number | "file") => {
    if (options.refuse) throw new AgentDoorRefusal("Daily limit.");
    counted.push(value);
  };
  const context: AgentReadContext = {db: db.asFirestore(), now: NOW,
    organizerId: options.organizerId ?? "org-one", memberUid: "member-uid",
    scopes: new Set(["people:read",
      ...(options.contacts ? [CONTACT_DETAILS_SCOPE] : [])]),
    meter: {people: count, exportFile: () => count("file")}};
  return {context, counted};
}

function valid(file: string, output: Data): Data {
  const schema = JSON.parse(readFileSync(path.resolve(process.cwd(),
    "../contracts/agent_reads", file), "utf8"));
  const validate = new Ajv({strict: false, validateSchema: false,
    formats: {"date-time": true, "uri": true}}).compile(schema);
  assert.ok(validate(output), JSON.stringify(validate.errors));
  assert.equal(validate({...output, extra: 1}), false, "closed");
  return output;
}

const search = async (context: AgentReadContext, input: Data = {}) =>
  valid("search_people_output.schema.json",
    await searchPeople(context, input));
const rows = (output: Data) => output.people as Data[];
const ids = (output: Data) => rows(output).map((row) => row.personId);

test("search hides phones and emails, and names that are one, without the contact scope", async () => {
  const {context, counted} = run(fixture());
  const output = await search(context);
  assert.deepEqual(rows(output).map((row) => [row.personId, row.name]), [
    ["asha", "Asha Rao"], ["nameless", null], ["mailed", null],
    ["zoya", "Zoya"]]);
  assert.equal(output.contactDetails, false);
  assert.deepEqual(output.tags, [{tagId: VIP, label: "VIP"}]);
  assert.deepEqual(rows(output)[0].tags, [{tagId: VIP, label: "VIP"}]);
  assert.deepEqual(rows(output)[0].reachableOn, ["whatsapp"]);
  assert.deepEqual(rows(output)[1].reachableOn, []);
  assert.equal(output.matchCount, 4);
  assert.doesNotMatch(JSON.stringify(output),
    /98000|guests\.example|secret|987654|identity|revision|member-uid/u);
  assert.deepEqual(counted, [4]);
});

test("search returns phones and emails with the contact scope, without internals", async () => {
  const output = await search(run(fixture(), {contacts: true}).context);
  assert.equal(output.contactDetails, true);
  assert.deepEqual([rows(output)[0].phone, rows(output)[0].email],
    ["+919800000011", "asha@guests.example"]);
  assert.equal(rows(output)[1].name, "+91 98000 00012");
  assert.doesNotMatch(JSON.stringify(output), /secret|987654|identity/u);
});

test("pages in every order reach everyone once, and their cursors carry no phone or email", async () => {
  for (const contacts of [false, true]) {
    for (const sort of ["last_seen", "most_attended", "name"]) {
      const {context} = run(fixture(), {contacts});
      const seen: unknown[] = [];
      let cursor: unknown;
      do {
        const output = await search(context, {sort, limit: 1,
          ...(cursor ? {cursor} : {})});
        seen.push(...ids(output));
        cursor = output.nextCursor;
        if (cursor && !contacts) {
          assert.doesNotMatch(Buffer.from(String(cursor), "base64url")
            .toString("utf8"), /98000|guests/u);
        }
      } while (cursor);
      assert.equal(seen.length, 4, sort);
      assert.equal(new Set(seen).size, 4, sort);
    }
  }
});

test("without the contact scope a search can't confirm a phone or email", async () => {
  const db = fixture();
  assert.deepEqual(ids(await search(run(db).context, {query: "Asha"})),
    ["asha"]);
  for (const query of ["+91", "+91 98000 00012", "asha.k@"]) {
    const output = await search(run(db).context, {query});
    assert.deepEqual([output.people, output.nextCursor, output.matchCount],
      [[], null, null], query);
    assert.equal(ids(await search(run(db, {contacts: true}).context,
      {query})).length, 1, query);
  }
  // A cursor in the app's own format could name a phone number to start at.
  const own = await search(run(db, {contacts: true}).context,
    {sort: "name", limit: 1});
  await assert.rejects(searchPeople(run(db).context,
    {sort: "name", limit: 1, cursor: own.nextCursor}), AgentDoorRefusal);
});

test("search filters by tag and refuses input it doesn't know", async () => {
  const {context} = run(fixture());
  assert.deepEqual(ids(await search(context, {tagId: VIP})), ["asha"]);
  const first = await search(context, {limit: 1});
  for (const input of [{tagId: "vip"}, {sort: "phone"}, {query: " "},
    {limit: 101}, {organizerId: "org-two"}, {cursor: "bad"},
    {cursor: first.nextCursor, sort: "name"}]) {
    await assert.rejects(searchPeople(context, input), AgentDoorRefusal,
      JSON.stringify(input));
  }
});

test("a person's page keeps notes, events and counts, and drops everything internal", async () => {
  const db = fixture();
  const {context, counted} = run(db);
  const output = valid("get_person_output.schema.json",
    await getPerson(context, {personId: "asha"}));
  const hidden = output.person as Data;
  assert.deepEqual([hidden.phone, hidden.email, output.contactDetails],
    [null, null, false]);
  assert.deepEqual(hidden.notes, [{
    text: "Call [hidden] or [hidden] after 2026-12-24",
    writtenAt: "2026-12-01T00:00:00.000Z"}]);
  assert.deepEqual(hidden.events, [
    {name: "Event supper", startsAt: "2026-12-10T14:00:00.000Z",
      state: "attended"},
    {name: "Event walk", startsAt: "2026-12-05T14:00:00.000Z",
      state: "booked"}]);
  assert.deepEqual(hidden.attendance,
    {booked: 3, attended: 2, cancelled: 1, notCheckedIn: 1});
  assert.deepEqual(counted, [1]);
  const full = valid("get_person_output.schema.json", await getPerson(
    run(db, {contacts: true}).context, {personId: "asha"}));
  const shown = full.person as Data;
  assert.deepEqual([shown.phone, shown.email, full.contactDetails],
    ["+919800000011", "asha@guests.example", true]);
  assert.match(JSON.stringify(shown.notes), /98000 00011/u);
  for (const json of [output, full].map((item) => JSON.stringify(item))) {
    assert.doesNotMatch(json,
      /secret|987654|7654321|revenue|identity|merge|linked|receipt/iu);
  }
  const nameless = (await getPerson(context, {personId: "nameless"}))
    .person as Data;
  assert.equal(nameless.name, null);
});

test("another organizer's people are out of reach", async () => {
  const {context, counted} = run(fixture());
  // The member manages both organizers; the agent is connected to one.
  await assert.rejects(getPerson(context, {personId: "elsewhere"}),
    {code: "not-found"});
  await assert.rejects(getPerson(context, {}), AgentDoorRefusal);
  assert.ok(!ids(await search(context, {limit: 100})).includes("elsewhere"));
  assert.deepEqual(counted, [4]);
});

test("a meter refusal returns nobody and makes no file", async () => {
  const {context} = run(fixture(), {contacts: true, refuse: true});
  const file = bucket();
  await assert.rejects(searchPeople(context, {}), /Daily limit/u);
  await assert.rejects(getPerson(context, {personId: "asha"}),
    /Daily limit/u);
  await assert.rejects(exportPeople(context, {}, file.deps), /Daily limit/u);
  assert.equal(file.saved.length, 0);
});

function bucket() {
  const saved: Array<{path: string; csv: string; options: Data}> = [];
  const signed: Array<{path: string; expires: number}> = [];
  const deps = {storageBucket: () => ({file: (name: string) => ({
    save: async (buffer: Buffer, options: Data) => {
      saved.push({path: name, csv: buffer.toString("utf8"), options});
    },
    getSignedUrl: async (options: {expires: number}) => {
      signed.push({path: name, expires: options.expires});
      return [`https://files.example.test/${name}`];
    }})})} as unknown as PeopleExportDeps;
  return {deps, saved, signed};
}

test("the export saves the app's CSV privately and links to it for ten minutes", async () => {
  const {context, counted} = run(fixture(), {contacts: true});
  const file = bucket();
  const output = valid("export_people_output.schema.json",
    await exportPeople(context, {tagId: VIP}, file.deps));
  assert.deepEqual([output.rowCount, output.truncated, output.expiresAt],
    [1, false, "2026-12-23T10:40:00.000Z"]);
  const [saved] = file.saved;
  assert.match(saved.path, /^agent-exports\/org-one\/[0-9a-f-]{36}\.csv$/u);
  assert.equal(output.downloadUrl, `https://files.example.test/${saved.path}`);
  assert.deepEqual(file.signed, [{path: saved.path,
    expires: NOW.getTime() + 600_000}]);
  assert.equal((saved.options.metadata as Data).cacheControl,
    "private, no-store");
  assert.match(saved.csv, /\+919800000011,asha@guests\.example/u);
  assert.doesNotMatch(saved.csv, /secret|Zoya|Elsewhere/u);
  // One file, and nobody counted as read one by one.
  assert.deepEqual(counted, ["file"]);
});

test("the export needs the contact scope", async () => {
  const {context, counted} = run(fixture());
  const file = bucket();
  await assert.rejects(exportPeople(context, {}, file.deps), /phone numbers/u);
  assert.deepEqual([counted, file.saved], [[], []]);
});

test("contact details are taken out of text, and other numbers stay", () => {
  assert.equal(personName("Asha 98000-00011", false), "Asha");
  assert.equal(personName("(+91) 98000 00011", false), null);
  assert.equal(personName("Asha K. 2", false), "Asha K. 2");
  assert.equal(personName("98000 00011", true), "98000 00011");
  assert.equal(hideContacts("Table 12 on 2026-12-24, ₹1500, wa.me/919800000011"),
    "Table 12 on 2026-12-24, ₹1500, wa.me/[hidden]");
});
