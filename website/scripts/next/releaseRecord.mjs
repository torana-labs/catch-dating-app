import assert from "node:assert/strict";
// Which commit the website last released: a GitHub deployment record on that
// commit, marked successful once the release passed its live checks.
//
// The deployed/prod-website tag used to be the only record. GitHub refuses a
// workflow token that points a ref at a commit whose workflow files no longer
// all exist, unchanged, on some branch (HTTP 403 "Resource not accessible by
// integration"). So a workflow edit merged during a release left the tag behind
// although the site was updated, and the train then released that same commit
// again on every pass (27 Dec 2026, runs 52103564992 and 52113978366).
// Deployment records have no such rule. The tag still moves when GitHub allows
// it, for people reading Git, and answers only until the first record exists.
export const LIVE_RELEASE_TAG = "deployed/prod-website";
// The promotion job's own environment. Its jobs also leave automatic
// deployments there, on main's head and with the task "deploy"; the task here
// tells a released commit apart from those.
export const RELEASE_ENVIRONMENT = "prod-hosting";
export const RELEASE_TASK = "website-release";
const BOT = "github-actions[bot]", RECORDS_READ = 30;
const releaseSha = /^[a-f0-9]{40}$/u;

/**
 * The newest delivered release record's commit, or null when there is none. Any
 * success status counts: GitHub marks a record inactive once a later job's own
 * deployment succeeds in the same environment, which every preview and
 * promotion does (record 8882759234, 27 Dec 2026).
 */
export function recordedRelease(repository, request) {
  const records = request(`repos/${repository}/deployments?task=${RELEASE_TASK}&environment=${RELEASE_ENVIRONMENT}&per_page=${RECORDS_READ}`);
  assert.ok(Array.isArray(records), "Malformed release records");
  const ours = records.filter((record) => record.task === RELEASE_TASK && record.environment === RELEASE_ENVIRONMENT &&
    record.creator?.login === BOT).sort((left, right) => right.id - left.id);
  for (const record of ours) {
    assert.ok(Number.isSafeInteger(record.id) && releaseSha.test(record.sha ?? ""), "Malformed release record");
    // Newest first. A record that never succeeded is a release that never finished recording.
    const statuses = request(`repos/${repository}/deployments/${record.id}/statuses?per_page=100`);
    if (statuses.some((status) => status.state === "success")) return record.sha;
  }
  return null;
}

/** The commit deployed/prod-website names, or null when the tag does not exist. */
export function taggedRelease(repository, request) {
  const tags = request(`repos/${repository}/git/matching-refs/tags/${LIVE_RELEASE_TAG}`)
    .filter((ref) => ref.ref === `refs/tags/${LIVE_RELEASE_TAG}`);
  assert.ok(tags.length <= 1, "Ambiguous live release tag");
  if (tags.length === 0) return null;
  assert.equal(tags[0].object?.type, "commit", "The live release tag must point at a commit");
  return tags[0].object.sha;
}

/** The last release that passed its live checks: its record, or the tag from before records. */
export function releasedCommit(repository, request) {
  return recordedRelease(repository, request) ?? taggedRelease(repository, request);
}

/** Records a release that passed its live checks. `write(endpoint, body)` sends one POST. */
export function recordRelease({repository, sourceSha, runUrl, write}) {
  assert.match(sourceSha ?? "", releaseSha);
  const record = write(`repos/${repository}/deployments`, {ref: sourceSha, task: RELEASE_TASK,
    environment: RELEASE_ENVIRONMENT, description: "Website release that passed its live checks",
    // The exact commit, as it is: never merge main into it or wait for checks.
    auto_merge: false, required_contexts: [], production_environment: true});
  assert.ok(Number.isSafeInteger(record?.id), "GitHub did not create the release record");
  assert.equal(record.sha, sourceSha, "The release record names another commit");
  // auto_inactive off: the promotion job's own deployment shares this environment.
  const status = write(`repos/${repository}/deployments/${record.id}/statuses`,
    {state: "success", log_url: runUrl, auto_inactive: false});
  assert.equal(status?.state, "success", "GitHub did not accept the release record");
  return record.id;
}

/**
 * How to move the tag to the release, or null to leave it. It only moves
 * forward: `existingToSource` is GitHub's comparison of the tag with the release.
 */
export function releaseTagUpdate({existing, sourceSha, existingToSource}) {
  assert.match(sourceSha ?? "", releaseSha);
  if (existing === null) return {method: "POST", endpoint: "git/refs", fields: {ref: `refs/tags/${LIVE_RELEASE_TAG}`, sha: sourceSha}};
  if (existingToSource !== "ahead") return null;
  return {method: "PATCH", endpoint: `git/refs/tags/${LIVE_RELEASE_TAG}`, fields: {sha: sourceSha, force: true}};
}

/** GitHub's answer when the commit's workflow files are on no branch any more. */
export const tagRefused = (stderr) => /Resource not accessible by integration \(HTTP 403\)/u.test(String(stderr ?? ""));
