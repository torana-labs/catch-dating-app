import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {ghRead} from "../../../tool/lib/gh_read_retry.mjs";
import {WEBSITE_VALIDATION_TITLE} from "../../../tool/ci/ci_nightly.mjs";
import {APPROVAL_ENVIRONMENT, CI_WORKFLOW, ciValidationInputs, github, PREVIEW_WORKFLOW, planDecision, previewDispatch, releaseCandidates, previewOutcome, previewRunTitle, selectDispatchedRun, servedCommit, trainValidations,
  websiteChangedBetween} from "./releaseTrain.mjs";

const mainSha = "a".repeat(40);
const liveSha = "b".repeat(40);
const olderSha = "c".repeat(40);
const validated = (sha) => ({sha, validation: {validated: true, captureBinding: {sourceSha: sha}}});
const base = {event: "workflow_run", eventConclusion: "success", mainSha, candidate: validated(mainSha),
  lineage: {liveSha, alreadyLive: false}};

test("the train releases main's validated head when it is newer than live", () => {
  assert.deepEqual(planDecision(base), {release: true, validate: false, sourceSha: mainSha, liveSha, reason: "release"});
  assert.equal(planDecision({...base, event: "schedule", eventConclusion: ""}).release, true);
});

// 12 Nov 2026: merges all afternoon meant main's head never had finished CI,
// so the train released nothing although older commits had passed.
test("the train releases the newest validated commit when main's head has not finished CI", () => {
  for (const eventConclusion of ["success", "failure", "cancelled"]) {
    assert.deepEqual(planDecision({...base, eventConclusion, candidate: validated(olderSha)}),
      {release: true, validate: false, sourceSha: olderSha, liveSha, reason: "release_newest_validated"}, eventConclusion);
  }
  assert.throws(() => planDecision({...base, candidate: validated("main")}), /exact commit/u);
});

test("the train skips what it should not release", () => {
  for (const [label, change, reason] of [
    ["unsuccessful CI, nothing validated", {eventConclusion: "failure", candidate: null}, "ci_unsuccessful"],
    ["timed-out CI, nothing validated", {eventConclusion: "timed_out", candidate: null}, "ci_unsuccessful"],
    ["no website validation, website as live has it", {candidate: null, websiteChanged: false}, "website_unchanged_since_live"],
    ["validation without captures, website as live has it",
      {candidate: {sha: mainSha, validation: {validated: true, captureBinding: null}}, websiteChanged: false},
      "website_unchanged_since_live"],
    ["already live", {lineage: {liveSha: mainSha, alreadyLive: true}}, "already_live"],
    ["already live, unvalidated", {candidate: null, lineage: {liveSha: mainSha, alreadyLive: true}}, "already_live"],
  ]) {
    assert.deepEqual([planDecision({...base, ...change}).release, planDecision({...base, ...change}).reason],
      [false, reason], label);
  }
});

// 27 Dec 2026: two promotions updated the site but failed to record the release,
// so each later train picked that same commit and never reached main's head.
test("a commit the site already serves is never released again, and newer work still is", async () => {
  const unvalidated = {...base, candidate: null, websiteChanged: true};
  assert.equal(planDecision({...base, servedSha: mainSha}).reason, "already_served");
  assert.equal(planDecision({...unvalidated, servedSha: mainSha}).reason, "already_served");
  assert.equal(planDecision({...unvalidated, servedSha: olderSha}).reason, "validate_and_release");
  const sha = (digit) => digit.repeat(40);
  const commits = ["1", "2", "3", "4", "b"].map((digit) => ({sha: sha(digit)}));
  const runs = commits.map((commit) => ({head_sha: commit.sha, status: "completed", conclusion: "success", event: "push", head_branch: "main"}));
  assert.deepEqual(releaseCandidates({commits, liveSha, servedSha: sha("3"), runs}), [sha("1"), sha("2")],
    "neither the served commit nor one before it");
  assert.deepEqual(releaseCandidates({commits, liveSha, servedSha: null, runs}).length, 4);
  // After a rollback the site serves the recorded release, or one before it.
  assert.deepEqual(releaseCandidates({commits, liveSha, servedSha: liveSha, runs}).length, 4);

  const answer = (status, release) => async () => new Response("{}", {status, headers: release ? {"x-catch-release": release} : {}});
  assert.equal(await servedCommit(answer(200, olderSha)), olderSha);
  for (const unreadable of [answer(403, olderSha), answer(200, null), answer(200, "short"), async () => {throw new Error("offline");}]) {
    assert.equal(await servedCommit(unreadable), null);
  }
});

