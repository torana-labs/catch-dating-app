import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import vm from "node:vm";
import worker, {DISPATCHES, REF, dispatchDue, dispatchRequest, due, parseCron, triggerMinutes} from "./src/index.mjs";
import {scheduledTitle} from "../../tool/ci/scheduled_dispatch_gate.mjs";

const workflow = (name) => fs.readFileSync(new URL(`../../.github/workflows/${name}`, import.meta.url), "utf8");
const wrangler = fs.readFileSync(new URL("./wrangler.toml", import.meta.url), "utf8");
const at = (iso) => Date.parse(iso);
const entry = (name) => DISPATCHES.find((item) => item.workflow === name);
const repository = "example-org/example-repo";

/** The single Cron Trigger in wrangler.toml. */
function trigger() {
  const crons = wrangler.match(/^crons = \[([^\]]*)\]$/mu)?.[1];
  assert.ok(crons, "wrangler.toml has no [triggers] crons");
  const list = [...crons.matchAll(/"([^"]+)"/gu)].map((match) => match[1]);
  assert.equal(list.length, 1, "one Cron Trigger: the free plan allows five per account");
  return list[0];
}

test("each cron is the workflow's own schedule, so the dispatch stands in for that scheduled run", () => {
  for (const item of DISPATCHES) {
    const crons = [...workflow(item.workflow).matchAll(/- cron:\s*['"]([^'"]+)['"]/gu)].map((match) => match[1]);
    assert.deepEqual(crons, [item.cron], item.workflow);
  }
  // The time-sensitive ones named in #2651 are all here.
  for (const name of ["backend-deploy.yml", "mobile-beta.yml", "data-validation.yml", "ci-nightly.yml"]) {
    assert.ok(entry(name), name);
  }
  assert.equal(new Set(DISPATCHES.map((item) => item.workflow)).size, DISPATCHES.length);
});

test("each workflow takes a dispatch and every input the Worker sends", () => {
  for (const item of DISPATCHES) {
    const source = workflow(item.workflow);
    assert.match(source, /^ {2}workflow_dispatch:/mu, item.workflow);
    for (const name of Object.keys(item.inputs)) {
      assert.match(source, new RegExp(`^ {6}${name}:`, "mu"), `${item.workflow} has input ${name}`);
    }
    for (const value of Object.values(item.inputs)) assert.equal(typeof value, "string", item.workflow);
  }
});

test("a `scheduled` dispatch is titled as the on-time run, which the fallback schedule's gate looks for", () => {
  const titled = DISPATCHES.filter((item) => ["backend-deploy.yml", "mobile-beta.yml", "data-validation.yml"]
    .includes(item.workflow));
  assert.equal(titled.length, 3);
  for (const item of titled) {
    const source = workflow(item.workflow);
    const name = source.match(/^name: (.+)$/mu)[1];
    const expression = source.match(/^run-name: \$\{\{ (.+) \}\}$/mu)?.[1];
    assert.ok(expression, `${item.workflow} has a run-name`);
    const runName = (inputs) => vm.runInNewContext(expression, {inputs});
    assert.equal(item.inputs.scheduled, "true", item.workflow);
    assert.equal(runName({scheduled: true}), scheduledTitle(name), item.workflow);
    // The scheduled run itself and any other dispatch keep the workflow's name.
    assert.equal(runName({}), name, item.workflow);
    assert.equal(runName({scheduled: false}), name, item.workflow);
    assert.ok(source.includes(`--workflow ${item.workflow} --title "${scheduledTitle(name)}"`), item.workflow);
  }
});

test("Data Validation is dispatched with the values its scheduled run falls back to", () => {
  const source = workflow("data-validation.yml");
  const {environment, max_docs: maxDocs, fail_on_warning: failOnWarning} = entry("data-validation.yml").inputs;
  assert.match(source, new RegExp(`github\\.event\\.inputs\\.environment \\|\\| '${environment}'`, "u"));
  assert.match(source, new RegExp(`github\\.event\\.inputs\\.max_docs \\|\\| '${maxDocs}'`, "u"));
  assert.match(source, new RegExp(`github\\.event\\.inputs\\.fail_on_warning \\|\\| ${failOnWarning}\\b`, "u"));
});

