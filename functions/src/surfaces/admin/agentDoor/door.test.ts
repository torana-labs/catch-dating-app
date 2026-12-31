import assert from "node:assert/strict";
import {test} from "node:test";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {
  ADMIN_AGENT_PERMISSIONS, ADMIN_AGENT_TOOLS, type AdminAgentTool,
} from "../../../platform/generated/adminActionCatalog";
import {
  decideAdminApproval, listAdminApprovals, type AdminApprovalView,
} from "./approvals";
import {ADMIN_AGENT_CALLABLES} from "../../../entries/admin/wiring/agentCallables";
import type {AdminCallable} from "./callables";
import {salesError} from "../../../domain/sales/errors";
import {redactContacts} from "../../../domain/sales/salesAssistant/redact";
import {adminDecideAssistantRequest} from "../../../entries/admin/wiring/assistantRequests";
import {payloadFor} from "./run";
import {adminSession} from "./session";
import {permissionsFor} from "../../../domain/sales/salesAssistant/adminPermissions";

// An Admin agent holds less than the staff member it acts for, changes
// nothing a person has to decide, and never sees how to reach somebody.

type Data = Record<string, unknown>;
const NOW = new Date("2026-12-23T10:00:00.000Z");
const EVERY = ADMIN_AGENT_PERMISSIONS.map(({id}) => id);
const ROLES = ["admin", "adminOwner", "safetyReviewer", "support"];

interface Call {
  callable: string;
  data: Data;
  auth: CallableRequest["auth"];
}

interface Schema {
  type?: string | string[];
  enum?: unknown[];
  const?: unknown;
  pattern?: string;
  format?: string;
  minLength?: number;
  minimum?: number;
  minItems?: number;
  maxItems?: number;
  minProperties?: number;
  required?: string[];
  properties?: Record<string, Schema>;
  items?: Schema;
  oneOf?: Schema[];
  anyOf?: Schema[];
}

/** Values that fit the patterns these inputs use, tried in turn. */
const TEXTS = ["Checked by staff.", "2026-12", "2026-12-23T10:00:00.000Z", "2026-12-23",
  "INR", "in-mumbai", "a".repeat(64), "a".repeat(40), `lr-${"a".repeat(40)}`,
  `swi_${"a".repeat(64)}`,
  `whatsapp-${"a".repeat(64)}`, `wt-${"a".repeat(40)}`, "https://example.test/page", "example_one", "example-one", "example", "123",
  "www.example.test"];

/** The smallest input a schema allows, with its first optional field if it needs one. */
function fits(schema: Schema): unknown {
  if (schema.const !== undefined) return schema.const;
  if (schema.enum) return schema.enum.find((value) => value !== null);
  const choice = (schema.oneOf ?? schema.anyOf)?.find(({type}) => type !== "null");
  if (choice) return fits(choice);
  const type = Array.isArray(schema.type) ?
    schema.type.find((entry) => entry !== "null") : schema.type;
  if (type === "boolean") return true;
  if (type === "integer" || type === "number") return Math.max(1, schema.minimum ?? 1);
  if (type === "array") {
    return Array.from({length: schema.minItems ?? 0}, () => fits(schema.items ?? {}));
  }
  if (type === "object" || schema.properties) {
    const all = Object.keys(schema.properties ?? {});
    const keys = [...new Set([...schema.required ?? [],
      ...all.slice(0, schema.minProperties ?? 0)])];
    return Object.fromEntries(keys.map((key) => [key, fits(schema.properties?.[key] ?? {})]));
  }
  const text = TEXTS.find((value) => value.length >= (schema.minLength ?? 0) &&
    (!schema.pattern || new RegExp(schema.pattern, "u").test(value)) &&
    (schema.format !== "date-time" || value.includes("T10:")) &&
    (schema.format !== "uri" || value.startsWith("https:")));
  assert.ok(text, `no sample for ${JSON.stringify(schema)}`);
  return text;
}

/** The same schema, asking for every field and every list at its longest. */
function fullest(schema: Schema): Schema {
  const {properties, items, oneOf, anyOf} = schema;
  return {...schema,
    ...(properties ? {required: Object.keys(properties), properties: Object.fromEntries(
      Object.entries(properties).map(([key, value]) => [key, fullest(value)]))} : {}),
    // Lists of plain values read as one line, however long they are.
    ...(items?.properties ? {items: fullest(items), minItems: schema.maxItems ?? 1} : {}),
    ...(oneOf ? {oneOf: oneOf.map(fullest)} : {}),
    ...(anyOf ? {anyOf: anyOf.map(fullest)} : {})};
}