test("a pending main run a newer merge replaced leaves the decision to the evidence", () => {
  assert.equal(planDecision({...base, eventConclusion: "cancelled"}).release, true);
  assert.equal(planDecision({...base, eventConclusion: "cancelled", candidate: null, websiteChanged: false}).reason,
    "website_unchanged_since_live");
});

test("candidates are commits newer than live that a completed main run tested, newest first", () => {
  const sha = (digit) => digit.repeat(40);
  const commits = ["1", "2", "3", "4", "5", "b", "6"].map((digit) => ({sha: sha(digit)}));
  const run = (digit, overrides = {}) => ({head_sha: sha(digit), status: "completed", conclusion: "success",
    event: "push", head_branch: "main", ...overrides});
  const runs = [run("1", {status: "in_progress", conclusion: null}), run("2", {conclusion: "failure"}),
    run("3", {conclusion: "cancelled"}), run("4", {event: "workflow_dispatch"}), run("5"),
    run("6"), run("4", {head_branch: "feature"})];
  assert.deepEqual(releaseCandidates({commits, liveSha, runs}), [sha("2"), sha("4"), sha("5")],
    "running, replaced and pre-live commits never count");
  assert.deepEqual(releaseCandidates({commits, liveSha, runs, limit: 1}), [sha("2")]);
  assert.deepEqual(releaseCandidates({commits: [{sha: liveSha}], liveSha, runs}), []);
});

// 29-30 Oct 2026: #1018, #1019 and #1028 changed the website, then docs and
// tooling merges became main's head. Their CI ran no Marketing validation, so
// every train skipped and the website changes never reached approval.
test("a docs or tooling head on top of unreleased website changes is validated, then released", () => {
  for (const candidate of [null, {sha: mainSha, validation: {validated: false, captureProduced: false}},
    {sha: mainSha, validation: {validated: false, captureProduced: true}}]) {
    for (const event of ["workflow_run", "schedule", "workflow_dispatch"]) {
      assert.deepEqual(planDecision({...base, event, candidate, websiteChanged: true}),
        {release: true, validate: true, sourceSha: mainSha, liveSha, reason: "validate_and_release"},
        `${event} ${JSON.stringify(candidate)}`);
    }
  }
  // Once the dispatched full run validated the head, the next plan releases it outright.
  assert.equal(planDecision({...base, websiteChanged: true}).validate, false);
});

test("the train dispatches one validation per head, and a failed one stops it", () => {
  const unvalidated = {...base, candidate: null, websiteChanged: true};
  for (const status of ["queued", "in_progress", "waiting"]) {
    assert.equal(planDecision({...unvalidated, validationRuns: [{status}]}).reason, "website_validation_running", status);
  }
  for (const conclusion of ["failure", "cancelled", "timed_out", "success"]) {
    assert.deepEqual(planDecision({...unvalidated, validationRuns: [{status: "completed", conclusion}]}),
      {release: false, validate: false, sourceSha: null, liveSha: null, reason: "website_validation_failed"}, conclusion);
  }
  assert.equal(planDecision({...unvalidated, eventConclusion: "failure"}).reason, "ci_unsuccessful",
    "a failed CI stops the train before any validation");
});

test("an unvalidated head never releases without knowing whether the website changed", () => {
  assert.throws(() => planDecision({...base, candidate: null}), /must be known/u);
});

test("the website changed only when Nx selects its lane, and an unanswerable question counts as changed", () => {
  const lanes = (selected) => () => selected;
  assert.equal(websiteChangedBetween("a", "b", lanes(["docs", "tools"])), false);
  assert.equal(websiteChangedBetween("a", "b", lanes(["capture_freshness", "flutter"])), false);
  assert.equal(websiteChangedBetween("a", "b", lanes(["marketing", "tools"])), true);
  assert.equal(websiteChangedBetween("a", "b", () => {
    throw new Error("no graph");
  }), true);
});