test("the watchdog is dispatched to act, not as a dry run; the nightly trigger takes no inputs", () => {
  assert.deepEqual(entry("cron-watchdog.yml").inputs, {dry_run: "false"});
  assert.deepEqual(entry("ci-nightly.yml").inputs, {});
  // Its gate, not the Worker, decides whether the day's nightly is dispatched.
  assert.match(workflow("ci-nightly.yml"), /run: gh workflow run ci\.yml --repo "\$REPOSITORY" --ref main -f nightly=true/u);
});

test("the one Cron Trigger fires at exactly the minutes the entries need", () => {
  const minutes = triggerMinutes(trigger());
  assert.deepEqual(minutes, [...new Set(DISPATCHES.map((item) => parseCron(item.cron).minute))].sort((a, b) => a - b));
});

test("over a UTC day of trigger wakes, each daily entry is dispatched once and the watchdog hourly", () => {
  const counts = new Map();
  const minutes = triggerMinutes(trigger());
  for (let hour = 0; hour < 24; hour += 1) {
    for (const minute of minutes) {
      for (const item of due(Date.UTC(2026, 11, 14, hour, minute))) counts.set(item.workflow, (counts.get(item.workflow) ?? 0) + 1);
    }
  }
  for (const item of DISPATCHES) assert.equal(counts.get(item.workflow), parseCron(item.cron).hour === null ? 24 : 1, item.workflow);
});

test("due: each wake picks the entries for its UTC minute and hour", () => {
  const names = (iso) => due(at(iso)).map((item) => item.workflow);
  assert.deepEqual(names("2026-12-14T20:13:00Z"), ["data-validation.yml"]);
  assert.deepEqual(names("2026-12-14T21:13:00Z"), ["backend-deploy.yml"]);
  assert.deepEqual(names("2026-12-14T21:37:00Z"), ["mobile-beta.yml"]);
  assert.deepEqual(names("2026-12-15T02:23:00Z"), ["ci-nightly.yml"]);
  assert.deepEqual(names("2026-12-15T03:41:00Z"), ["test-read-map.yml"]);
  assert.deepEqual(names("2026-12-15T04:23:00Z"), ["app-check-watch.yml"]);
  assert.deepEqual(names("2026-12-15T04:41:00Z"), ["booking-check.yml"]);
  assert.deepEqual(names("2026-12-15T05:17:00Z"), ["proof-reuse-daily.yml"]);
  assert.deepEqual(names("2026-12-15T05:47:00Z"), ["cron-watchdog.yml"]);
  // The trigger's other minutes in other hours dispatch nothing.
  for (const iso of ["2026-12-14T20:37:00Z", "2026-12-14T21:23:00Z", "2026-12-15T13:13:00Z", "2026-12-15T02:24:00Z"]) {
    assert.deepEqual(names(iso), [], iso);
  }
});

test("parseCron and triggerMinutes accept only what the Worker can match", () => {
  assert.deepEqual(parseCron("13 21 * * *"), {minute: 13, hour: 21});
  assert.deepEqual(parseCron("47 * * * *"), {minute: 47, hour: null});
  for (const cron of ["13 21 * * 1", "*/5 * * * *", "60 1 * * *", "1 24 * * *", "", undefined]) {
    assert.throws(() => parseCron(cron), /cron/u, String(cron));
  }
  assert.deepEqual(triggerMinutes("13,47 * * * *"), [13, 47]);
  assert.throws(() => triggerMinutes("13 21 * * *"), /trigger/u);
});

test("dispatchRequest builds the workflow-dispatch call on main with the entry's inputs", () => {
  const {url, init} = dispatchRequest({repository, token: "test-token", entry: entry("backend-deploy.yml")});
  assert.equal(url, "https://api.github.com/repos/example-org/example-repo/actions/workflows/backend-deploy.yml/dispatches");
  assert.equal(init.method, "POST");
  assert.equal(init.headers.Authorization, "Bearer test-token");
  assert.equal(init.headers.Accept, "application/vnd.github+json");
  assert.equal(init.headers["X-GitHub-Api-Version"], "2022-11-28");
  assert.ok(init.headers["User-Agent"]);
  assert.deepEqual(JSON.parse(init.body), {ref: REF, inputs: {scheduled: "true"}});
  assert.equal(REF, "main");
  assert.throws(() => dispatchRequest({repository, token: "", entry: entry("backend-deploy.yml")}), /GITHUB_DISPATCH_TOKEN/u);
  assert.throws(() => dispatchRequest({repository: "no-slash", token: "t", entry: entry("backend-deploy.yml")}), /owner\/name/u);
});

