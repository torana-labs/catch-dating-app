import assert from "node:assert/strict";
import test from "node:test";
import {GH_READ_RETRY_DELAYS_MS, ghRead, transientGhFailure} from "./gh_read_retry.mjs";

const ok = {status: 0, stdout: "{}", stderr: ""};
const failed = (stderr) => ({status: 1, stdout: "", stderr});
// The exact stderr the outage produced (runs 51104932752 and 51102513972).
const outage = failed("gh: No server is currently available to service your request. Sorry about that. " +
  "Please try resubmitting your request and contact us if the problem persists. (HTTP 503)\n");

function fakeGh(results) {
  const calls = [];
  const sleeps = [];
  const spawn = (name, args, options) => {
    calls.push({name, args, options});
    return results[Math.min(calls.length, results.length) - 1];
  };
  return {calls, sleeps, deps: {spawn, sleep: (ms) => sleeps.push(ms), onRetry: () => {}}};
}

test("a GitHub 502/503/504 or dropped connection is transient; other failures are not", () => {
  for (const result of [outage, failed("HTTP 502: Bad Gateway"), failed("HTTP 504: Gateway Timeout"),
    failed("Get \"https://api.github.com/x\": read tcp 10.0.0.1:443: connection reset by peer"),
    failed("Get \"https://api.github.com/x\": unexpected EOF"), failed("net/http: TLS handshake timeout"),
    {status: null, stdout: "", stderr: "", error: Object.assign(new Error("spawnSync gh ETIMEDOUT"), {code: "ETIMEDOUT"})}]) {
    assert.equal(transientGhFailure(result), true, result.stderr || result.error.message);
  }
  for (const result of [ok, failed("gh: Not Found (HTTP 404)"), failed("HTTP 401: Bad credentials"),
    failed("gh: Resource not accessible by integration (HTTP 403)"), failed("HTTP 422: Validation Failed"),
    {status: null, stdout: "", stderr: "", error: Object.assign(new Error("spawnSync gh ENOENT"), {code: "ENOENT"})}]) {
    assert.equal(transientGhFailure(result), false, result.stderr || result.error?.message || "success");
  }
});

test("a read that hits the outage once is retried and returns the next answer", () => {
  const gh = fakeGh([outage, ok]);
  assert.equal(ghRead(["api", "repos/o/r"], {...gh.deps, timeout: 30_000}), ok);
  assert.equal(gh.calls.length, 2);
  assert.deepEqual(gh.sleeps, [GH_READ_RETRY_DELAYS_MS[0]]);
  assert.deepEqual(gh.calls[1], {name: "gh", args: ["api", "repos/o/r"], options: {encoding: "utf8", timeout: 30_000}});
});

test("an outage that outlasts the retries still fails, after a bounded wait", () => {
  const gh = fakeGh([outage]);
  assert.equal(ghRead(["api", "repos/o/r"], gh.deps), outage);
  assert.equal(gh.calls.length, GH_READ_RETRY_DELAYS_MS.length + 1);
  assert.deepEqual(gh.sleeps, [...GH_READ_RETRY_DELAYS_MS]);
  assert.ok(gh.sleeps.reduce((sum, ms) => sum + ms, 0) <= 60_000);
});

test("a permanent failure fails at once, without waiting", () => {
  const notFound = failed("gh: Not Found (HTTP 404)");
  const gh = fakeGh([notFound, ok]);
  assert.equal(ghRead(["api", "repos/o/r"], gh.deps), notFound);
  assert.equal(gh.calls.length, 1);
  assert.deepEqual(gh.sleeps, []);
});

test("ghRead refuses anything that could change something", () => {
  for (const args of [["workflow", "run", "x.yml"], ["run", "download", "1"], ["api", "-X", "POST", "repos/o/r/dispatches"],
    ["api", "--method=PATCH", "repos/o/r"], ["api", "repos/o/r/dispatches", "-f", "ref=main"],
    ["api", "repos/o/r", "-F", "x=1"], ["api", "repos/o/r", "--input", "body.json"]]) {
    const gh = fakeGh([ok]);
    assert.throws(() => ghRead(args, gh.deps), /ghRead/u, args.join(" "));
    assert.equal(gh.calls.length, 0, args.join(" "));
  }
});