const exampleInput = (ask: AdminAgentTool): Data => fits(ask.inputSchema as Schema) as Data;

/** One connected assistant whose person, access and records tests control. */
function door(options: {roles?: string[]; permissions?: string[]} = {}) {
  const db = new FakeFirestore();
  const account = {disabled: false, tokensValidAfterTime: undefined as string | undefined,
    customClaims: Object.fromEntries((options.roles ?? ["adminOwner"])
      .map((role) => [role, true])) as Record<string, unknown>};
  const delegation = {clientId: "assistant-one", actorUid: "staff-one",
    adminPermissions: options.permissions ?? EVERY, allowedActions: [],
    issuedAt: "2026-12-20T10:00:00.000Z", expiresAt: "2027-03-01T00:00:00.000Z",
    revoked: false};
  const grant = (patch: Data = {}) => db.doc("assistantDelegations/delegation-one")
    .set({...delegation, ...patch});
  void db.doc("assistantClients/assistant-one").set({active: true});
  void grant();
  void db.doc("organizers/org-one").set({name: "Example Run Club"});
  const calls: Call[] = [];
  const answers: Record<string, (data: Data) => unknown> = {};
  const callables = Object.fromEntries(Object.keys(ADMIN_AGENT_CALLABLES)
    .map((callable) => [callable, async (): Promise<AdminCallable> => ({
      run: async (request) => {
        const data = request.data as Data;
        calls.push({callable, data, auth: request.auth});
        return answers[callable]?.(data) ?? {};
      }})]));
  const deps = {db: db as unknown as FirebaseFirestore.Firestore,
    now: () => NOW, getUser: async () => account, callables};
  let charged = 0;
  const session = adminSession({...deps, oauthClientId: "app-one",
    charge: async () => {
      charged++;
    }}, "assistant-one");
  const names = async () => (await session.listTools()).map(({name}) => name);
  const decide = (view: AdminApprovalView, decision: "approve" | "decline" = "approve",
    uid = "staff-one", roles: string[] = Object.keys(account.customClaims)) =>
    decideAdminApproval(deps, {auth: {uid, token: {uid,
      ...Object.fromEntries(roles.map((role) => [role, true]))}},
    data: {}, rawRequest: {headers: {origin: "admin"}}} as unknown as
      CallableRequest<unknown>, uid, {approvalId: view.approvalId, decision,
      previewHash: view.previewHash});
  return {db, account, grant, calls, answers, session, names, decide, deps,
    charged: () => charged,
    waiting: async (uid = "staff-one") => (await listAdminApprovals(deps, uid)).approvals};
}

const tool = (id: string): AdminAgentTool => {
  const found = ADMIN_AGENT_TOOLS.find((candidate) => candidate.id === id);
  assert.ok(found, id);
  return found;
};
/** What a deployed callable is given. */
function endpoint(callable: unknown) {
  const {secretEnvironmentVariables = [], timeoutSeconds} =
    (callable as {__endpoint: {secretEnvironmentVariables?: Array<{key: string}>;
      timeoutSeconds?: unknown}}).__endpoint;
  return {secrets: secretEnvironmentVariables.map(({key}) => key),
    seconds: typeof timeoutSeconds === "number" ? timeoutSeconds : 60};
}
const refusal = (code: string) => (error: unknown) =>
  (error as {code?: string}).code === code;

test("every tool has a callable behind it, and no callable is spare", async () => {
  const used = new Set(ADMIN_AGENT_TOOLS.map(({callable}) => callable));
  const missing = [...used].filter((name) => !ADMIN_AGENT_CALLABLES[name]);
  assert.deepEqual(missing, []);
  for (const name of used) {
    const callable = await ADMIN_AGENT_CALLABLES[name]();
    assert.equal(typeof callable?.run, "function", name);
  }
});

