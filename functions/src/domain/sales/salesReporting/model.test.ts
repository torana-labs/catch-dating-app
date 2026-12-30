import {seededRecord} from
  "../../../platform/testing/storedRecord";
import assert from "node:assert/strict";
import test from "node:test";
import {summarizeFunnel, validateInput, type ReportRow} from "./model";
import {getSalesFunnel, type FunnelDeps} from "./service";
import {summarizeOutreach} from "./outreach";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {schemaErrorMessages} from "../../../platform/generated/schemaValidationRuntime";
const now = "2026-09-28T10:00:00.000Z";
const since = "2026-09-21T10:00:00.000Z";
const row = (id: string, data: Record<string, unknown>): ReportRow =>
  ({id, data: {classification: "sales_private", ...data}});
const accounts = ["a", "b", "c"].map((id) => row(id,
  {organizerId: id, researchStatus: "qualified", suppressionStatus: "clear"}));
const opportunity = (id: string, organizerId: string, stage: string) =>
  row(id, {opportunityId: id, organizerId, stage, nextStep: "Follow up", nextStepAt: since});
test("distinct hosts differ from opportunity totals and repeated movements", () => {
  const result = summarizeFunnel({since}, now, accounts,
    [opportunity("one", "a", "contacted"), opportunity("two", "a", "contacted"),
      opportunity("three", "a", "closed_lost"), opportunity("four", "b", "new_enquiry")],
    [], [row("h1", {organizerId: "a", toStage: "contacted", changedAt: since}),
      row("h2", {organizerId: "a", toStage: "contacted", changedAt: now})]);
  assert.equal(result.activeHosts, 3);
  assert.equal(result.opportunities, 4);
  assert.equal(result.hostsWithOpportunities, 2);
  assert.deepEqual(result.stages.find((item) => item.stage === "contacted"),
    {stage: "contacted", opportunities: 2, distinctHosts: 1,
      enteredInWindow: 2, distinctHostsEntered: 1});
  assert.equal(result.overdueOpportunities, 3);
  assert.equal(result.revenueStatus, "not_calculated");
});
test("restrictions exclude records; held hosts retain service commitments", () => {
  const result = summarizeFunnel({since}, now,
    [row("a", {...accounts[0].data, suppressionStatus: "suppressed"}),
      row("b", {...accounts[1].data, researchStatus: "archived"}), accounts[2]],
    [opportunity("one", "a", "contacted"), opportunity("two", "b", "closed_won"),
      opportunity("three", "c", "closed_won")],
    [row("t1", {organizerId: "a", status: "open", kind: "service_commitment", dueAt: since}),
      row("t2", {organizerId: "c", status: "open", kind: "reply", dueAt: since})],
    [], new Set(["c"]));
  assert.equal(result.activeHosts, 1);
  assert.equal(result.excludedArchivedOrRestrictedHosts, 2);
  assert.equal(result.opportunities, 1);
  assert.equal(result.heldHosts, 1);
  assert.equal(result.openObligations, 1);
  assert.equal(result.overdueObligations, 1);
});
test("a start is any date and time, kept the way records store theirs", () => {
  assert.deepEqual(validateInput({since: "2026-07-01T05:30:00+05:30"}, now), {since: "2026-07-01T00:00:00.000Z"});
  assert.deepEqual(validateInput({since: "2026-07-01T00:00:00Z"}, now), {since: "2026-07-01T00:00:00.000Z"});
});
test("missing steps differ from overdue, and malformed or unbounded dates fail", () => {
  const result = summarizeFunnel({since}, now, accounts,
    [row("one", {opportunityId: "one", organizerId: "a", stage: "new_enquiry"})], [], []);
  assert.equal(result.opportunitiesMissingNextStep, 1);
  assert.equal(result.overdueOpportunities, 0);
  for (const value of [{}, {since: "2026-01-01T00:00:00.000Z"},
    {since: "2027-01-01T00:00:00.000Z"}, {since, extra: true}]) {
    assert.throws(() => validateInput(value, now), /reporting start/u);
  }
});
function fakeDeps(overflow = false, seeded: Record<string, ReportRow[]> = {},
  docs: Record<string, Record<string, unknown>> = {}) {
  const calls: string[] = [];
  const query = (name: string) => ({where: () => query(name),
    limit: (limit: number) => ({name, limit}),
    doc: (id: string) => ({path: `${name}/${id}`, id})});
  const snap = ({path, id}: {path: string; id: string}) =>
    ({id, exists: path in docs, data: () => docs[path] && seededRecord(path, docs[path])});
  const deps = {now: () => new Date(now), authorize: async () => {
    calls.push("auth");
  },
  db: {collection: query, runTransaction: async (fn: (tx: unknown) => unknown,
    options: unknown) => {
    assert.deepEqual(options, {readOnly: true});
    return fn({get: async (target: {name?: string; limit?: number; path?: string; id: string}) => {
      if (target.path) return snap(target as {path: string; id: string});
      const name = String(target.name);
      calls.push(name);
      const records = name === "organizerSalesAccounts" ? accounts : seeded[name] ?? [];
      return {size: overflow ? Number(target.limit) : records.length,
        docs: records.map((record) => ({id: record.id, data: () => record.data}))};
    }, getAll: async (...refs: Array<{path: string; id: string}>) => refs.map(snap)});
  }}} as unknown as FunnelDeps;
  return {deps, calls};
}
test("consistent complete snapshot and fresh authority before returning", async () => {
  const {deps, calls} = fakeDeps();
  const report = await getSalesFunnel(deps, {uid: "employee", roles: ["admin"]}, {since});
  assert.equal(report.activeHosts, 3);
  assert.equal(calls[0], "auth");
  assert.equal(calls.at(-1), "auth");
  assert.equal(calls.filter((item) => item === "auth").length, 2);
});
test("overflow, delegated scope and revoked employee fail without partial totals", async () => {
  const {deps} = fakeDeps(true);
  await assert.rejects(getSalesFunnel(deps, {uid: "employee", roles: ["admin"]}, {since}),
    /No partial company totals/u);
  await assert.rejects(getSalesFunnel(deps,
    {uid: "employee", roles: ["admin"], clientId: "assistant"}, {since}), /employee session/u);
  const fresh = fakeDeps(); let count = 0;
  fresh.deps.authorize = async () => {
    if (++count === 2) throw new Error("Role revoked");
  };
  await assert.rejects(getSalesFunnel(fresh.deps,
    {uid: "employee", roles: ["admin"]}, {since}), /Role revoked/u);
});

