// One moment for every picture. About ninety places in the apps ask the phone
// for the time themselves, so a fixture can't answer them, and a picture drawn
// tomorrow would show another date. libfaketime answers for the whole process
// that draws. It runs on Linux, in the cloud and in CI; a Mac refuses it, so
// there the pictures show the real time.
import fs from "node:fs";

/** When every picture is drawn: a Tuesday evening, in UTC. */
export const DEFAULT_CLOCK = "2026-10-27T18:00:00";

const LIBRARIES = [
  "/usr/lib/x86_64-linux-gnu/faketime/libfaketime.so.1",
  "/usr/lib/aarch64-linux-gnu/faketime/libfaketime.so.1",
];

/** `value` as the moment to draw at, or an error that says the form. */
export function parseClock(value) {
  if (!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$/u.test(value) || Number.isNaN(Date.parse(`${value}Z`))) {
    throw new Error("--clock must look like 2026-10-27T18:00:00.");
  }
  return value;
}

/** The environment that stops the clock at `clock` in the drawing process, or null where nothing can. */
export function fixedClockEnv(clock, {platform = process.platform, exists = fs.existsSync, env = process.env} = {}) {
  if (platform !== "linux") return null;
  const library = LIBRARIES.find(file => exists(file));
  if (!library) return null;
  return {
    LD_PRELOAD: [library, env.LD_PRELOAD].filter(Boolean).join(":"),
    FAKETIME: clock.replace("T", " "),
    // Only the process that draws. The Flutter tool around it compares file
    // times and waits on the real clock.
    FAKETIME_ONLY_CMDS: "flutter_tester",
    FAKETIME_DONT_FAKE_MONOTONIC: "1",
    NO_FAKE_STAT: "1",
    TZ: "UTC",
  };
}
