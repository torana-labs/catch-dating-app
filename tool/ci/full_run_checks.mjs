#!/usr/bin/env node
// The quick checks that so far only GitHub's full run showed: one command, all
// of them at once, in about six minutes. A check that fails does not stop the
// others, and each says what to do about it.
//
//   node tool/ci/full_run_checks.mjs             # every check
//   node tool/ci/full_run_checks.mjs unused      # one or more by name
//   node tool/ci/full_run_checks.mjs --list
import {spawn} from "node:child_process";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {usePinnedToolchain} from "../env/pinned_toolchain.mjs";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");

// The slow ones first, so that the quick ones fill the time beside them.
export const CHECKS = [
  {id: "unused", what: "Every piece of Dart code is used by an app",
    command: "dart run tool/audit/check_unused_dart.dart --check",
    fix: "Delete what it lists, with its gallery page, its tests and its component record. A kit piece that no screen draws yet waits for the change that draws it."},
  {id: "async-reads", what: "A screen reads a provider's answer with its loading and its failure",
    command: "dart run tool/architecture/check_async_value_reads.dart --check", alone: true,
    fix: "Read it with catchAsyncStateFromAsyncValue, which keeps what was there while it loads again."},
  {id: "composition", what: "Every route and screen is built from the frame its record names",
    command: "dart run tool/architecture/check_ui_composition_contracts.dart --check",
    fix: "A page that got another frame or name needs its record changed too: design/screens/registry (layout_contracts, screens) names the owner and its file."},
  {id: "kit-rules", what: "The kit breaks its own rules no more than before",
    command: "dart run tool/design/check_kit_rules.dart --check",
    fix: "Use a token for the colour or the size, and take out an option that nothing sets. The limits in tool/design/kit_rules.json only go down."},
  {id: "repeated-code", what: "No more lines stand in two places than before",
    command: "dart run tool/design/check_repeated_code.dart --check",
    fix: "Move what the two places share into one piece that both use. `dart run tool/design/check_repeated_code.dart` lists them."},
  {id: "web", what: "The website's and Admin's pieces are all in the shared inventory",
    command: "node tool/web/check_shared_web_ui_adoption.mjs --check",
    fix: "Map the component it names in design/components, or take the entry of one that is gone out."},
  {id: "markdown", what: "Every script that names a document is known to the pages that need no checks",
    command: "node --test tool/nx/markdown_inputs.test.mjs",
    fix: "Add the script to markdownMentions in tool/nx/markdown_inputs.test.mjs, or the document it reads to the inputs there."},
  {id: "providers", what: "No new risky use of a provider or an awaited callback",
    command: "dart run tool/architecture/provider_graph.dart --check",
    fix: "Let a controller own the save instead of a widget that awaits it. If this place is right, its review goes where the message says."},
  {id: "copy", what: "App words are managed copy",
    command: "dart run tool/copy/check_mobile_copy_ownership.dart",
    fix: "Move the words into packages/l10n/lib/app_en.arb and read them from context.l10n."},
  {id: "parity", what: "The shared web pieces still match the kit",
    command: "npx vitest run arity", folder: "packages/web-ui",
    fix: "The web test reads the kit's Dart source. Change the web piece the same way, or the test if only the Dart code moved."},
  {id: "errors", what: "Failures go through the apps' error words",
    command: "dart tool/audit/frontend_error_candidates.dart --check",
    fix: "Show the failure with CatchLocalizedErrorBanner or hand it to CatchAsyncBody."},
  {id: "routes", what: "Every route is in the picture tools' inventory",
    command: "node tool/ui_capture/check_route_inventory.mjs --check",
    fix: "Write the route as the router's other routes are written, so the tool can read it."},
];

/**
 * Runs `checks`, at most `atOnce` together, longest first; the ones that failed with their output.
 * One that is `alone` needs most of the memory, so it waits for the others.
 */
export async function runChecks(checks, {exec, atOnce, log = console.log}) {
  const waiting = checks.filter(check => !check.alone);
  const heavy = checks.filter(check => check.alone);
  const failed = [];
  const worker = async list => {
    for (let check = list.shift(); check; check = list.shift()) {
      const {status, output} = await exec(check);
      log(`${status === 0 ? "ok    " : "FAILED"} ${check.id}: ${check.what}`);
      if (status !== 0) failed.push({check, output});
    }
  };
  await Promise.all(Array.from({length: Math.min(atOnce, checks.length)}, () => worker(waiting)));
  await worker(heavy);
  return failed;
}

/** What a failed check says: its own last lines, then what to do. */
export function failureText({check, output}) {
  const lines = output.split("\n").filter(line => line.trim());
  const shown = lines.slice(-40);
  return [
    "", `== ${check.id}: ${check.what}`, `$ ${check.folder ? `cd ${check.folder} && ` : ""}${check.command}`,
    ...(lines.length > shown.length ? [`(the last ${shown.length} of ${lines.length} lines)`] : []), ...shown,
    `What to do: ${check.fix}`,
  ].join("\n");
}

const exec = check => new Promise(resolve => {
  const child = spawn("bash", ["-eo", "pipefail", "-c", check.command], {cwd: path.join(repoRoot, check.folder ?? ""), stdio: ["ignore", "pipe", "pipe"]});
  let output = "";
  child.stdout.on("data", data => (output += data));
  child.stderr.on("data", data => (output += data));
  child.on("error", error => resolve({status: 1, output: error.message}));
  child.on("close", status => resolve({status: status ?? 1, output}));
});

async function main(argv) {
  const unknown = argv.filter(name => name !== "--list" && !CHECKS.some(check => check.id === name));
  if (unknown.length) {
    console.error(`No check named ${unknown.join(", ")}. There are: ${CHECKS.map(check => check.id).join(", ")}.`);
    return 64;
  }
  const names = argv.filter(name => name !== "--list");
  const checks = names.length ? CHECKS.filter(check => names.includes(check.id)) : CHECKS;
  if (argv.includes("--list")) {
    for (const check of checks) console.log(`${check.id}: ${check.what}\n  ${check.command}`);
    return 0;
  }
  const problem = usePinnedToolchain();
  if (problem) {
    console.error(problem);
    return 1;
  }
  const started = Date.now();
  // The first three read every file of their kind, with up to 3 GB each.
  const room = Math.floor(os.freemem() / 3e9);
  const failed = await runChecks(checks, {exec, atOnce: Math.max(1, Math.min(3, os.availableParallelism() - 1, room))});
  for (const failure of failed) console.error(failureText(failure));
  console.log(`\n${checks.length - failed.length} of ${checks.length} checks passed in ${Math.round((Date.now() - started) / 1000)} s.`);
  return failed.length ? 1 : 0;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) process.exitCode = await main(process.argv.slice(2));
