/* eslint-disable max-len */
import assert from "node:assert/strict";
import {test} from "node:test";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {FakeFirestore} from "../../shared/testing/fakeFirestore";
import {
  ADMIN_AGENT_PERMISSIONS, ADMIN_AGENT_TOOLS, type AdminAgentTool,
} from "../../shared/generated/adminActionCatalog";
import {
  decideAdminApproval, listAdminApprovals, type AdminApprovalView,
} from "./approvals";
import {ADMIN_AGENT_CALLABLES, type AdminCallable} from "./callables";
import {redactContacts} from "./redact";
import {adminDecideAssistantRequest} from "./requestCallables";
import {adminSession} from "./session";
import {permissionsFor} from "../../salesAssistant/adminPermissions";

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
  `whatsapp-${"a".repeat(64)}`, `wt-${"a".repeat(40)}`, "https://example.test/page", "example_one", "example-one", "example"];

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

// Every ask that isn't checked by its own revision reads the record first.
const checked = ADMIN_AGENT_TOOLS.filter(({rule, before}) => rule === "ask" &&
  before && before !== "revision" && !("none" in before));

for (const permission of new Set(checked.map((ask) => ask.permission))) {
  test(`${permission}: a record that changed since the ask is refused`, async () => {
    for (const ask of checked.filter((entry) => entry.permission === permission)) {
      const {before} = ask;
      assert.ok(before && before !== "revision" && "action" in before);
      const input = exampleInput(ask);
      const d = door();
      let state = "first";
      const found = before.find ? {id: input[before.find.slice(1)]} : {};
      d.answers[tool(before.action).callable] = () =>
        ({items: [{...found, state}], generatedAt: Math.random()});
      await d.session.callTool(ask.name, input);
      const [view] = await d.waiting();
      const applied = () => d.calls.filter(({callable, data}) =>
        callable === ask.callable && !isLookup(before.action, callable, data)).length;
      state = "second";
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