test("approving has every secret and all the time an action may need", async () => {
  const {secrets, seconds} = endpoint(adminDecideAssistantRequest);
  for (const ask of ADMIN_AGENT_TOOLS.filter(({rule}) => rule === "ask")) {
    const needs = endpoint(await ADMIN_AGENT_CALLABLES[ask.callable]());
    assert.deepEqual(needs.secrets.filter((key) => !secrets.includes(key)), [], ask.id);
    assert.ok(needs.seconds <= seconds, ask.id);
  }
});

for (const role of ROLES) {
  test(`an agent of someone with only ${role} never exceeds that role`, async () => {
    const d = door({roles: [role]});
    const allowed = ADMIN_AGENT_TOOLS.filter(({roles}) => roles.includes(role));
    const names = (await d.names()).filter((name) => name !== "approvals_status");
    assert.deepEqual(names.sort(), allowed.map(({name}) => name).sort());
    for (const other of ADMIN_AGENT_TOOLS.filter(({roles}) => !roles.includes(role))) {
      assert.equal(await d.session.callTool(other.name, {}), null, other.id);
    }
    assert.equal(d.calls.length, 0);
    assert.deepEqual([...permissionsFor([role])].sort(),
      [...new Set(allowed.map(({permission}) => permission))].sort());
  });
}

test("safety reports reach only the Owner and the safety reviewer", () => {
  for (const {roles} of ADMIN_AGENT_TOOLS.filter(({permission}) => permission === "safety.cases")) {
    assert.deepEqual([...roles].sort(), ["adminOwner", "safetyReviewer"]);
  }
  assert.ok(ADMIN_AGENT_TOOLS.filter(({permission}) => permission === "safety.cases")
    .every(({rule}) => rule === "look"));
  // The overview lists open reports beside signups, under no safety permission.
  assert.ok(!ADMIN_AGENT_TOOLS.some(({callable}) => callable === "adminGetOverview"));
});

test("in support, only a note or an assignment saves without a person", () => {
  const rules = Object.fromEntries(ADMIN_AGENT_TOOLS
    .filter(({id, rule}) => id.startsWith("support.") && rule !== "look")
    .map(({id, rule}) => [id, rule]));
  assert.deepEqual(rules, {
    "support.conversations.update:open": "do",
    "support.conversations.update:waitingOnThem": "ask",
    "support.conversations.update:closed": "ask",
    "support.messages.record:note": "do",
    "support.replies.upsert": "ask"});
});

test("nobody can be looked up by phone number", async () => {
  const d = door();
  const {name} = tool("people.search");
  for (const query of ["98765", "98765 43210", "+91 98765", "9-8-7-6-5", "98765 a",
    "a 98765", "９８７６５", "9876543210abc"]) {
    await assert.rejects(d.session.callTool(name, {query, limit: 5}),
      refusal("contact_hidden"), query);
  }
  assert.equal(d.calls.length, 0);
  await d.session.callTool(name, {query: "Priya", limit: 5});
  assert.equal(d.calls.length, 1);
});

test("each permission gives only its own tools", async () => {
  for (const {id} of ADMIN_AGENT_PERMISSIONS) {
    const names = (await door({permissions: [id]}).names())
      .filter((name) => name !== "approvals_status");
    const expected = ADMIN_AGENT_TOOLS.filter((candidate) =>
      candidate.permission === id && candidate.roles.includes("adminOwner"));
    assert.deepEqual(names.sort(), expected.map(({name}) => name).sort(), id);
  }
});

test("a call runs as the person, never as a fresh sign-in", async () => {
  const d = door();
  const look = tool("organizers.get");
  await d.session.callTool(look.name, {organizerId: "org-one"});
  const [call] = d.calls;
  assert.equal(call.auth?.uid, "staff-one");
  const token = call.auth?.token as unknown as Data;
  assert.equal(token.auth_time, Date.parse("2026-12-20T10:00:00.000Z") / 1000);
  assert.equal(token.assistantClientId, "assistant-one");
  assert.equal(d.charged(), 1);
  const [entry] = (await d.db.collection("agentDoorActivity").get()).docs
    .map((doc) => doc.data() as Data);
  assert.equal(entry.action, "organizers.get");
  assert.equal(entry.outcome, "done");
  assert.equal(entry.organizerId, null);
});

