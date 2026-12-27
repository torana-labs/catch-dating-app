import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {LIVE_RELEASE_TAG, RELEASE_ENVIRONMENT, RELEASE_TASK, recordedRelease, recordRelease, releasedCommit, releaseTagUpdate,
  tagRefused} from "./releaseRecord.mjs";

const repository = "example/repo", sha = (digit) => digit.repeat(40);
const record = (id, digit, overrides = {}) => ({id, sha: sha(digit), task: RELEASE_TASK, environment: RELEASE_ENVIRONMENT,
  creator: {login: "github-actions[bot]"}, ...overrides});
const github = ({records = [], states = {}, tag = null}) => (endpoint) => {
  if (endpoint.includes("matching-refs")) return tag ? [{ref: `refs/tags/${LIVE_RELEASE_TAG}`, object: {type: "commit", sha: tag}}] : [];
  const status = /\/deployments\/(\d+)\/statuses/u.exec(endpoint);
  return status ? (states[status[1]] ?? []).map((state) => ({state})) : records;
};

test("the last release is the newest record that succeeded, whatever order GitHub lists them in", () => {
  const records = [record(1, "1"), record(3, "3"), record(2, "2")];
  assert.equal(recordedRelease(repository, github({records, states: {1: ["success"], 2: ["success"], 3: ["success"]}})), sha("3"));
  // A promotion that stopped between the record and its success released nothing on record.
  assert.equal(recordedRelease(repository, github({records, states: {1: ["success"], 2: ["success"]}})), sha("2"));
  assert.equal(recordedRelease(repository, github({records, states: {1: ["success"], 2: ["inactive"], 3: ["failure"]}})), sha("1"));
  assert.equal(recordedRelease(repository, github({})), null);
});

// GitHub adds the inactive status itself, during the next release's preview. The
// record must still name the live release then, above all when the tag was refused.
test("a record GitHub later marked inactive still names the last release", () => {
  const records = [record(2, "2"), record(1, "1")];
  const states = {1: ["inactive", "success"], 2: ["inactive", "success"]};
  assert.equal(recordedRelease(repository, github({records, states})), sha("2"));
  assert.equal(releasedCommit(repository, github({records, states, tag: sha("1")})), sha("2"), "never the older tag");
});

test("only this workflow's own release records count", () => {
  for (const other of [{task: "deploy"}, {environment: "dev"}, {creator: {login: "someone"}}, {creator: null}]) {
    assert.equal(recordedRelease(repository, github({records: [record(1, "1", other)], states: {1: ["success"]}})), null, JSON.stringify(other));
  }
  assert.throws(() => recordedRelease(repository, github({records: [record(1, "1", {sha: "main"})], states: {1: ["success"]}})), /Malformed/u);
});

test("the record answers before the tag, which GitHub can leave behind", () => {
  assert.equal(releasedCommit(repository, github({records: [record(1, "1")], states: {1: ["success"]}, tag: sha("2")})), sha("1"));
  assert.equal(releasedCommit(repository, github({tag: sha("2")})), sha("2"));
  assert.equal(releasedCommit(repository, github({})), null);
});

test("a release is recorded on its exact commit, then marked successful", () => {
  const sent = [];
  const write = (endpoint, body) => {
    sent.push([endpoint, body]);
    return endpoint.endsWith("/statuses") ? {state: body.state} : {id: 7, sha: body.ref};
  };
  assert.equal(recordRelease({repository, sourceSha: sha("a"), runUrl: "https://github.example/run/1", write}), 7);
  assert.deepEqual(sent.map(([endpoint]) => endpoint), [`repos/${repository}/deployments`, `repos/${repository}/deployments/7/statuses`]);
  const [[, created], [, status]] = sent;
  assert.deepEqual([created.ref, created.task, created.environment, created.auto_merge, created.required_contexts],
    [sha("a"), RELEASE_TASK, RELEASE_ENVIRONMENT, false, []]);
  assert.deepEqual(status, {state: "success", log_url: "https://github.example/run/1", auto_inactive: false});
  assert.throws(() => recordRelease({repository, sourceSha: "main", write}));
  // With auto_merge, GitHub answers a merge message and creates no record.
  assert.throws(() => recordRelease({repository, sourceSha: sha("a"), write: () => ({message: "Auto-merged"})}), /did not create/u);
  assert.throws(() => recordRelease({repository, sourceSha: sha("a"), write: () => ({id: 7, sha: sha("b")})}), /another commit/u);
});

test("the tag only moves forward, and only GitHub's workflow-file refusal is tolerated", () => {
  const sourceSha = sha("a"), existing = sha("b");
  assert.deepEqual(releaseTagUpdate({existing: null, sourceSha}),
    {method: "POST", endpoint: "git/refs", fields: {ref: `refs/tags/${LIVE_RELEASE_TAG}`, sha: sourceSha}});
  assert.deepEqual(releaseTagUpdate({existing, sourceSha, existingToSource: "ahead"}),
    {method: "PATCH", endpoint: `git/refs/tags/${LIVE_RELEASE_TAG}`, fields: {sha: sourceSha, force: true}});
  for (const status of ["identical", "behind", "diverged", undefined]) {
    assert.equal(releaseTagUpdate({existing, sourceSha, existingToSource: status}), null, String(status));
  }
  assert.equal(tagRefused("gh: Resource not accessible by integration (HTTP 403)\n"), true);
  for (const other of ["gh: Bad credentials (HTTP 401)", "gh: API rate limit exceeded (HTTP 403)", "gh: Server Error (HTTP 502)", "", undefined]) {
    assert.equal(tagRefused(other), false, String(other));
  }
});

test("every workflow job that reads the last release may read deployment records", () => {
  const read = (name) => fs.readFileSync(new URL(`../../../.github/workflows/${name}`, import.meta.url), "utf8");
  const preview = read("website-next-preview.yml");
  assert.match(preview.slice(0, preview.indexOf("\njobs:")), /\n {2}deployments: read\n/u);
  // A job that names its own permissions drops the workflow's.
  for (const block of preview.slice(preview.indexOf("\njobs:")).matchAll(/\n {4}permissions:\n((?: {6}.*\n)+)/gu)) {
    assert.match(block[1], /deployments: read/u);
  }
  assert.match(read("website-release.yml"), /\n {6}deployments: read\n/u);
});
