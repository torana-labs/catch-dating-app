// One moment for every picture. About ninety places in the apps ask the phone
// for the time themselves, so a fixture can't answer them, and a picture drawn
// tomorrow would show another date. fixed_clock.c answers Dart's question in
// the process that draws. It needs Linux and a C compiler, which the cloud
// machines and CI have; elsewhere the pictures show the real time.
import fs from "node:fs";
import path from "node:path";
import {spawnSync} from "node:child_process";
import {fileURLToPath} from "node:url";

/** When every picture is drawn: a Tuesday evening, in UTC. */
export const DEFAULT_CLOCK = "2026-10-27T18:00:00";

/** The C compiler that builds the library. */
export const COMPILER = "cc";

const source = fileURLToPath(new URL("fixed_clock.c", import.meta.url));

/** `value` as the moment to draw at, or an error that says the form. */
export function parseClock(value) {
  if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$/u.test(value) || Number.isNaN(Date.parse(`${value}Z`))) {
    throw new Error("--clock must look like 2026-10-27T18:00:00.");
  }
  return value;
}

/**
 * The environment that fixes the date at `clock` in the process that draws,
 * after building the library into `buildDir`; null where that can't be done.
 */
export function fixedClockEnv(clock, buildDir, {platform = process.platform, env = process.env, run = spawnSync} = {}) {
  if (platform !== "linux") return null;
  fs.mkdirSync(buildDir, {recursive: true});
  const library = path.join(buildDir, "fixed_clock.so");
  if (run(COMPILER, ["-shared", "-fPIC", "-O2", "-o", library, source], {stdio: "inherit"}).status !== 0) return null;
  return {
    LD_PRELOAD: [library, env.LD_PRELOAD].filter(Boolean).join(":"),
    UI_AUDIT_CLOCK: String(Date.parse(`${clock}Z`) / 1000),
    TZ: "UTC",
  };
}