test("access stops with the role, the account, a revoked sign-in or the delegation", async () => {
  const look = tool("organizers.get");
  const call = (d: ReturnType<typeof door>) =>
    d.session.callTool(look.name, {organizerId: "org-one"});
  const demoted = door();
  demoted.account.customClaims = {};
  assert.equal(await call(demoted), null);
  const disabled = door();
  disabled.account.disabled = true;
  await assert.rejects(call(disabled), refusal("access_ended"));
  const signedOut = door();
  signedOut.account.tokensValidAfterTime = "2026-12-22T00:00:00.000Z";
  await assert.rejects(call(signedOut), refusal("access_ended"));
  const over = door();
  await over.grant({expiresAt: "2026-12-22T00:00:00.000Z"});
  await assert.rejects(call(over), refusal("access_ended"));
  for (const d of [demoted, disabled, signedOut, over]) assert.equal(d.calls.length, 0);
});

test("no answer holds a phone number or an email", async () => {
  const d = door();
  d.answers.adminGetOrganizerDetails = () => ({organizer: {name: "Example Run Club",
    email: "host@example.test", instagramHandle: "example.runs",
    contact: {phoneNumber: "98765 43210", emailVerified: true},
    note: "Call +91 98765 43210 or write host@example.test, wa.me/919876543210"}});
  const answer = await d.session.callTool(tool("organizers.get").name,
    {organizerId: "org-one"}) as {organizer: Data};
  assert.doesNotMatch(JSON.stringify(answer), /98765|43210|host@example/u);
  assert.equal(answer.organizer.instagramHandle, "example.runs");
  assert.deepEqual((answer.organizer.contact as Data).emailVerified, true);
  assert.equal(redactContacts("Ends 2026-12-23T10:00:00.000Z"), "Ends 2026-12-23T10:00:00.000Z");
  assert.deepEqual(redactContacts({createdAtMillis: 1798044341000, orderId: "order_9876543210ab"}),
    {createdAtMillis: 1798044341000, orderId: "order_9876543210ab"});
  for (const number of ["987 654 3210", "9876 543 210", "9779812345678", "977-9812345678",
    "(202) 555-0123", "09876543210", "+44 20 7946 0958", "98765-43210"]) {
    assert.equal(redactContacts(`Call ${number}.`), "Call [hidden].", number);
  }
  assert.deepEqual(redactContacts({phone: 9876543210, whatsappCount: 12345678901, amountMinor: 9876543210}),
    {phone: "[hidden]", whatsappCount: 12345678901, amountMinor: 9876543210});
  for (const kept of ["2026-12-23 2026-12-24", "INR 1234567890", "2026-27/001"]) {
    assert.equal(redactContacts(kept), kept);
  }
  d.answers.adminGetOrganizerDetails = () => {
    throw new HttpsError("not-found", "Nobody has host@example.test.");
  };
  await assert.rejects(d.session.callTool(tool("organizers.get").name, {organizerId: "org-one"}),
    (error: Error) => !error.message.includes("host@example"));
});

test("a refusal that says what to do keeps its own code and remedy", async () => {
  const d = door();
  const {name} = tool("sales.fitQueue.list");
  const refused = async (error: HttpsError) => {
    d.answers.adminListSalesFitQueue = () => {
      throw error;
    };
    return d.session.callTool(name, {view: "ranked"})
      .then(() => assert.fail("answered"), (failure: unknown) => failure);
  };
  const own = await refused(salesError("failed-precondition", "fit_policy_missing",
    "Fit scoring isn't set up yet.", "The Owner saves one in Admin, or host@example.test."));
  assert.deepEqual([(own as Data).code, (own as Data).remedy],
    ["fit_policy_missing", "The Owner saves one in Admin, or [hidden]."]);
  const plain = await refused(new HttpsError("failed-precondition", "It changed."));
  assert.equal((plain as Data).code, undefined);
  assert.match(String((plain as Data).remedy), /Read the record again/u);
});

test("a walkthrough as far ahead as the calendar goes can be asked about", async () => {
  const d = door();
  const bookingId = `wt-${"b".repeat(40)}`;
  // The list answers two weeks unless it is asked for more.
  d.answers.adminListWalkthroughBookings = ({days = 14}) =>
    ({bookings: Number(days) > 27 ? [{bookingId}] : []});
  for (const id of ["walkthroughs.update-booking:confirm", "walkthroughs.update-booking:cancel"]) {
    const ask = tool(id);
    const asked = await d.session.callTool(ask.name,
      {...exampleInput(ask), bookingId}) as Data;
    assert.equal(asked.status, "pending", id);
  }
});

