import assert from "node:assert/strict";
import {execFileSync} from "node:child_process";
import test from "node:test";
import {DEFAULT_CLOCK, fixedClockEnv, parseClock} from "./lib/fixed_clock.mjs";
import {parseCli} from "./run.mjs";

const library = "/usr/lib/x86_64-linux-gnu/faketime/libfaketimeMT.so.1";

test("every picture is drawn at one moment unless the run names another", () => {
  assert.equal(parseCli(["--app", "host"]).clock, DEFAULT_CLOCK);
  assert.equal(parseCli(["--app", "host", "--clock", "2031-02-03T04:05:06"]).clock, "2031-02-03T04:05:06");
  for (const wrong of ["tomorrow", "2026-10-27", "2026-13-40T00:00:00"]) assert.throws(() => parseClock(wrong), /--clock/u);
});

test("the Flutter run gets the fixed date, and keeps real timeouts and file times", () => {
  const env = fixedClockEnv(DEFAULT_CLOCK, {platform: "linux", exists: file => file === library, env: {}});
  assert.equal(env.LD_PRELOAD, library);
  assert.equal(env.FAKETIME, "2026-10-27 18:00:00");
  assert.equal(env.FAKETIME_DONT_FAKE_MONOTONIC, "1");
  assert.equal(env.NO_FAKE_STAT, "1");
  assert.equal(env.TZ, "UTC");
});

test("a machine that can't stop the clock says so instead of guessing", () => {
  assert.equal(fixedClockEnv(DEFAULT_CLOCK, {platform: "darwin", exists: () => true}), null);
  assert.equal(fixedClockEnv(DEFAULT_CLOCK, {platform: "linux", exists: () => false}), null);
});

test("a process started with it reads the fixed date", {skip: fixedClockEnv(DEFAULT_CLOCK) === null}, () => {
  const now = execFileSync(process.execPath, ["-e", "console.log(new Date().toISOString())"], {
    env: {...process.env, ...fixedClockEnv(DEFAULT_CLOCK)}, encoding: "utf8",
  });
  assert.equal(now.trim(), `${DEFAULT_CLOCK}.000Z`);
});

test("--same-pictures needs a run to compare with", () => {
  assert.throws(() => parseCli(["--app", "host", "--same-pictures"]), /--baseline/u);
});
