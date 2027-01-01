import assert from "node:assert/strict";
import {execFileSync} from "node:child_process";
import test from "node:test";
import {DEFAULT_CLOCK, fixedClockEnv, parseClock} from "./lib/fixed_clock.mjs";
import {parseCli} from "./run.mjs";

const library = "/usr/lib/x86_64-linux-gnu/faketime/libfaketime.so.1";

test("every picture is drawn at one moment unless the run names another", () => {
  assert.equal(parseCli(["--app", "host"]).clock, DEFAULT_CLOCK);
  assert.equal(parseCli(["--app", "host", "--clock", "2031-02-03T04:05:06"]).clock, "2031-02-03T04:05:06");
  for (const wrong of ["tomorrow", "2026-10-27", "2026-13-40T00:00:00"]) assert.throws(() => parseClock(wrong), /--clock/u);
});

test("only the process that draws gets the fixed clock", () => {
  const env = fixedClockEnv(DEFAULT_CLOCK, {platform: "linux", exists: file => file === library, env: {}});
  assert.equal(env.LD_PRELOAD, library);
  assert.equal(env.FAKETIME, "2026-10-27 18:00:00");
  assert.equal(env.FAKETIME_ONLY_CMDS, "flutter_tester");
  assert.equal(env.TZ, "UTC");
});

test("a machine that can't stop the clock says so instead of guessing", () => {
  assert.equal(fixedClockEnv(DEFAULT_CLOCK, {platform: "darwin", exists: () => true}), null);
  assert.equal(fixedClockEnv(DEFAULT_CLOCK, {platform: "linux", exists: () => false}), null);
});

test("other processes keep the real clock", {skip: fixedClockEnv(DEFAULT_CLOCK) === null}, () => {
  const now = Number(execFileSync(process.execPath, ["-e", "console.log(Date.now())"], {
    env: {...process.env, ...fixedClockEnv(DEFAULT_CLOCK)}, encoding: "utf8",
  }));
  assert.ok(Math.abs(now - Date.now()) < 60_000);
});

test("--same-pictures needs a run to compare with", () => {
  assert.throws(() => parseCli(["--app", "host", "--same-pictures"]), /--baseline/u);
});