test("the train follows only the run it dispatched", () => {
  const requestedAt = "2026-10-24T08:00:00.000Z";
  const run = (overrides) => ({event: "workflow_dispatch", head_branch: "main", head_sha: mainSha,
    triggering_actor: {login: "github-actions[bot]"}, created_at: "2026-10-24T08:00:10.000Z", ...overrides});
  assert.equal(selectDispatchedRun({runs: [], requestedAt, expectedSha: mainSha}), null);
  assert.equal(selectDispatchedRun({runs: [run({created_at: "2026-10-24T07:50:00.000Z"})], requestedAt}), null,
    "an older run is not ours");
  assert.equal(selectDispatchedRun({runs: [run({triggering_actor: {login: "someone"}})], requestedAt}), null,
    "a person's manual dispatch is not ours");
  const newest = run({id: 2, created_at: "2026-10-24T08:00:30.000Z"});
  assert.equal(selectDispatchedRun({runs: [run({id: 1}), newest], requestedAt, expectedSha: mainSha}), newest);
  assert.throws(() => selectDispatchedRun({runs: [run({head_sha: "c".repeat(40)})], requestedAt, expectedSha: mainSha}),
    /next train releases it/u);
  assert.ok(selectDispatchedRun({runs: [run({head_sha: "c".repeat(40)})], requestedAt}),
    "promotion follows its run wherever main is");
});

