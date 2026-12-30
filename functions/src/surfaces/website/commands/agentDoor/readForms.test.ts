import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import path from "node:path";
import {test} from "node:test";
import Ajv from "ajv";
import {Timestamp} from "firebase-admin/firestore";
import {processOrganizerFormExport} from
  "../../../../domain/forms/organizerFormExports";
import {FakeFirestore} from "../../../../platform/testing/fakeFirestore";
import {CONTACT_DETAILS_SCOPE, type AgentReadContext, type Data} from
  "./readKit";
import {exportFormResponses, listFormResponses, listForms, type AgentFormDeps}
  from "./readForms";
import {personIds} from "./personIds";
import {AgentDoorRefusal} from "./refusal";
import {seededRecord, seededRecords} from
  "../../../../platform/testing/storedRecord";

// The form reads run the Host app's own handlers, and its export worker,
// against one in-memory Firestore.

const NOW = new Date("2026-12-23T10:30:00.000Z");
const at = (value: string) => Timestamp.fromDate(new Date(value));

const question = (questionId: string, kind: string, more: Data = {}) =>
  ({questionId, key: questionId, label: `Q ${questionId}`, kind, options: [],
    privacyClass: "organizerCustom", canonicalFieldId: null,
    hostPresentation: "detailOnly", ...more});

const QUESTIONS = [
  question("why", "longText"),
  question("diet", "multiChoice", {privacyClass: "sensitive"}),
  question("born", "date"),
  question("mobile", "phone"),
  question("backup", "shortText", {privacyClass: "contact"}),
  question("social", "shortText", {canonicalFieldId: "instagramHandle"}),
  question("photo", "file"),
  question("signed", "signature"),
  question("empty", "file"),
  ...Array.from({length: 8}, (_, index) => question(`more${index}`, "number")),
];
const ANSWERS: Data = {why: "Text me on 98000 00021", diet: ["Vegan", "Nuts"],
  born: "1994-02-03", mobile: "+919800000022", backup: "rao.backup",
  social: "asha.handle", photo: ["secret-asset"], signed: ["secret-asset"],
  empty: []};

function response(formId: string, submittedAt: string, more: Data = {}): Data {
  return {organizerId: "org-one", formId, versionId: `${formId}-v1`,
    publicFormId: "secret-public-form-id-01", draftId: "secret-draft",
    status: "submitted", identityKind: "phoneVerified",
    respondentUid: "secret-uid", identity: {displayName: "Asha Rao",
      email: "asha@guests.example", phoneE164: "+919800000011",
      searchName: "asha rao", origin: "respondentGranted"},
    withdrawalTokenHash: "e".repeat(64), answers: {},
    answerSnapshots: QUESTIONS.map(({questionId, key, label, kind}) => ({
      questionId, key, label, kind, answer: ANSWERS[questionId] ?? 7})),
    consentVersion: "v1", sourceLinkId: "secret-link", completionMillis: 10,
    submittedAt: at(submittedAt), withdrawnAt: null, ...more};
}

const form = (organizerId: string, formId: string) => (seededRecords({
  [`organizerForms/${formId}`]: {organizerId, title: `Form ${formId}`,
    activeVersionId: `${formId}-v1`, publishedVersion: 1},
  [`organizerFormVersions/${formId}-v1`]: {organizerId, formId, version: 1,
    definition: {sections: [{questions: QUESTIONS}]}},
}));

const summary = (organizerId: string, formId: string, status: string,
  updatedAtMillis: number) => (seededRecords({[`hostFormSummaries/${formId}`]: {organizerId,
  formId, updatedAtMillis, status, purpose: "registration", version: 1,
  row: {title: `Form ${formId}`, submittedResponseCount: 2,
    templateId: "secret-template", publicFormId: "secret-public-form-id-01"}}}));

