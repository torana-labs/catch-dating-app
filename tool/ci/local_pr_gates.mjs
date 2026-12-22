#!/usr/bin/env node
// Runs, locally and before a PR, the two CI jobs that `verify_local
// --preflight` does not cover: "Semantic checks" (.github/workflows/ci.yml)
// and "Committed Flutter generated outputs are current"
// (.github/workflows/flutter-ci.yml). It reads their steps from the workflow
// files, so the local run and CI cannot drift apart.
//
//   node tool/ci/local_pr_gates.mjs              # both jobs
//   node tool/ci/local_pr_gates.mjs --only semantic|generated
//   node tool/ci/local_pr_gates.mjs --list       # print the plan, run nothing
//
// Each job runs its `run` steps in order with bash -eo pipefail from the repo
// root; a failing step stops its job, and the other job still runs. Steps with
// an `if` (failure-only reports) are skipped. Setup actions the checkout
// already has are skipped, the repo's generate-contracts action runs as the
// commands it wraps, and an action this tool does not know fails
// the plan so a workflow change is noticed. Lock files the pub gets rewrite
// are put back afterwards: CI runs those steps too but never checks them.
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import YAML from "yaml";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");

export const JOBS = {
  semantic: {workflow: ".github/workflows/ci.yml", name: "Semantic checks"},
  generated: {
    workflow: ".github/workflows/flutter-ci.yml",
    name: "Committed Flutter generated outputs are current",
  },
};

// Actions the local checkout already covers, or that only report in CI.
const SKIPPED_ACTIONS = [
  "actions/checkout", "actions/setup-node", "actions/upload-artifact",
  "./.github/actions/load-toolchain", "./.github/actions/install-ripgrep",
  "./.github/actions/setup-flutter",
];
// The repo's own composite actions, as the commands they run (functions
// node_modules is already an install step of the jobs that need it).
const MAPPED_ACTIONS = {
  "./.github/actions/generate-contracts":
    "node tool/contracts/generate_schema_contracts.mjs && node tool/design/generate_catch_ui_barrel.mjs",
};
// Installs a worktree already has; run only when the folder is missing.
const INSTALLS = {
  "npm ci": "node_modules",
  "npm --prefix functions ci --ignore-scripts": "functions/node_modules",
};
// Lock files the jobs' pub gets may rewrite.
const RESTORED_LOCKS = ["pubspec.lock", "widgetbook/pubspec.lock"];

/** The local plan for one job: [{label, command, needs?}] in workflow order. */
export function jobPlan(workflowText, jobName) {
  const workflow = YAML.parse(workflowText);
  const job = Object.values(workflow.jobs ?? {}).find((candidate) => candidate.name === jobName);
  if (!job) throw new Error(`No job named "${jobName}".`);
  const plan = [];
  for (const [index, step] of (job.steps ?? []).entries()) {
    const label = step.name ?? step.uses ?? `step ${index + 1}`;
    if (step.uses) {
      const action = step.uses.split("@")[0];
      if (Object.hasOwn(MAPPED_ACTIONS, action)) plan.push({label, command: MAPPED_ACTIONS[action]});
      else if (!SKIPPED_ACTIONS.includes(action)) {
        throw new Error(`"${jobName}" uses ${action}, which this tool does not know. ` +
          "Map it in tool/ci/local_pr_gates.mjs.");
      }
      continue;
    }
    if (step.if) continue;
    const command = String(step.run ?? "").trim();
    if (!command) continue;
    if (/\$\{\{/u.test(command)) {
      throw new Error(`"${jobName}" step "${label}" uses a GitHub expression; run it by hand.`);
    }
    plan.push(Object.hasOwn(INSTALLS, command) ?
      {label: label === `step ${index + 1}` ? command : label, command, needs: INSTALLS[command]} :
      {label: label === `step ${index + 1}` ? command.split("\n")[0] : label, command});
  }
  return plan;
}

export function parseArgs(argv) {
  const args = {only: null, list: false};
  for (let i = 0; i < argv.length; i += 1) {
    if (argv[i] === "--list") args.list = true;
    else if (argv[i] === "--only") args.only = argv[++i];
    else throw new Error(`Unknown argument: ${argv[i]}`);
  }
  if (args.only !== null && !Object.hasOwn(JOBS, args.only)) {
    throw new Error(`--only takes ${Object.keys(JOBS).join(" or ")}.`);
  }
  return args;
}

/** Runs one job's plan; stops at the first failing step. */
export function runPlan(plan, {exec, exists}) {
  for (const step of plan) {
    if (step.needs && exists(step.needs)) continue;
    const status = exec(step.command);
    if (status !== 0) return {ok: false, failed: step.label, status};
  }
  return {ok: true};
}

function main() {
  const args = parseArgs(process.argv.slice(2));
  const ids = args.only ? [args.only] : Object.keys(JOBS);
  const plans = ids.map((id) => [id, jobPlan(
    fs.readFileSync(path.join(repoRoot, JOBS[id].workflow), "utf8"), JOBS[id].name)]);
  if (args.list) {
    for (const [id, plan] of plans) {
      console.log(`${JOBS[id].name} (${id})`);
      for (const step of plan) console.log(`  - ${step.label}${step.needs ? ` (if ${step.needs} is missing)` : ""}`);
    }
    return 0;
  }
  const cleanLocks = RESTORED_LOCKS.filter((lock) =>
    spawnSync("git", ["diff", "--quiet", "--", lock], {cwd: repoRoot}).status === 0);
  let failed = 0;
  for (const [id, plan] of plans) {
    console.log(`==> ${JOBS[id].name}`);
    const outcome = runPlan(plan, {
      exists: (relative) => fs.existsSync(path.join(repoRoot, relative)),
      exec: (command) => {
        console.log(`$ ${command.split("\n")[0]}${command.includes("\n") ? " …" : ""}`);
        return spawnSync("bash", ["-eo", "pipefail", "-c", command], {cwd: repoRoot, stdio: "inherit"}).status ?? 1;
      },
    });
    if (outcome.ok) console.log(`${JOBS[id].name}: passed`);
    else {
      failed += 1;
      console.log(`${JOBS[id].name}: FAILED at "${outcome.failed}" (exit ${outcome.status})`);
    }
  }
  for (const lock of cleanLocks) {
    if (spawnSync("git", ["diff", "--quiet", "--", lock], {cwd: repoRoot}).status !== 0) {
      spawnSync("git", ["checkout", "--", lock], {cwd: repoRoot});
      console.log(`Put back ${lock}, which a pub get rewrote.`);
    }
  }
  console.log(failed === 0 ? "Local PR gates passed." : `${failed} local PR gate job(s) failed.`);
  return failed === 0 ? 0 : 1;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    process.exitCode = main();
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
