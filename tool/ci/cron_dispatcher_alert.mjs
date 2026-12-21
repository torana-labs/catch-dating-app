// One open alert while the on-time cron dispatcher is silent (#2651), not one
// per run.
//
// The Cloudflare Worker in infra/cron-dispatcher dispatches the Scheduled run
// watchdog every hour at :47, and the watchdog titles that run "Scheduled run
// watchdog (scheduled)". Each watchdog wake runs this step after its own
// check. When no such run was created in the last 2 hours, the Worker is down,
// undeployed or its GitHub token no longer works, and the time-sensitive
// schedules fall back to GitHub's late `schedule` runs. The watchdog's per-run
// reports never said so: from 14 to 21 Dec 2026 the Worker dispatched nothing,
// and every night looked like a GitHub delay.
//
// While it is silent, this keeps exactly one open issue, opened by the Actions
// bot through openIssueOnce (tool/lib/github_issues.mjs, one open issue per
// title even across parallel runs). A later silent run leaves it alone. The
// first run that sees an on-time dispatch closes it with one comment. A runs
// listing that fails only warns, so a GitHub blip neither opens nor closes the
// alert. The step fails only when the alert itself cannot be read or written,
// so a down Worker keeps the watchdog green.
//
// A watchdog run dispatched by hand with dry_run off carries the same title,
// so it stands in for the Worker for 2 hours; a dry run never does.
import {execFileSync} from "node:child_process";
import {fileURLToPath} from "node:url";
import {githubIssueApi, oldestOpen, openIssueOnce} from "../lib/github_issues.mjs";
import {isOnTimeDispatch, scheduledTitle} from "./scheduled_dispatch_gate.mjs";

/** The watchdog's workflow file and name; the Worker dispatches it hourly. */
export const WATCHDOG_WORKFLOW = "cron-watchdog.yml";
export const WATCHDOG_NAME = "Scheduled run watchdog";

/** How long without an on-time watchdog dispatch counts as silent: two missed hourly wakes. */
export const SILENCE_HOURS = 2;

export const alertTitle = "On-time cron dispatcher is silent";

export function alertBody({from, runUrl}) {
  return [
    `No \`${WATCHDOG_WORKFLOW}\` run titled "${scheduledTitle(WATCHDOG_NAME)}" was created since ${from}. ` +
      "The Cloudflare Worker `catch-cron-dispatcher` (`infra/cron-dispatcher`) dispatches one every hour at :47, " +
      "so it has stopped dispatching. Until it is back, Data Validation, Deploy backend, Mobile Beta and the daily " +
      "reports start from GitHub's late `schedule` fallback, hours after their cron.",
    "",
    "Fix it in Cloudflare (owner only; `infra/cron-dispatcher/README.md`, \"Owner setup\"):",
    "",
    "- Workers & Pages has no `catch-cron-dispatcher`: deploy it and store the token (setup steps 1-4).",
    "- Its Logs show `Failed <file> on main (401)`, or that `GITHUB_DISPATCH_TOKEN` is not set: store a new token " +
      "(steps 1 and 4).",
    "- They show 403 or 404: the token needs Actions: Read and write on this repository, or is waiting for " +
      "organization approval.",
    "",
    "The first watchdog run that sees an on-time dispatch closes this issue.",
    "",
    `Dispatcher history: #2651. Found by ${runUrl}.`,
    "",
    "This issue is never commented on per run.",
  ].join("\n");
}

/** Whether any of the watchdog's runs is an on-time dispatch created from `from` (milliseconds) on. */
export const dispatcherHeard = (runs, from) =>
  runs.some((run) => isOnTimeDispatch(run, scheduledTitle(WATCHDOG_NAME), from));

/** The start of the silence window for a run at `now` (milliseconds). */
export const windowStart = (now) => now - SILENCE_HOURS * 60 * 60 * 1000;

/**
 * Applies one run's view to the alert. `runs` is null when the listing failed.
 * Returns what it did, for the log and the tests.
 */
export function settleAlert(api, {runs, from, runUrl}) {
  const open = oldestOpen(api.listOpen(), alertTitle);
  if (runs == null) return {action: "none", issue: open?.number ?? null};
  if (dispatcherHeard(runs, from)) {
    if (!open) return {action: "none", issue: null};
    api.comment(open.number, `The on-time dispatcher started the watchdog again (${runUrl}). Closing.`);
    api.close(open.number, "completed");
    return {action: "closed", issue: open.number};
  }
  let action = "opened";
  const {number} = openIssueOnce(api, {title: alertTitle, body: alertBody({from: new Date(from).toISOString(), runUrl}),
    onExisting: () => {
      action = "kept";
    }});
  return {action, issue: number};
}

function main() {
  const {GITHUB_REPOSITORY: repository, GITHUB_SERVER_URL: server = "https://github.com", GITHUB_RUN_ID: run} = process.env;
  if (!repository || !run) throw new Error("cron_dispatcher_alert.mjs runs in GitHub Actions (GITHUB_REPOSITORY, GITHUB_RUN_ID)");
  const dryRun = process.argv.includes("--dry-run");
  const gh = (args, input) => execFileSync("gh", args, {input, encoding: "utf8"});
  const from = windowStart(Date.now());
  let runs = null;
  try {
    runs = JSON.parse(gh(["api", "-H", "Cache-Control: no-cache", `repos/${repository}/actions/workflows/${WATCHDOG_WORKFLOW}` +
      `/runs?event=workflow_dispatch&created=%3E%3D${new Date(from).toISOString()}&per_page=100`])).workflow_runs ?? [];
  } catch (error) {
    console.log(`::warning title=Cron dispatcher::Could not list the watchdog's runs, so the alert is left as it is: ${error.message}`);
  }
  if (dryRun) {
    const heard = runs == null ? "unknown" : dispatcherHeard(runs, from);
    console.log(JSON.stringify({dryRun: true, dispatcherHeard: heard, from: new Date(from).toISOString()}));
    return;
  }
  const settled = settleAlert(githubIssueApi(gh, repository), {runs, from, runUrl: `${server}/${repository}/actions/runs/${run}`});
  if (settled.action === "opened" || settled.action === "kept") {
    console.log(`::warning title=Cron dispatcher::No on-time watchdog dispatch in ${SILENCE_HOURS} hours (issue #${settled.issue}).`);
  }
  console.log(JSON.stringify(settled));
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main();