/** Asks to stop or let search engines list one organizer. */
async function askToIndex(d: ReturnType<typeof door>) {
  const ask = tool("organizers.set-index-status");
  const input = {...exampleInput(ask), organizerId: "org-one"};
  const asked = await d.session.callTool(ask.name, input) as Data;
  return {ask, input, asked};
}

test("an ask waits for the person, then runs as them, once", async () => {
  const d = door();
  d.answers.adminGetOrganizerDetails = () => ({organizer: {name: "Example Run Club"}});
  const {ask, asked} = await askToIndex(d);
  assert.equal(asked.status, "pending");
  assert.match(String(asked.approveUrl), /\/requests\/ap_/u);
  assert.equal(d.calls.filter(({callable}) => callable === ask.callable).length, 0);
  assert.deepEqual(await d.waiting("someone-else"), []);
  const [view] = await d.waiting();
  assert.match(view.summary.headline, /Example Run Club/u);
  assert.ok(view.rows.length > 0);
  await assert.rejects(d.decide(view, "approve", "someone-else"), /isn't waiting/u);
  // The person lost the role since the agent asked.
  await assert.rejects(d.decide(view, "approve", "staff-one", ["safetyReviewer"]), /isn't waiting/u);
  const done = await d.decide(view);
  assert.equal(done.status, "approved");
  const ran = d.calls.filter(({callable}) => callable === ask.callable);
  assert.equal(ran.length, 1);
  assert.equal((ran[0].auth?.token as unknown as Data).assistantClientId, undefined);
  await assert.rejects(d.decide(view), /isn't waiting/u);
  const status = await d.session.callTool("approvals_status", {}) as {approvals: Data[]};
  assert.equal(status.approvals[0].status, "approved");
});

test("a declined ask runs nothing", async () => {
  const d = door();
  const {ask} = await askToIndex(d);
  const [view] = await d.waiting();
  assert.equal((await d.decide(view, "decline")).status, "declined");
  assert.ok(d.calls.every(({callable}) => callable !== ask.callable));
});

test("a request the callable refuses goes back to waiting", async () => {
  const d = door();
  const {ask} = await askToIndex(d);
  d.answers[ask.callable] = () => {
    throw new HttpsError("failed-precondition", "Publish the page first.");
  };
  const [view] = await d.waiting();
  await assert.rejects(d.decide(view), /Publish the page first/u);
  assert.equal((await d.waiting())[0].status, "pending");
});

test("losing the permission takes its waiting requests with it", async () => {
  const d = door();
  await askToIndex(d);
  const [view] = await d.waiting();
  await d.grant({adminPermissions: ["growth.reports"]});
  assert.deepEqual(await d.waiting(), []);
  await assert.rejects(d.decide(view), /isn't waiting/u);
});

test("a person sees whose bill it is, how much, and everything that is sent", async () => {
  const d = door();
  const ask = tool("finance.manage-organizer-bills:writeOff");
  await d.db.doc("organizerBills/bill-one").set({billId: "bill-one", organizerId: "org-one",
    organizerName: "Example Run Club", month: "2026-11", status: "sent", totalMinor: 118000, revision: 3});
  await d.session.callTool(ask.name, {billId: "bill-one", expectedRevision: 3});
  const [view] = await d.waiting();
  assert.match(view.summary.headline, /Example Run Club$/u);
  assert.ok(view.summary.lines.includes("Total: 1180.00"), view.summary.lines.join("; "));
  assert.ok(view.summary.lines.includes("Status: sent"));
  assert.deepEqual(view.rows.map(({label}) => label), ["Bill", "Expected revision", "Note"]);
});

test("a change that names no organizer says it reaches all of them", async () => {
  const d = door();
  const ask = tool("finance.manage-commercial-terms:replace");
  await d.session.callTool(ask.name, exampleInput(ask));
  const [view] = await d.waiting();
  assert.ok(view.rows.some(({label, value}) =>
    label === "Organizer" && value === "All organizers"), JSON.stringify(view.rows));
  const routing = tool("finance.manage-payment-routing:replace");
  await d.session.callTool(routing.name, {expectedRevision: 1});
  const routed = (await d.waiting()).find(({commandId}) => commandId === routing.id);
  assert.deepEqual(routed?.rows.filter(({value}) => value !== "1"), [
    {label: "Organizer", value: "All organizers"},
    {label: "Country iso code", value: "Not given"},
    {label: "Form fee", value: "None"}, {label: "Event admission", value: "None"},
    {label: "Host membership", value: "Not given"}]);
});

test("a request too long to check is refused, never cut short", async () => {
  const d = door();
  const long = tool("sales.imports.apply");
  const input = fits(fullest(long.inputSchema as Schema)) as Data;
  await assert.rejects(d.session.callTool(long.name, input), refusal("too_long"));
  assert.deepEqual(await d.waiting(), []);
});

test("a request whose record is gone, or changed in that moment, can still be declined", async () => {
  for (const code of ["gone", "aborted"] as const) {
    const d = door();
    const ask = tool("finance.manage-organizer-bills:send");
    const bill = d.db.doc("organizerBills/bill-one");
    await bill.set({organizerId: "org-one", status: "draft", totalMinor: 100, revision: 1});
    await d.session.callTool(ask.name, {billId: "bill-one", expectedRevision: 1});
    const [view] = await d.waiting();
    if (code === "gone") await bill.delete();
    else {
      d.answers[ask.callable] = () => {
        throw new HttpsError("aborted", "This bill changed. Review it again.");
      };
    }
    await assert.rejects(d.decide(view), code === "gone" ? /isn't there/u : /bill changed/u);
    assert.equal((await d.waiting())[0].status, "pending", code);
    assert.equal((await d.decide(view, "decline")).status, "declined", code);
  }
});

// Every ask that isn't checked by its own revision alone reads the record first.
const checked = ADMIN_AGENT_TOOLS.filter(({rule, before}) => rule === "ask" &&
  before && before !== "revision" && !("none" in before));

for (const permission of new Set(checked.map((ask) => ask.permission))) {
  test(`${permission}: a record that changed since the ask is refused`, async () => {
    for (const ask of checked.filter((entry) => entry.permission === permission)) {
      const {before} = ask;
      assert.ok(before && before !== "revision" && !("none" in before));
      const lookup = "action" in before ? before : null;
      const find = lookup?.find?.slice(1);
      const input: Data = {...exampleInput(ask), ...(find === "replyId" ? {replyId: "reply-one"} : {})};
      const d = door();
      let state = "first";
      const store = async () => {
        if (!("record" in before)) return;
        const id = before.id.startsWith("$") ? String(input[before.id.slice(1)]) : before.id;
        await d.db.doc(`${before.record}/${id}`).set({revision: state === "first" ? 1 : 2});
      };
      if (lookup) {
        d.answers[tool(lookup.action).callable] = () =>
          ({items: [{...(find ? {id: input[find]} : {}), state}], generatedAt: Math.random()});
      }
      await store();
      await d.session.callTool(ask.name, input);
      if (lookup) {
        // What the lookup is sent is something its own callable accepts.
        const looked = tool(lookup.action);
        const sent = d.calls.find(({callable, data}) => callable === looked.callable &&
          isLookup(lookup.action, callable, data));
        const shown = Object.keys((looked.inputSchema as Schema).properties ?? {});
        assert.doesNotThrow(() => payloadFor(looked, Object.fromEntries(Object.entries(sent?.data ?? {})
          .filter(([key, value]) => shown.includes(key) && value !== null))), ask.id);
      }
      const [view] = await d.waiting();
      const applied = () => d.calls.filter(({callable, data}) => callable === ask.callable &&
        !(lookup && isLookup(lookup.action, callable, data))).length;
      state = "second";
      await store();
      const changed = await d.decide(view);
      assert.equal(changed.status, "changed", ask.id);
      assert.equal(applied(), 0, ask.id);
      // The person reads the new state, and approves that.
      assert.equal((await d.decide(changed.approval)).status, "approved", ask.id);
      assert.equal(applied(), 1, ask.id);
    }
  });
}

/** Whether a call was the lookup, for callables that hold both. */
function isLookup(action: string, callable: string, data: Data): boolean {
  const lookup = tool(action);
  return lookup.callable === callable && Object.entries(lookup.fill)
    .every(([key, value]) => data[key] === value);
}