// 31 Oct to 1 Nov 2026: with the merge queue busy, main moved during every
// hour-long validation, and six trains in a row validated a head, then
// skipped the preview because only main's current head could be previewed.
test("the train previews the commit it validated, wherever main has moved since", () => {
  const validated = "c".repeat(40), newerMain = "d".repeat(40);
  assert.deepEqual(previewDispatch(validated), {workflow: PREVIEW_WORKFLOW, inputs: {source_sha: validated},
    expectedTitle: `Next Website Preview of ${validated}`});
  for (const invalid of [undefined, "", "main", "c".repeat(39)]) {
    assert.throws(() => previewDispatch(invalid), /exact commit/u, String(invalid));
  }
  // The preview run itself starts on main's newer head and names its source.
  const requestedAt = "2026-11-01T02:00:00.000Z";
  const run = (overrides) => ({event: "workflow_dispatch", head_branch: "main", head_sha: newerMain,
    display_title: previewRunTitle(validated), triggering_actor: {login: "github-actions[bot]"},
    created_at: "2026-11-01T02:00:10.000Z", ...overrides});
  const {expectedTitle} = previewDispatch(validated);
  assert.equal(selectDispatchedRun({runs: [run({id: 1})], requestedAt, expectedTitle}).id, 1);
  assert.throws(() => selectDispatchedRun({runs: [run({display_title: previewRunTitle(newerMain)})], requestedAt, expectedTitle}),
    /not this train's/u);
  // The preview workflow titles each run the way the train looks for it.
  const workflow = fs.readFileSync(new URL("../../../.github/workflows/website-next-preview.yml", import.meta.url), "utf8");
  assert.equal(previewRunTitle("${{ inputs.source_sha || github.sha }}"),
    workflow.match(/^run-name: (.+)$/mu)?.[1], "the preview's run-name and the train's expected title agree");
  assert.match(workflow, /workflow_dispatch:\n {4}inputs:\n {6}source_sha:\n/u);
});

test("the CI workflow declares every input the train's validation dispatch sends", () => {
  // CI went nightly-only for the redesign sprint and lost its dispatch inputs,
  // so every validation dispatch failed with HTTP 422 "Unexpected inputs
  // provided" (run 42944434174) and the train never released.
  const workflow = fs.readFileSync(new URL(`../../../.github/workflows/${CI_WORKFLOW}`, import.meta.url), "utf8");
  const on = workflow.split(/^on:\n/mu)[1]?.split(/^\S/mu)[0] ?? "";
  const dispatch = on.split(/^ {2}workflow_dispatch:\n/mu)[1]?.split(/^ {2}\S/mu)[0];
  assert.ok(dispatch !== undefined, "ci.yml can be dispatched");
  const declared = new Map([...dispatch.matchAll(/^ {6}([a-z_]+):\n((?: {8}.+\n)*)/gmu)].map(([, name, body]) => [name, body]));
  const inputs = ciValidationInputs();
  assert.deepEqual(inputs, {website: "true"});
  for (const name of Object.keys(inputs)) {
    assert.ok(declared.has(name), `ci.yml declares the ${name} input the train sends`);
  }
  assert.match(declared.get("website"), /^ {8}type: boolean$/mu);
  // It runs only the website and capture lanes, on a Mac when the captures are stale.
  assert.match(workflow, /lanes_flag=\(--only "marketing,capture_freshness"\)/u);
  assert.match(workflow, /allow_render: \$\{\{ github\.event_name == 'workflow_dispatch' && \(inputs\.website \|\| inputs\.mac\) && !inputs\.nightly \}\}/u);
  assert.match(workflow, new RegExp(`inputs\\.website && '${WEBSITE_VALIDATION_TITLE}'`, "u"));
  // A base dispatch plans live..head as a main push does; a full dispatch still runs everything.
  assert.match(workflow, /DISPATCH_BASE_SHA: \$\{\{ inputs\.base_sha \}\}/u);
  assert.match(workflow, /event_mode="main"\n\s+base_sha="\$DISPATCH_BASE_SHA"\n\s+window_flag=\(--commit-window\)/u);
  assert.match(workflow, /REQUEST_FULL: \$\{\{ inputs\.nightly \|\| inputs\.full \}\}/u);
  // PRs, main pushes and the merge queue run CI; the train follows main's runs.
  for (const event of ["pull_request", "push", "merge_group"]) assert.match(on, new RegExp(`^ {2}${event}:`, "mu"));
});

test("only the train's own validation of a commit counts as one it dispatched", () => {
  const sha = "c".repeat(40);
  const own = {head_sha: sha, triggering_actor: {login: "github-actions[bot]"}, display_title: WEBSITE_VALIDATION_TITLE};
  const others = [{...own, display_title: "CI nightly"}, {...own, head_sha: "d".repeat(40)},
    {...own, triggering_actor: {login: "someone"}}];
  assert.deepEqual(trainValidations([own, ...others], sha), [own]);
});

test("the train workflow gates production on the protected environment and never cancels a pending approval", () => {
  const workflow = fs.readFileSync(new URL("../../../.github/workflows/website-release.yml", import.meta.url), "utf8");
  // The train follows main's completed CI, with an hourly catch-up.
  assert.match(workflow, /workflow_run:\n {4}workflows: \[CI\]\n {4}types: \[completed\]\n {4}branches: \[main\]/u);
  assert.match(workflow, /schedule:\n {4}- cron: "23 \* \* \* \*"/u);
  assert.match(workflow, /concurrency:\n {2}group: website-release\n {2}cancel-in-progress: false/u);
  const job = (name) => workflow.split(`\n  ${name}:\n`)[1].split(/\n {2}[a-z]+:\n/u)[0];
  const approve = job("approve");
  assert.match(approve, new RegExp(`environment:\\n {6}name: ${APPROVAL_ENVIRONMENT}\\n`, "u"));
  assert.match(approve, /permissions: \{\}/u);
  assert.doesNotMatch(approve, /uses:|secrets\.|id-token/u, "the approval job holds no token or credential");
  assert.match(job("promote"), /needs: \[plan, preview, approve\]/u);
  for (const name of ["plan", "validate", "preview", "promote"]) {
    assert.doesNotMatch(job(name), /id-token: write|environment:/u, `${name} never touches production credentials`);
  }
  // Main's push, nightly and dispatched CI may start a train; pull request and merge queue CI never do.
  assert.match(job("plan"), /contains\(fromJSON\('\["push", "schedule", "workflow_dispatch"\]'\), github\.event\.workflow_run\.event\)/u);
  assert.match(job("plan"), /fetch-depth: 0/u, "the planner compares live with main's head");
  assert.match(job("validate"), /if: \$\{\{ needs\.plan\.outputs\.validate == 'true' \}\}/u);
  assert.match(job("validate"), /permissions:\n {6}actions: write\n {6}contents: read\n/u);
  // A failed validation never reaches the preview or approval; one main moved
  // past does, because the preview builds the validated commit.
  assert.match(job("preview"), /needs: \[plan, validate\]/u);
  assert.match(job("preview"), /\(needs\.validate\.result == 'skipped' \|\| needs\.validate\.result == 'success'\) \}\}/u);
  assert.doesNotMatch(workflow, /outputs\.current/u, "whether main moved during validation no longer gates the preview");
  assert.match(job("preview"), /SOURCE_SHA: \$\{\{ needs\.plan\.outputs\.source_sha \}\}/u);
  assert.match(job("approve"), /needs: \[plan, preview\]/u);
  // A job with no condition of its own inherits success() over all its
  // ancestors, so a skipped validate skipped the gate and the promotion and
  // the train passed having released nothing (run 41092948800). Every job
  // after a conditional one states its own condition on what it needs.
  // A deferred preview (the project was not serving) is a success that
  // published nothing, so the gate and the promotion both skip it.
  assert.match(job("approve"), /\n {4}if: \$\{\{ !cancelled\(\) && needs\.preview\.result == 'success' && needs\.preview\.outputs\.deferred != 'true' \}\}\n/u);
  assert.match(job("promote"), /needs\.preview\.outputs\.deferred != 'true'/u);
  assert.match(job("preview"), /deferred: \$\{\{ steps\.preview\.outputs\.deferred \}\}/u);
  assert.match(job("promote"), /\n {4}if: \$\{\{ !cancelled\(\) && needs\.preview\.result == 'success' && needs\.approve\.result == 'success' && needs\.preview\.outputs\.deferred != 'true' \}\}\n/u);
  for (const name of ["validate", "preview", "approve", "promote"]) {
    assert.match(job(name), /\n {4}if: \$\{\{ /u, `${name} needs a condition of its own`);
  }
});

test("a preview run's artifact is either a channel or a deferral marker, and the marker wins", (t) => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "catch-preview-outcome-"));
  t.after(() => fs.rmSync(directory, {recursive: true, force: true}));
  fs.writeFileSync(path.join(directory, "channel.json"), JSON.stringify({url: "https://catch-dating-app-64e51--next-candidate-abc123.web.app"}));
  assert.deepEqual(previewOutcome(directory), {deferred: false, url: "https://catch-dating-app-64e51--next-candidate-abc123.web.app"});
  fs.writeFileSync(path.join(directory, "deferred.json"), JSON.stringify({deferred: true, reason: "billing", detail: "requires billing to be enabled"}));
  assert.deepEqual(previewOutcome(directory), {deferred: true, reason: "billing", detail: "requires billing to be enabled"});
  fs.rmSync(path.join(directory, "channel.json"));
  assert.deepEqual(previewOutcome(directory), {deferred: true, reason: "billing", detail: "requires billing to be enabled"});
  fs.writeFileSync(path.join(directory, "deferred.json"), JSON.stringify({deferred: false}));
  assert.throws(() => previewOutcome(directory), /says deferred/u);
});

