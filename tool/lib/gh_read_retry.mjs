import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";

// Read-only `gh api` calls that outlive a brief GitHub outage. On 22 Dec 2026
// one HTTP 503 at about 16:40 UTC failed the Marketing Website's exact-main
// wait after 32 minutes of polling, and the Website Release train while it
// polled the promotion it had already dispatched. A read is safe to repeat,
// so a GitHub 502, 503 or 504, a dropped connection, or a read that timed out
// is retried a few times with a short wait; any other failure, or one that
// outlasts the retries, still fails. Commands that change something
// (dispatches, approvals, deploys) never come through here.

/** gh's stderr for GitHub 502/503/504 responses and dropped connections. */
export const TRANSIENT_GH_FAILURE = new RegExp([
  String.raw`\bHTTP 50[234]\b`,
  "No server is currently available",
  "Bad Gateway",
  "Service Unavailable",
  "Gateway Time-?out",
  "connection reset",
  "ECONNRESET",
  "unexpected EOF",
  "i/o timeout",
  "TLS handshake timeout",
  "broken pipe",
  "server closed",
].join("|"), "iu");

/** Waits before the second, third and fourth attempts: under a minute in all. */
export const GH_READ_RETRY_DELAYS_MS = Object.freeze([5_000, 15_000, 30_000]);

/** Blocks for `ms` milliseconds (both callers use synchronous `gh` reads). */
export const sleepMs = (ms) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, ms);

// gh api sends a request with a body (-f, -F, --input) as a POST.
const WRITE_FLAGS = new Set(["-X", "--method", "-f", "--raw-field", "-F", "--field", "--input"]);

/** Whether a finished `gh` call failed in a way a later identical read can recover from. */
export function transientGhFailure(result) {
  if (result.status === 0) return false;
  // spawnSync's own timeout: gh got no complete answer in time.
  if (result.error?.code === "ETIMEDOUT") return true;
  return TRANSIENT_GH_FAILURE.test(String(result.stderr ?? ""));
}

/**
 * Runs `gh api` for a GET and returns spawnSync's result, as spawnSync would:
 * the caller still checks `status`. Retries only transient failures, at most
 * `delaysMs.length` times. Refuses arguments that would change something.
 */
export function ghRead(args, {spawn = spawnSync, sleep = sleepMs, delaysMs = GH_READ_RETRY_DELAYS_MS,
  onRetry = (message) => process.stderr.write(`${message}\n`), ...options} = {}) {
  assert.equal(args[0], "api", "ghRead runs gh api reads only");
  const write = args.find((arg) => WRITE_FLAGS.has(arg.split("=")[0]));
  assert.equal(write, undefined, `ghRead never retries a request that can change something (${write})`);
  for (let attempt = 0; ; attempt += 1) {
    const result = spawn("gh", args, {encoding: "utf8", ...options});
    if (result.status === 0 || attempt >= delaysMs.length || !transientGhFailure(result)) return result;
    const reason = String(result.stderr ?? result.error?.message ?? "").trim().split("\n")[0];
    onRetry(`gh ${args.at(-1)} failed transiently (${reason}); retry ${attempt + 1} of ${delaysMs.length} ` +
      `in ${delaysMs[attempt] / 1000} s.`);
    sleep(delaysMs[attempt]);
  }
}