function fixture() {
  return new FakeFirestore({
    "organizers/org-one": {ownerUserId: "owner-uid", hostProfiles: [],
      hostUserIds: ["owner-uid", "member-uid"],
      hostPermissions: {"member-uid": ["guests", "contacts"]}},
    "organizers/org-two": {ownerUserId: "member-uid", hostProfiles: [],
      hostUserIds: ["member-uid"]},
    ...form("org-one", "signup"), ...form("org-one", "survey"),
    ...form("org-two", "theirs"),
    ...summary("org-one", "signup", "published", 3000),
    ...summary("org-one", "survey", "draft", 2000),
    ...summary("org-one", "same", "paused", 2000),
    ...summary("org-one", "old", "archived", 4000),
    ...summary("org-two", "theirs", "published", 5000),
    "organizerFormResponses/r1": response("signup", "2026-12-20"),
    "organizerFormResponses/r2": response("signup", "2026-12-21",
      {identity: {displayName: "+919800000012", email: null,
        phoneE164: "+919800000012", searchName: null,
        origin: "respondentGranted"}}),
    "organizerFormResponses/gone": response("signup", "2026-12-22",
      {status: "withdrawn", withdrawnAt: at("2026-12-22"),
        identity: {displayName: "Withdrawn Guest", email: null,
          phoneE164: null, searchName: null, origin: "anonymous"}}),
    "organizerFormResponses/other": response("survey", "2026-12-22"),
  });
}

function run(db: FakeFirestore, options: {contacts?: boolean;
  refuse?: boolean; now?: Date} = {}) {
  const counted: Array<number | "file"> = [];
  const count = async (value: number | "file") => {
    if (options.refuse) throw new AgentDoorRefusal("Daily limit.");
    counted.push(value);
  };
  const context: AgentReadContext = {db: db.asFirestore(),
    now: options.now ?? NOW, organizerId: "org-one", memberUid: "member-uid",
    scopes: new Set(["forms:read",
      ...(options.contacts ? [CONTACT_DETAILS_SCOPE] : [])]),
    meter: {people: count, exportFile: () => count("file")},
    personIds: personIds("test-person-id-secret-of-32-chars", "org-one")};
  return {context, counted};
}