test("the preview workflow defers the push and the channel when the project is not serving", () => {
  const workflow = fs.readFileSync(new URL("../../../.github/workflows/website-next-preview.yml", import.meta.url), "utf8");
  const probe = workflow.indexOf("id: platform");
  const push = workflow.indexOf("Push the tested image and deploy a bounded preview runtime");
  assert.ok(probe >= 0 && probe < push, "the probe runs before anything is pushed");
  assert.match(workflow, /check_platform_availability\.mjs --project catch-dating-app-64e51\n\s+--callable adminListEventDirectory --gcloud-probe --deferred-marker build\/next-preview\/deferred\.json/u);
  for (const name of ["Push the tested image and deploy a bounded preview runtime", "Publish only the expiring Hosting preview channel",
    "Verify the actual Hosting channel and public request path"]) {
    const at = workflow.indexOf(`name: ${name}`);
    const step = workflow.slice(at, workflow.indexOf("\n      - ", at));
    assert.match(step, /if: \$\{\{ steps\.platform\.outputs\.available != 'false' \}\}/u, name);
  }
  assert.match(workflow, /build\/next-preview\/deferred\.json\n\s+if-no-files-found: warn/u, "the marker travels with the serving artifact");
});


// 22 Dec 2026: one HTTP 503 while polling a dispatched promotion failed
// Website Release run 51102513972. Polls retry; the dispatch itself does not.
test("the train's GitHub reads retry a transient 503 and still fail once the retries run out", () => {
  const outage = {status: 1, stdout: "", stderr: "gh: No server is currently available to service your request. (HTTP 503)\n"};
  const answers = (results) => {
    const calls = [];
    const read = (args, options) => ghRead(args, {...options, onRetry: () => {}, sleep: () => {},
      spawn: (name, spawnArgs) => { calls.push(spawnArgs); return results[Math.min(calls.length, results.length) - 1]; }});
    return {calls, read};
  };
  const recovered = answers([outage, outage, {status: 0, stdout: '{"status": "completed"}', stderr: ""}]);
  assert.deepEqual(github("repos/owner/repo/actions/runs/1", {read: recovered.read}), {status: "completed"});
  assert.equal(recovered.calls.length, 3);
  const down = answers([outage]);
  assert.throws(() => github("repos/owner/repo/actions/runs/1", {read: down.read}), /HTTP 503/u);
  assert.equal(down.calls.length, 4);
  const source = fs.readFileSync(new URL("./releaseTrain.mjs", import.meta.url), "utf8");
  assert.match(source, /command\("gh", \["workflow", "run"/u, "the dispatch runs once, through the plain command");
});