test("dispatchDue calls GitHub once per due entry, never retries, and records each failure", async () => {
  const dispatches = [
    {workflow: "a.yml", cron: "13 21 * * *", inputs: {}},
    {workflow: "b.yml", cron: "13 21 * * *", inputs: {x: "1"}},
    {workflow: "c.yml", cron: "13 21 * * *", inputs: {}},
    {workflow: "later.yml", cron: "37 21 * * *", inputs: {}},
  ];
  const calls = [];
  const fetchImpl = async (url, init) => {
    calls.push({url, body: JSON.parse(init.body)});
    if (url.includes("/a.yml/")) return new Response(null, {status: 204});
    if (url.includes("/b.yml/")) return new Response('{"message":"Unexpected inputs provided"}', {status: 422});
    throw new Error("network down");
  };
  const results = await dispatchDue({scheduledTime: at("2026-12-14T21:13:00Z"), repository, token: "t", fetchImpl, dispatches});
  assert.deepEqual(calls.map((call) => call.url.split("/").at(-2)), ["a.yml", "b.yml", "c.yml"]);
  assert.deepEqual(calls[1].body, {ref: "main", inputs: {x: "1"}});
  assert.deepEqual(results.map(({workflow, ok, status}) => ({workflow, ok, status})), [
    {workflow: "a.yml", ok: true, status: 204},
    {workflow: "b.yml", ok: false, status: 422},
    {workflow: "c.yml", ok: false, status: null},
  ]);
  assert.match(results[1].detail, /Unexpected inputs/u);
  assert.equal(results[2].detail, "network down");
  // Without the token nothing is sent, and the wake reports it.
  calls.length = 0;
  const missing = await dispatchDue({scheduledTime: at("2026-12-14T21:13:00Z"), repository, token: undefined, fetchImpl, dispatches});
  assert.equal(calls.length, 0);
  assert.ok(missing.every((result) => !result.ok && /GITHUB_DISPATCH_TOKEN/u.test(result.detail)));
});

test("the scheduled handler dispatches with the Worker's env and fails the invocation on any failure", async (t) => {
  const original = globalThis.fetch;
  t.after(() => { globalThis.fetch = original; });
  t.mock.method(console, "log", () => {});
  const seen = [];
  globalThis.fetch = async (url, init) => {
    seen.push({url, auth: init.headers.Authorization});
    return new Response(null, {status: 204});
  };
  const env = {GITHUB_REPOSITORY: repository, GITHUB_DISPATCH_TOKEN: "test-token"};
  await worker.scheduled({scheduledTime: at("2026-12-14T21:13:00Z"), cron: trigger()}, env);
  assert.deepEqual(seen, [{url: `https://api.github.com/repos/${repository}/actions/workflows/backend-deploy.yml/dispatches`,
    auth: "Bearer test-token"}]);
  // A wake with nothing due sends nothing and succeeds.
  await worker.scheduled({scheduledTime: at("2026-12-14T21:23:00Z")}, env);
  assert.equal(seen.length, 1);
  globalThis.fetch = async () => new Response("Bad credentials", {status: 401});
  await assert.rejects(worker.scheduled({scheduledTime: at("2026-12-14T21:37:00Z")}, env), /mobile-beta\.yml/u);
});

test("wrangler.toml exposes no URL, holds no secret and names this repository", () => {
  assert.match(wrangler, /^main = "src\/index\.mjs"$/mu);
  assert.match(wrangler, /^workers_dev = false$/mu);
  assert.match(wrangler, /^preview_urls = false$/mu);
  assert.match(wrangler, /^GITHUB_REPOSITORY = "[\w.-]+\/[\w.-]+"$/mu);
  assert.doesNotMatch(wrangler, /GITHUB_DISPATCH_TOKEN\s*=/u);
  assert.doesNotMatch(wrangler, /^\[?routes?\b/mu);
});