const at = (day: number) => `2026-09-${String(day).padStart(2, "0")}T10:00:00.000Z`;
const activity = (id: string, organizerId: string, type: string, day: number, extra: Record<string, unknown> = {}) =>
  row(id, {organizerId, type, occurredAt: at(day), ...extra});
const send = (id: string, organizerId: string, day: number, extra: Record<string, unknown> = {}) =>
  activity(id, organizerId, "outreach_sent_manual", day, {channel: "instagram_dm",
    recipientType: "organizer_account", draftId: `draft-${id}`, ...extra});
const draft = (capabilityId: string | null, referenceId: string | null) => ({draft: {selection: {
  observationId: "clause-obs", capabilityId, referenceId, ctaId: "clause-cta"}}});

test("a reply counts for the latest send before it, and only sends in the window count", () => {
  const known = new Set(["a", "b", "c"]);
  const result = summarizeOutreach({since}, now, known, [
    send("old", "a", 10), activity("r-old", "a", "reply", 11),
    send("s1", "a", 22), send("s2", "a", 24), activity("r1", "a", "reply", 25),
    send("s3", "b", 23, {channel: "email", recipientType: "person"}),
    send("s4", "c", 23), activity("r4", "c", "reply", 26), activity("r4b", "c", "reply", 27),
    send("x", "z", 23), activity("note", "a", "note", 25),
  ], new Map([
    ["draft-s1", draft("clause-cap-a", null)], ["draft-s2", draft("clause-cap-a", "clause-ref")],
    ["draft-s4", draft("clause-cap-c", null)],
  ]), new Map([
    ["clause-cap-a", {template: {templateId: "tpl-forms", revision: 1}}],
    ["clause-cap-c", {template: {templateId: "tpl-forms", revision: 1}}],
    ["clause-cta", {template: {templateId: "tpl-cta", revision: 2}}],
  ]), new Map([["tpl-forms", "Forms that sort applicants for you."]]));
  assert.deepEqual([result.sends, result.replied, result.sendsWithoutDraft], [4, 2, 1]);
  assert.deepEqual(result.byChannel, [{key: "instagram_dm", sends: 3, replied: 2}, {key: "email", sends: 1, replied: 0}]);
  assert.deepEqual(result.byRecipientType, [{key: "organizer_account", sends: 3, replied: 2}, {key: "person", sends: 1, replied: 0}]);
  assert.deepEqual(result.byCopyFeature, [
    {slot: "observation", templateId: null, templateText: null, sends: 3, replied: 2},
    {slot: "capability", templateId: "tpl-forms", templateText: "Forms that sort applicants for you.", sends: 3, replied: 2},
    {slot: "reference", templateId: null, templateText: null, sends: 1, replied: 1},
    {slot: "cta", templateId: "tpl-cta", templateText: null, sends: 3, replied: 2},
  ]);
});

test("the report adds lifecycle and outreach and meets its contract", async () => {
  const timestamp = (iso: string) => ({toDate: () => new Date(iso)});
  const {deps} = fakeDeps(false, {salesActivities: [send("s1", "a", 22), activity("r1", "a", "reply", 23)]}, {
    "organizerGrowthFacts/a": {milestones: {listedAt: timestamp(at(1)), claimedAt: timestamp(at(5))}},
    "organizerGrowthFacts/b": {milestones: {}},
    "salesOutreachDrafts/draft-s1": draft("clause-cap", null),
    "salesIntelligenceClauses/clause-cap": {template: {templateId: "tpl-forms", revision: 1}},
    "salesSettings/outreachTemplates": {templates: [{templateId: "tpl-forms", kind: "capability", text: "Forms.", offer: null}]},
  });
  const report = await getSalesFunnel(deps, {uid: "employee", roles: ["admin"]}, {since});
  assert.deepEqual(report.lifecycle.filter((item) => item.hosts > 0),
    [{stage: "listed", hosts: 1}, {stage: "claimed", hosts: 1}]);
  assert.deepEqual([report.outreach.sends, report.outreach.replied], [1, 1]);
  assert.equal(report.outreach.byCopyFeature.find((item) => item.slot === "capability")?.templateText, "Forms.");
  const validate = contractValidator("AdminGetSalesFunnelReportResponse");
  assert.equal(validate(JSON.parse(JSON.stringify(report))), true, schemaErrorMessages(validate as never).join("; "));
});
