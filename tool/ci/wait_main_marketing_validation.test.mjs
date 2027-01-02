import assert from "node:assert/strict";
import test from "node:test";
import fs from "node:fs";
import {ghRead} from "../lib/gh_read_retry.mjs";
import {githubRequest, inspectMarketingValidation, isMainCiSource, selectCaptureBinding, selectSameSourceRun, UNIT_TESTS_JOB, waitMainMarketingValidation} from "./wait_main_marketing_validation.mjs";
const repository = "owner/repo", sourceSha = "a".repeat(40);
const canonical = {id: 7, path: ".github/workflows/ci.yml"};
const run = {id: 10, run_number: 9, run_attempt: 2, workflow_id: 7,
  name: "CI", path: canonical.path, event: "push", head_branch: "main", head_sha: sourceSha,
  repository: {id: 1, full_name: repository}, head_repository: {id: 1, full_name: repository},
  status: "in_progress", conclusion: null, run_started_at: "2026-10-17T01:00:00Z"};
const job = (id, name, conclusion = "success") => ({id, name, conclusion,
  run_id: run.id, run_attempt: run.run_attempt, head_sha: sourceSha, status: "completed", started_at: "2026-10-17T01:01:00Z", completed_at: "2026-10-17T01:02:00Z"});
const jobs = [job(20, "marketing / Validate marketing website"),
  job(21, "capture-freshness / Render and validate canonical iPhone captures")];

const artifact = {id: 40, expired: false, created_at: "2026-10-17T01:01:30Z", name: `canonical-marketing-${sourceSha}-${run.id}-${run.run_attempt}`,
  digest: `sha256:${"d".repeat(64)}`, workflow_run: {id: run.id, repository_id: 1, head_repository_id: 1, head_sha: sourceSha}};

const queueBranch = `gh-readonly-queue/main/pr-841-${"b".repeat(40)}`;
const queueRun = {...run, id: 11, run_number: 10, run_attempt: 1, event: "merge_group", head_branch: queueBranch,
  status: "completed", conclusion: "success"};
const queueJob = (id, name, conclusion = "success") => ({...job(id, name, conclusion), run_id: queueRun.id,
  run_attempt: queueRun.run_attempt});
const queueJobs = [queueJob(30, jobs[0].name), queueJob(31, jobs[1].name)];
const queueArtifact = {...artifact, id: 41, name: `canonical-marketing-${sourceSha}-${queueRun.id}-${queueRun.run_attempt}`,
  workflow_run: {...artifact.workflow_run, id: queueRun.id}};

// A nightly or dispatched full CI run of main itself.
const fullRun = {...run, id: 12, run_number: 11, run_attempt: 1, event: "workflow_dispatch",
  status: "completed", conclusion: "success"};
const fullJob = (id, name, conclusion = "success") => ({...job(id, name, conclusion), run_id: fullRun.id,
  run_attempt: fullRun.run_attempt});
const fullJobs = [fullJob(50, jobs[0].name), fullJob(51, jobs[1].name)];
const fullArtifact = {...artifact, id: 42, name: `canonical-marketing-${sourceSha}-${fullRun.id}-${fullRun.run_attempt}`,
  workflow_run: {...artifact.workflow_run, id: fullRun.id}};

