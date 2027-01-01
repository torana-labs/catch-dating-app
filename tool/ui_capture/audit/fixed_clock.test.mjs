import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {COMPILER, DEFAULT_CLOCK, fixedClockEnv, parseClock} from "./lib/fixed_clock.mjs";
import {clockMismatch, parseCli} from "./run.mjs";

const canBuild = process.platform === "linux" && spawnSync(COMPILER, ["--version"]).status === 0;

test("every picture is drawn at one moment unless the run names another", () => {
  assert.equal(parseCli(["--app", "host"]).clock, DEFAULT_CLOCK);
  assert.equal(parseCli(["--app", "host", "--clock", "2031-02-03T04:05:06"]).clock, "2031-02-03T04:05:06");
  for (const wrong of ["tomorrow", "2026-10-27", "2026-13-40T00:00:00"]) assert.throws(() => parseClock(wrong), /--clock/u);
});

test("a machine that can't fix the date says so instead of guessing", t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "fixed-clock-"));
  t.after(() => fs.rmSync(dir, {recursive: true}));
  assert.equal(fixedClockEnv(DEFAULT_CLOCK, dir, {platform: "darwin"}), null);
  assert.equal(fixedClockEnv(DEFAULT_CLOCK, dir, {platform: "linux", run: () => ({status: 1})}), null);
});

test("only the process that draws reads the fixed date", {skip: !canBuild}, t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "fixed-clock-"));
  t.after(() => fs.rmSync(dir, {recursive: true}));
  const env = {...process.env, ...fixedClockEnv(DEFAULT_CLOCK, dir)};
  const code = path.join(dir, "now.c");
  fs.writeFileSync(code, '#include <stdio.h>\n#include <sys/time.h>\nint main(void) { struct timeval t; gettimeofday(&t, 0); printf("%ld", (long)t.tv_sec); return 0; }\n');
  const secondsIn = name => {
    const program = path.join(dir, name);
    assert.equal(spawnSync(COMPILER, ["-o", program, code]).status, 0);
    return Number(spawnSync(program, {env, encoding: "utf8"}).stdout);
  };
  assert.equal(secondsIn("flutter_tester"), Date.parse(`${DEFAULT_CLOCK}Z`) / 1000);
  assert.ok(Math.abs(secondsIn("dart") - Date.now() / 1000) < 60);
});

test("--same-pictures needs a run to compare with", () => {
  assert.throws(() => parseCli(["--app", "host", "--same-pictures"]), /--baseline/u);
});

test("a run is not compared with one drawn at another moment", () => {
  assert.equal(clockMismatch(DEFAULT_CLOCK, DEFAULT_CLOCK), null);
  assert.equal(clockMismatch(DEFAULT_CLOCK, undefined), null);
  assert.match(clockMismatch(DEFAULT_CLOCK, "2031-02-03T04:05:06"), /2031-02-03T04:05:06 UTC.*Draw that run again/u);
  assert.match(clockMismatch(DEFAULT_CLOCK, null), /the real time/u);
});