function bucket() {
  const saved: string[] = [];
  const signed: number[] = [];
  const deps = {storageBucket: () => ({file: (name: string) => ({
    save: async (buffer: Buffer) => {
      saved.push(buffer.toString("utf8"));
    },
    getSignedUrl: async ({expires}: {expires: number}) => {
      signed.push(expires);
      return [`https://files.example.test/${name}`];
    }})})} as unknown as AgentFormDeps;
  return {deps, saved, signed};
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

const RESPONSES = "list_form_responses_output.schema.json";
const EXPORT = "export_form_responses_output.schema.json";
const INTERNALS = /secret|identity|member-uid|withdraw|payment|versionId/iu;
const responsesOf = async (context: AgentReadContext, input: Data = {}) =>
  valid(RESPONSES, await listFormResponses(context,
    {formId: "signup", ...input}, bucket().deps));
const rows = (output: Data) => output.responses as Data[];
const answers = (row: Data) => Object.fromEntries((row.answers as Data[])
  .map((item) => [String(item.question).slice(2), item.answer]));

test("the form list pages the organizer's own forms in the app's order", async () => {
  const {context, counted} = run(fixture());
  const all = valid("list_forms_output.schema.json",
    await listForms(context, {}));
  assert.deepEqual((all.forms as Data[]).map((item) => item.formId),
    ["signup", "survey", "same"]);
  assert.deepEqual((all.forms as Data[])[0], {formId: "signup",
    title: "Form signup", status: "published", purpose: "registration",
    responseCount: 2, updatedAt: "1970-01-01T00:00:03.000Z"});
  assert.doesNotMatch(JSON.stringify(all), INTERNALS);
  const paged: unknown[] = [];
  let cursor: unknown;
  do {
    const page = await listForms(context,
      {limit: 1, ...(cursor ? {cursor} : {})});
    paged.push(...(page.forms as Data[]).map((item) => item.formId));
    cursor = page.nextCursor;
  } while (cursor);
  assert.deepEqual(paged, ["signup", "survey", "same"]);
  const foreign = Buffer.from(JSON.stringify({read: "events.list",
    updatedAt: 1, id: "a"})).toString("base64url");
  for (const input of [{cursor: foreign}, {cursor: "bad"}, {limit: 51},
    {status: "draft"}]) {
    await assert.rejects(listForms(context, input), AgentDoorRefusal);
  }
  assert.deepEqual(counted, []);
});

test("responses give every answer, without contact details the agent wasn't given", async () => {
  const {context, counted} = run(fixture());
  const output = await responsesOf(context);
  assert.equal(output.contactDetails, false);
  assert.deepEqual(rows(output).map((row) =>
    [row.responseId, row.name, row.phone, row.email]), [
    ["r2", null, null, null], ["r1", "Asha Rao", null, null]]);
  const given = answers(rows(output)[1]);
  // All 17, though the app's list stops at 12 and drops detail-only ones.
  assert.equal(Object.keys(given).length, QUESTIONS.length);
  assert.equal(given.why, "Text me on [hidden]");
  assert.deepEqual(given.diet, ["Vegan", "Nuts"]);
  assert.equal(given.born, "1994-02-03");
  assert.deepEqual([given.mobile, given.backup, given.social],
    [null, null, null]);
  assert.deepEqual([given.photo, given.signed, given.empty],
    ["Attached", "Attached", null]);
  assert.equal(given.more7, 7);
  assert.doesNotMatch(JSON.stringify(output), INTERNALS);
  assert.doesNotMatch(JSON.stringify(output),
    /98000|guests\.example|asha\.handle|rao\.backup/u);
  assert.deepEqual(counted, [2]);
});

test("responses include contact details with the scope, and still no internals", async () => {
  const output = await responsesOf(run(fixture(), {contacts: true}).context);
  assert.equal(output.contactDetails, true);
  const [nameless, asha] = rows(output);
  assert.equal(nameless.name, "+919800000012");
  assert.deepEqual([asha.phone, asha.email],
    ["+919800000011", "asha@guests.example"]);
  const given = answers(asha);
  assert.deepEqual([given.why, given.mobile, given.backup, given.social],
    [ANSWERS.why, ANSWERS.mobile, ANSWERS.backup, ANSWERS.social]);
  assert.equal(given.photo, "Attached");
  assert.doesNotMatch(JSON.stringify(output), INTERNALS);
});

test("an answer whose question is missing from its version is treated as a contact detail", async () => {
  const db = fixture();
  db.put("organizerFormVersions/signup-v1", seededRecord("organizerFormVersions/signup-v1", {organizerId: "org-one",
    formId: "signup", version: 1, definition: {sections: [{questions: [
      question("diet", "multiChoice")]}]}}));
  const given = answers(rows(await responsesOf(run(db).context))[1]);
  assert.deepEqual([given.why, given.diet], [null, ["Vegan", "Nuts"]]);
});

test("responses page one at a time, and a withdrawn one never appears", async () => {
  const db = fixture();
  const {context} = run(db);
  const first = await responsesOf(context, {limit: 1});
  const second = await responsesOf(context,
    {limit: 1, cursor: first.nextCursor});
  assert.deepEqual([...rows(first), ...rows(second)]
    .map((row) => row.responseId), ["r2", "r1"]);

  // r1 is withdrawn after the list was read and before its answers are.
  const getAll = db.getAll.bind(db);
  db.getAll = async (...refs) => {
    if (refs[0].path.startsWith("organizerFormResponses/")) {
      await db.doc("organizerFormResponses/r1")
        .update({status: "withdrawn", withdrawnAt: at("2026-12-23")});
    }
    return getAll(...refs);
  };
  const late = run(db);
  const output = await responsesOf(late.context);
  assert.deepEqual(rows(output).map((row) => row.responseId), ["r2"]);
  assert.deepEqual(late.counted, [1]);
});

test("another organizer's form is refused, and a meter refusal returns nothing", async () => {
  const db = fixture();
  const {context, counted} = run(db, {contacts: true});
  const file = bucket();
  for (const formId of ["theirs", "nothing", undefined]) {
    await assert.rejects(listFormResponses(context, {formId}, file.deps),
      AgentDoorRefusal);
    await assert.rejects(exportFormResponses(context, {formId}, file.deps),
      AgentDoorRefusal);
  }
  assert.deepEqual(counted, []);
  const limited = run(db, {contacts: true, refuse: true}).context;
  await assert.rejects(listFormResponses(limited, {formId: "signup"},
    file.deps), /Daily limit/u);
  await assert.rejects(exportFormResponses(limited, {formId: "signup"},
    file.deps), /Daily limit/u);
  assert.deepEqual(db.paths("organizerFormExports/"), []);
});

const budget = (db: FakeFirestore) => db.children("rateLimits")
  .filter(([id]) => id.includes("requestOrganizerFormExport"))
  .map(([, data]) => data.count);

test("an export is polled to its link without counting or spending again", async () => {
  const db = fixture();
  const {context, counted} = run(db, {contacts: true});
  const file = bucket();
  const poll = async () => valid(EXPORT, await exportFormResponses(context,
    {formId: "signup"}, file.deps));
  const first = await poll();
  assert.deepEqual([first.status, first.format, first.downloadUrl,
    first.rowCount, first.expiresAt], ["pending", "csv", null, null, null]);
  assert.match(String(first.nextStep), /Call again with the same input/u);
  const spent = budget(db);
  for (let index = 0; index < 12; index++) await poll();
  assert.equal(db.paths("organizerFormExports/").length, 1);

  await processOrganizerFormExport(
    db.paths("organizerFormExports/")[0].split("/")[1],
    {firestore: () => db.asFirestore(), checkRateLimit: async () => undefined,
      storageBucket: file.deps.storageBucket,
      timestamp: () => Timestamp.fromDate(NOW)});
  const done = await poll();
  assert.deepEqual([done.status, done.rowCount, done.error,
    done.expiresAt], ["completed", 2, null, "2026-12-23T10:45:00.000Z"]);
  assert.match(String(done.downloadUrl), /^https:\/\/files\.example\.test\//u);
  assert.deepEqual(file.signed, [NOW.getTime() + 15 * 60_000]);
  assert.match(file.saved[0], /asha@guests\.example/u);
  assert.doesNotMatch(file.saved[0], /Withdrawn Guest/u);
  assert.doesNotMatch(JSON.stringify(done), /member-uid|requestId/u);
  assert.deepEqual(counted, ["file"]);
  assert.equal(spent.length, 1);
  assert.deepEqual(budget(db), spent);
});

test("a withdrawal after the file was made gives a new file, never the old link", async () => {
  const db = fixture();
  const {context, counted} = run(db, {contacts: true});
  const file = bucket();
  const ask = async () => valid(EXPORT, await exportFormResponses(context, {formId: "signup"}, file.deps));
  const build = () => Promise.all(db.paths("organizerFormExports/").map((path) =>
    processOrganizerFormExport(path.split("/")[1], {firestore: () => db.asFirestore(),
      checkRateLimit: async () => undefined, storageBucket: file.deps.storageBucket,
      timestamp: () => Timestamp.fromDate(NOW)})));
  await ask();
  await build();
  assert.equal((await ask()).status, "completed");
  const [id, answered] = db.children("organizerFormResponses").find(([, data]) => data.status === "submitted" &&
    JSON.stringify(data).includes("asha@guests.example")) as [string, Data];
  db.put(`organizerFormResponses/${id}`, seededRecord(`organizerFormResponses/${id}`, {...answered, status: "withdrawn", withdrawnAt: Timestamp.fromDate(NOW)}));
  const next = await ask();
  assert.deepEqual([next.status, next.downloadUrl], ["pending", null]);
  await build();
  assert.equal((await ask()).status, "completed");
  assert.doesNotMatch(file.saved.at(-1) as string, /asha@guests\.example/u);
  assert.deepEqual(counted, ["file", "file"]);
});

test("another format or a later hour is a new export, but a wait across the hour isn't", async () => {
  const db = fixture();
  const file = bucket();
  const ask = async (time: string, input: Data = {}) => {
    const {context, counted} = run(db, {contacts: true,
      now: new Date(`2026-12-23T${time}:00.000Z`)});
    const output = valid(EXPORT, await exportFormResponses(context,
      {formId: "signup", ...input}, file.deps));
    return {output, counted};
  };
  assert.deepEqual((await ask("10:58")).counted, ["file"]);
  assert.deepEqual((await ask("11:03")).counted, []);
  assert.deepEqual((await ask("11:03", {format: "xlsx"})).counted, ["file"]);
  assert.deepEqual((await ask("11:30")).counted, ["file"]);
  assert.equal(db.paths("organizerFormExports/").length, 3);
  // The worker never ran: the app calls that interrupted after ten minutes.
  const {output, counted} = await ask("11:45");
  assert.deepEqual([output.status, output.downloadUrl, counted],
    ["failed", null, []]);
  assert.match(String(output.error), /interrupted/u);
  assert.match(String(output.nextStep), /12:00 UTC/u);
});

test("an export needs the contact scope and a known format", async () => {
  const db = fixture();
  await assert.rejects(exportFormResponses(run(db).context,
    {formId: "signup"}, bucket().deps), /phone numbers/u);
  await assert.rejects(exportFormResponses(run(db, {contacts: true}).context,
    {formId: "signup", format: "pdf"}, bucket().deps), /csv or xlsx/u);
});