// Push, merge-queue and full-run listings are answered separately; `listings`
// and `queueListings` step through successive answers for one event.
function fixture({artifacts = [artifact], runs = [run], results = jobs, canonicalResult = canonical, listings, sleep,
  queueRuns = [], queueResults = queueJobs, queueArtifacts = [queueArtifact], queueListings,
  fullRuns = [], fullResults = fullJobs, fullArtifacts = [fullArtifact]} = {}) {
  const step = (answers, fallback) => {
    let index = 0;
    return () => answers ? answers[Math.min(index++, answers.length - 1)] : fallback;
  };
  const pushListing = step(listings, runs), queueListing = step(queueListings, queueRuns);
  const all = () => [...runs, ...queueRuns, ...fullRuns, ...(listings ?? []).flat(), ...(queueListings ?? []).flat()];
  const byRun = (id, own, queued, full) => id === queueRun.id ? queued : id === fullRun.id ? full : own;
  return {repository, sourceSha, onWait: () => {}, maxWaitMs: 1,
    now: (() => {let time = 0; return () => time++;})(), sleep: sleep ?? (async () => {}),
    request: async (endpoint, options) => {
      if (endpoint.endsWith("workflows/ci.yml")) return canonicalResult;
      const id = Number(endpoint.match(/\/runs\/(\d+)\//u)?.[1]);
      if (/\/attempts\/\d+$/u.test(endpoint)) return all().find(candidate => candidate.id === id);
      if (endpoint.includes("/artifacts?")) {
        assert.equal(options.paginate, true); return [{artifacts: byRun(id, artifacts, queueArtifacts, fullArtifacts)}];
      }
      if (endpoint.includes("/jobs?")) { assert.equal(options.paginate, true); return [{jobs: byRun(id, results, queueResults, fullResults)}]; }
      assert.ok(endpoint.includes(`head_sha=${sourceSha}`));
      if (endpoint.includes("event=merge_group")) return {workflow_runs: queueListing()};
      if (endpoint.includes("event=push")) return {workflow_runs: pushListing()};
      assert.match(endpoint, /branch=main&event=(workflow_dispatch|schedule)&/u);
      return {workflow_runs: fullRuns};
    }};
}

test("same-source Marketing and capture jobs are reused before unrelated CI finishes", async () => {
  const result = await waitMainMarketingValidation(fixture());
  assert.equal(result.validated, true);
  assert.deepEqual(result.jobIds, [20, 21]);
  assert.equal(result.captureBinding.artifactId, "40");
  assert.equal(result.captureBinding.artifactDigest, artifact.digest);
  assert.equal(result.sourceCiRunAttempt, 2); assert.equal(result.sourceSha, sourceSha);
});

test("an explicitly skipped Marketing lane requests standalone validation, never reuse", async () => {
  const result = await waitMainMarketingValidation(fixture({results: [job(22, "marketing", "skipped"), job(23, "capture-freshness", "skipped")]}));
  assert.equal(result.validated, false); assert.deepEqual(result.jobIds, []);
});

for (const conclusion of ["failure", "cancelled", "timed_out", "neutral", "skipped"]) {
  for (const index of [0, 1]) test(`${jobs[index].name}=${conclusion} cannot authorize packaging`, async () => {
    const bad = structuredClone(jobs); bad[index].conclusion = conclusion;
    // A cancelled job in an unfinished run is a cancellation in progress: the
    // lookup keeps waiting rather than failing, and authorizes nothing.
    await assert.rejects(() => waitMainMarketingValidation(fixture({results: bad})),
      conclusion === "cancelled" ? /Timed out/ : /did not succeed|did not execute successfully/);
  });
}

test("a run whose jobs a newer merge cancelled is read once the run itself completes", async () => {
  const results = [job(20, jobs[0].name, "cancelled"), jobs[1]];
  const waits = [];
  const result = await waitMainMarketingValidation({...fixture({results, listings: [[run], [cancelledRun]]}),
    maxWaitMs: 50, onWait: message => waits.push(message)});
  assert.equal(waits.length, 1, "it waited for the cancellation instead of failing");
  // Marketing never ran to completion, so this source has no evidence to release on.
  assert.deepEqual([result.validated, result.reason], [false, "source-ci-cancelled-before-evidence"]);
});

const cancelledRun = {...run, status: "completed", conclusion: "cancelled"};

test("a newer merge cancelling CI after its jobs succeeded keeps their exact evidence", async () => {
  const result = await waitMainMarketingValidation(fixture({runs: [cancelledRun]}));
  assert.equal(result.validated, true);
  assert.equal(result.captureBinding.artifactId, "40");
  assert.equal(result.authority, "same-source-marketing-and-capture-jobs");
});

const withUnitTests = (conclusion, overrides = {}) => [...jobs, {...job(22, UNIT_TESTS_JOB, conclusion), ...overrides}];

test("website validation counts only once its unit tests passed too", async () => {
  assert.equal((await waitMainMarketingValidation(fixture({results: withUnitTests("success")}))).validated, true);
  await assert.rejects(() => waitMainMarketingValidation(fixture({results: withUnitTests("failure")})), /did not succeed/);
  await assert.rejects(() => waitMainMarketingValidation(fixture({results: withUnitTests("skipped")})), /Timed out/);
  await assert.rejects(() => waitMainMarketingValidation(fixture({
    results: withUnitTests(null, {status: "in_progress", completed_at: null})})), /Timed out/);
});

test("unit tests that a newer merge cancelled are not mistaken for a source that never had the job", async () => {
  const result = await waitMainMarketingValidation(fixture({runs: [cancelledRun], results: withUnitTests("cancelled")}));
  assert.deepEqual([result.validated, result.reason], [false, "source-ci-cancelled-before-evidence"]);
});

test("the unit test job a release requires is the one the website lane runs", () => {
  const lane = fs.readFileSync(new URL("../../.github/workflows/react-surface-validation.yml", import.meta.url), "utf8");
  const unitTests = lane.split("\n  unit-tests:\n")[1].split(/\n  [a-z][a-z-]*:\n/u)[0];
  assert.equal(`marketing / ${unitTests.match(/^    name: (.+)$/mu)[1]}`, UNIT_TESTS_JOB);
  assert.match(unitTests, /^    if: \$\{\{ inputs\.surface == 'marketing' \}\}$/mu);
  assert.match(unitTests, /run: npm --workspace catch-marketing run test:unit:coverage\n/u);
  assert.match(unitTests, /run: npm run web:ui:test && npm run web:ui:typecheck && npm run web:data:test/u);
  assert.doesNotMatch(unitTests, /continue-on-error/u);
});

test("CI cancelled before its capture job finished hands validation to the standalone path", async () => {
  for (const results of [
    [jobs[0], job(21, jobs[1].name, "cancelled")],
    [job(20, jobs[0].name, "cancelled"), job(21, jobs[1].name, "cancelled")],
  ]) {
    const result = await waitMainMarketingValidation(fixture({runs: [cancelledRun], results}));
    assert.deepEqual([result.validated, result.captureProduced, result.captureBinding], [false, false, undefined]);
    assert.equal(result.reason, "source-ci-cancelled-before-evidence");
  }
});

test("a cancelled run cannot reuse captures created outside its capture job", async () => {
  const late = {...artifact, created_at: "2026-10-17T01:05:00Z"};
  await assert.rejects(() => waitMainMarketingValidation(fixture({runs: [cancelledRun], artifacts: [late]})),
    /cancelled before its capture job succeeded/);
});

test("CI that failed for any other reason still blocks packaging", async () => {
  await assert.rejects(() => waitMainMarketingValidation(fixture({runs: [{...run, status: "completed", conclusion: "failure"}]})),
    /ended failure/);
});

test("missing jobs and a completed run without evidence fail closed", async () => {
  await assert.rejects(() => waitMainMarketingValidation(fixture({results: []})), /Timed out/);
  await assert.rejects(() => waitMainMarketingValidation(fixture({runs: [{...run, status: "completed", conclusion: "success"}], results: [jobs[0]]})), /no usable Marketing/);
});

for (const [field, value] of [["run_attempt", 1], ["run_id", 99], ["head_sha", "b".repeat(40)], ["id", 0]]) {
  test(`job ${field} mismatch cannot reuse another execution`, () => {
    const wrong = structuredClone(jobs); wrong[0][field] = value;
    assert.throws(() => inspectMarketingValidation({run, jobs: wrong, sourceSha}), /Wrong source or attempt/);
  });
}

for (const [field, value] of [["workflow_id", 8], ["path", ".github/workflows/other.yml"], ["name", "Other"], ["run_attempt", 0], ["repository", {id: 1, full_name: "foreign/repo"}], ["head_repository", {id: 2, full_name: repository}]]) {
  test(`run ${field} mismatch cannot reuse foreign validation`, () => {
    assert.throws(() => selectSameSourceRun({runs: [{...run, [field]: value}], canonical, repository, sourceSha}), /invalid workflow, repository, or attempt/);
  });
}

for (const change of [{head_sha: "b".repeat(40)}, {event: "pull_request"}, {head_branch: "feature"}]) {
  test(`unrelated run ${JSON.stringify(change)} is never reused`, async () => {
    await assert.rejects(() => waitMainMarketingValidation(fixture({runs: [{...run, ...change}]})), /Timed out/);
  });
}

test("a newer merge cancelling CI during the final identity recheck keeps succeeded evidence", async () => {
  const result = await waitMainMarketingValidation(fixture({listings: [[run], [cancelledRun]]}));
  assert.equal(result.validated, true);
});

test("failure during the final identity recheck revokes reuse", async () => {
  await assert.rejects(() => waitMainMarketingValidation(fixture({listings: [[run], [{...run, status: "completed", conclusion: "failure"}]]})), /failed during inspection/);
});

test("a newer attempt cannot reuse successful jobs from the previous attempt", async () => {
  await assert.rejects(() => waitMainMarketingValidation(fixture({listings: [[run], [{...run, run_attempt: 3}]]})), /Timed out/);
});

test("ambiguous job records and canonical workflow mismatch fail closed", async () => {
  assert.throws(() => inspectMarketingValidation({run, jobs: [...jobs, jobs[0]], sourceSha}), /Ambiguous/);
  await assert.rejects(() => waitMainMarketingValidation(fixture({canonicalResult: {...canonical, path: "other"}})), /Canonical CI workflow identity/);
});

for (const [label, artifacts] of [
  ["missing", []], ["duplicate", [artifact, artifact]],
  ["expired", [{...artifact, expired: true}]],
  ["previous-attempt", [{...artifact, name: `canonical-marketing-${sourceSha}-${run.id}-1`}]],
  ["wrong-source", [{...artifact, workflow_run: {...artifact.workflow_run, head_sha: "b".repeat(40)}}]],
  ["wrong-run", [{...artifact, workflow_run: {...artifact.workflow_run, id: 99}}]],
  ["foreign-repository", [{...artifact, workflow_run: {...artifact.workflow_run, repository_id: 2}}]],
  ["invalid-digest", [{...artifact, digest: "sha256:bad"}]],
]) test(`${label} capture artifact cannot authorize a successful job-only reuse`, async () => {
  await assert.rejects(() => waitMainMarketingValidation(fixture({artifacts})));
});

test("artifact selection ignores unrelated names instead of selecting a floating latest", () => {
  const binding = selectCaptureBinding({artifacts: [{...artifact, id: 999, name: "newest unrelated"}, artifact],
    run, canonical, repository, sourceSha});
  assert.equal(binding.artifactId, "40");
  assert.equal(binding.workflowRef, `${repository}/.github/workflows/ci.yml@refs/heads/main`);
  assert.equal(binding.workflowDefinitionSha, sourceSha);
});

test("rehydrated old successful jobs with new IDs and run_attempt cannot authorize reuse", async () => {
  const reused = jobs.map(entry => ({...entry, id: entry.id + 100,
    started_at: "2026-10-17T00:01:00Z", completed_at: "2026-10-17T00:02:00Z"}));
  await assert.rejects(() => waitMainMarketingValidation(fixture({results: reused})), /not executed in this CI attempt/);
});

test("a native-only CI change reuses its captures while requiring standalone React validation", async () => {
  const result = await waitMainMarketingValidation(fixture({results: [job(22, "marketing", "skipped"), jobs[1]]}));
  assert.equal(result.validated, false);
  assert.equal(result.captureProduced, true);
  assert.deepEqual(result.jobIds, [21]);
  assert.equal(result.captureBinding.artifactId, "40");
});

test("a skipped Marketing job waits for the existing capture producer instead of duplicating it", async () => {
  await assert.rejects(() => waitMainMarketingValidation(fixture({results: [job(22, "marketing", "skipped"),
    {...jobs[1], status: "in_progress", conclusion: null}]})), /Timed out/);
});

const cancelledBeforeEvidence = [job(20, jobs[0].name, "cancelled"), job(21, jobs[1].name, "cancelled")];

test("the merge queue run of the same commit is the evidence when main's push run was cancelled first", async () => {
  const result = await waitMainMarketingValidation(fixture({runs: [cancelledRun], results: cancelledBeforeEvidence,
    queueRuns: [queueRun]}));
  assert.deepEqual([result.validated, result.sourceCiRunId, result.sourceCiEvent], [true, queueRun.id, "merge_group"]);
  assert.deepEqual(result.jobIds, [30, 31]);
  assert.equal(result.captureBinding.artifactId, "41");
  // The importer checks the binding against the caller the receipt recorded.
  assert.equal(result.captureBinding.workflowRef, `${repository}/.github/workflows/ci.yml@refs/heads/${queueBranch}`);
});

test("every caller agrees on the completed merge queue run while main's push run is still going", async () => {
  const result = await waitMainMarketingValidation(fixture({runs: [run], results: [], queueRuns: [queueRun]}));
  assert.equal(result.sourceCiRunId, queueRun.id);
});

test("a merge queue run that did not succeed, or ran no website validation, leaves the push run as evidence", async () => {
  for (const queueRuns of [[{...queueRun, conclusion: "failure"}], [{...queueRun, status: "in_progress", conclusion: null}]]) {
    const result = await waitMainMarketingValidation(fixture({queueRuns}));
    assert.equal(result.sourceCiRunId, run.id);
  }
  const skipped = [queueJob(32, "marketing", "skipped"), queueJob(33, "capture-freshness", "skipped")];
  const result = await waitMainMarketingValidation(fixture({queueRuns: [queueRun], queueResults: skipped}));
  assert.deepEqual([result.sourceCiRunId, result.sourceCiEvent], [run.id, "push"]);
});

test("a render a run planned and skipped is no evidence; the website validation renders the commit", async () => {
  // No merge queue run, main push or nightly uses a Mac, so neither producer
  // runs there when the commit needs fresh captures.
  const plan = queueJob(34, "capture-freshness / Plan canonical iPhone captures");
  const render = queueJob(35, "capture-freshness / Render and validate canonical iPhone captures", "skipped");
  const reuse = queueJob(36, "capture-freshness / Reuse validated canonical iPhone captures", "skipped");
  for (const marketing of [queueJob(30, jobs[0].name), queueJob(32, "marketing", "skipped")]) {
    const queueResults = [marketing, plan, render, reuse];
    const pushed = await waitMainMarketingValidation(fixture({queueRuns: [queueRun], queueResults}));
    assert.deepEqual([pushed.validated, pushed.sourceCiRunId, pushed.sourceCiEvent], [true, run.id, "push"]);
    const full = await waitMainMarketingValidation(fixture({queueRuns: [queueRun], queueResults, fullRuns: [fullRun]}));
    assert.deepEqual([full.validated, full.sourceCiRunId], [true, fullRun.id]);
  }
  // With no run that rendered it, a finished main run still authorizes nothing.
  const skippedOnMain = [jobs[0], job(24, plan.name), job(25, render.name, "skipped"), job(26, reuse.name, "skipped")];
  await assert.rejects(() => waitMainMarketingValidation(fixture({runs: [{...run, status: "completed", conclusion: "success"}],
    results: skippedOnMain})), /no usable Marketing\/capture execution/);
  // A producer skipped without a successful plan is a broken run, not a deferral.
  await assert.rejects(() => waitMainMarketingValidation(fixture({runs: [{...run, status: "completed", conclusion: "success"}],
    results: skippedOnMain.filter((entry) => entry.name !== plan.name)})), /Capture validation did not execute/);
});

for (const head_branch of ["main", "gh-readonly-queue/develop/pr-841-" + "b".repeat(40), "gh-readonly-queue/main/pr-841", "feature"]) {
  test(`a merge group run on ${head_branch} is not main's queue`, async () => {
    const result = await waitMainMarketingValidation(fixture({queueRuns: [{...queueRun, head_branch}]}));
    assert.equal(result.sourceCiRunId, run.id);
  });
}

test("merge queue evidence that changes during inspection is refused", async () => {
  await assert.rejects(() => waitMainMarketingValidation(fixture({runs: [cancelledRun], results: cancelledBeforeEvidence,
    queueListings: [[queueRun], [{...queueRun, run_attempt: 2}]]})), /changed during inspection/);
});

test("main's push, merge queue, nightly and dispatched runs are all CI for a commit on main", () => {
  for (const source of [run, queueRun, fullRun, {...fullRun, event: "schedule"}]) {
    assert.equal(isMainCiSource(source), true, source.event);
  }
  for (const change of [{event: "pull_request"}, {event: "merge_group", head_branch: "main"}, {event: "push", head_branch: queueBranch},
    {event: "workflow_dispatch", head_branch: "feature"}, {event: "schedule", head_branch: queueBranch}]) {
    assert.equal(isMainCiSource({...run, ...change}), false, JSON.stringify(change));
  }
});

const skippedWebsite = [job(22, "marketing", "skipped"), job(23, "capture-freshness", "skipped")];

test("a full run of main validates a head whose own change ran no website validation", async () => {
  for (const event of ["workflow_dispatch", "schedule"]) {
    const full = {...fullRun, event};
    const result = await waitMainMarketingValidation(fixture({results: skippedWebsite, fullRuns: [full],
      queueRuns: [queueRun], queueResults: [queueJob(32, "marketing", "skipped"), queueJob(33, "capture-freshness", "skipped")]}));
    assert.deepEqual([result.validated, result.sourceCiRunId, result.sourceCiEvent], [true, fullRun.id, event]);
    assert.deepEqual(result.jobIds, [50, 51]);
    assert.equal(result.captureBinding.artifactId, "42");
    assert.equal(result.captureBinding.workflowRef, `${repository}/.github/workflows/ci.yml@refs/heads/main`);
  }
});

test("the website train's own validation is evidence; its title on any other event is refused", async () => {
  const website = {...fullRun, name: "CI website validation", display_title: "CI website validation"};
  const result = await waitMainMarketingValidation(fixture({fullRuns: [website]}));
  assert.deepEqual([result.validated, result.sourceCiRunId], [true, website.id]);
  assert.throws(() => selectSameSourceRun({runs: [{...run, name: "CI website validation"}], canonical, repository, sourceSha}),
    /invalid workflow/);
});

test("the dispatched nightly, titled CI nightly, is a full run of main; that title on any other event is refused", async () => {
  const nightly = {...fullRun, name: "CI nightly", display_title: "CI nightly"};
  const result = await waitMainMarketingValidation(fixture({results: skippedWebsite, fullRuns: [nightly],
    queueRuns: [queueRun], queueResults: [queueJob(32, "marketing", "skipped"), queueJob(33, "capture-freshness", "skipped")]}));
  assert.deepEqual([result.validated, result.sourceCiRunId, result.sourceCiEvent], [true, fullRun.id, "workflow_dispatch"]);
  assert.throws(() => selectSameSourceRun({runs: [{...run, name: "CI nightly"}], canonical, repository, sourceSha}),
    /invalid workflow, repository, or attempt identity/u);
});

test("a full run's validation outranks the queue run's captures for an app-only head", async () => {
  // The queue run rendered fresh captures but, with no website change, ran no Marketing validation.
  const captureOnly = [queueJob(32, "marketing", "skipped"), queueJob(33, jobs[1].name)];
  const partial = await waitMainMarketingValidation(fixture({queueRuns: [queueRun], queueResults: captureOnly}));
  assert.deepEqual([partial.validated, partial.captureProduced, partial.sourceCiRunId], [false, true, queueRun.id]);
  const result = await waitMainMarketingValidation(fixture({queueRuns: [queueRun], queueResults: captureOnly, fullRuns: [fullRun]}));
  assert.deepEqual([result.validated, result.sourceCiRunId], [true, fullRun.id]);
});

test("a validated merge queue run stays the evidence when a full run of main also exists", async () => {
  const result = await waitMainMarketingValidation(fixture({queueRuns: [queueRun], fullRuns: [fullRun]}));
  assert.equal(result.sourceCiRunId, queueRun.id);
});

test("a full run of main that failed, is unfinished or ran elsewhere is no evidence", async () => {
  for (const change of [{conclusion: "failure"}, {status: "in_progress", conclusion: null}, {head_branch: "feature"}]) {
    const result = await waitMainMarketingValidation(fixture({results: skippedWebsite, fullRuns: [{...fullRun, ...change}]}));
    assert.deepEqual([result.validated, result.sourceCiRunId], [false, run.id], JSON.stringify(change));
  }
});

test("either capture producer is the evidence; the plan runs one and skips the other", async () => {
  const render = "capture-freshness / Render and validate canonical iPhone captures";
  const reuse = "capture-freshness / Reuse validated canonical iPhone captures";
  const plan = job(24, "capture-freshness / Plan canonical iPhone captures");
  const reused = await waitMainMarketingValidation(fixture({results: [jobs[0], plan, job(25, render, "skipped"), job(26, reuse)]}));
  assert.deepEqual([reused.validated, reused.jobIds], [true, [20, 26]]);
  const rendered = await waitMainMarketingValidation(fixture({results: [jobs[0], plan, job(25, render), job(26, reuse, "skipped")]}));
  assert.deepEqual(rendered.jobIds, [20, 25]);
  await assert.rejects(() => waitMainMarketingValidation(fixture({results: [jobs[0], plan, job(25, render), job(26, reuse)]})),
    /Both capture producers/);
  await assert.rejects(() => waitMainMarketingValidation(fixture({results: [jobs[0], job(24, plan.name, "failure"),
    job(25, render, "skipped"), job(26, reuse, "skipped")]})), /did not succeed/);
});

// Sprint floor (owner decision, 11 Nov 2026): a full run whose Required CI
// succeeded is evidence even though reporting-only lanes failed it.
const floorRun = {...fullRun, conclusion: "failure"};
const floorJobs = [...fullJobs, fullJob(52, "Required CI"), fullJob(53, "tools / Tool checks (marketing-design)", "failure"),
  fullJob(54, "app-builds / iOS host simulator build", "failure")];

test("a full run failed only by reporting lanes, with Required CI green, is the evidence", async () => {
  const result = await waitMainMarketingValidation(fixture({results: skippedWebsite, fullRuns: [floorRun], fullResults: floorJobs}));
  assert.deepEqual([result.validated, result.sourceCiRunId], [true, fullRun.id]);
  assert.deepEqual(result.jobIds, [50, 51]);
  assert.equal(result.captureBinding.artifactId, "42");
});

test("a full run whose Required CI failed, or that failed a gating lane, is no evidence", async () => {
  const required = floorJobs.map((entry) => entry.name === "Required CI" ? {...entry, conclusion: "failure"} : entry);
  const gating = [...floorJobs, fullJob(55, "flutter / Unit & widget tests shard 1/4", "failure")];
  for (const results of [required, gating, floorJobs.filter((entry) => entry.name !== "Required CI")]) {
    const result = await waitMainMarketingValidation(fixture({results: skippedWebsite, fullRuns: [floorRun], fullResults: results}));
    assert.deepEqual([result.validated, result.sourceCiRunId], [false, run.id]);
  }
});

test("Required CI success never stands in for missing Marketing validation or captures", async () => {
  const noMarketing = floorJobs.map((entry) => entry.id === 50 ? fullJob(50, "marketing", "skipped") : entry);
  const noCapture = floorJobs.filter((entry) => entry.id !== 51);
  for (const results of [noMarketing, noCapture]) {
    const result = await waitMainMarketingValidation(fixture({results: skippedWebsite, fullRuns: [floorRun], fullResults: results}));
    assert.equal(result.validated, false);
    assert.notEqual(result.sourceCiRunId === fullRun.id && result.validated, true);
  }
  const noArtifact = await waitMainMarketingValidation(fixture({results: skippedWebsite, fullRuns: [floorRun],
    fullResults: floorJobs, fullArtifacts: []})).catch((error) => error);
  assert.ok(noArtifact instanceof Error, "a run without its exact capture artifact cannot authorize a release");
});

// 22 Dec 2026: one HTTP 503 after 32 minutes of waiting failed run 51104932752.
test("a GitHub read retries a transient 503 and still fails once the retries run out", () => {
  const outage = {status: 1, stdout: "", stderr: "gh: No server is currently available to service your request. (HTTP 503)\n"};
  const answers = (results) => {
    const calls = [];
    const read = (args, options) => ghRead(args, {...options, onRetry: () => {}, sleep: () => {},
      spawn: (name, spawnArgs) => { calls.push(spawnArgs); return results[Math.min(calls.length, results.length) - 1]; }});
    return {calls, read};
  };
  const recovered = answers([outage, {status: 0, stdout: '{"id": 7}', stderr: ""}]);
  assert.deepEqual(githubRequest("repos/owner/repo/actions/workflows/ci.yml", {read: recovered.read}), {id: 7});
  assert.equal(recovered.calls.length, 2);
  assert.deepEqual(recovered.calls[1], ["api", "-H", "Cache-Control: no-cache", "repos/owner/repo/actions/workflows/ci.yml"]);
  const down = answers([outage]);
  assert.throws(() => githubRequest("repos/owner/repo/actions/runs/1/jobs", {paginate: true, read: down.read}), /HTTP 503/u);
  assert.equal(down.calls.length, 4);
  const missing = answers([{status: 1, stdout: "", stderr: "gh: Not Found (HTTP 404)"}]);
  assert.throws(() => githubRequest("repos/owner/repo/actions/runs/1", {read: missing.read}), /HTTP 404/u);
  assert.equal(missing.calls.length, 1, "a permanent failure is not retried");
});
