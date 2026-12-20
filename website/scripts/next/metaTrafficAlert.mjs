import {execFileSync} from "node:child_process";
import {fileURLToPath} from "node:url";
import {githubIssueApi, oldestOpen, openIssueOnce} from "../../../tool/lib/github_issues.mjs";
import {checkMetaTraffic} from "./metaTrafficCheck.mjs";
/**
 * One open alert while Meta blocks the site's pixel (#2980), not one per run.
 *
 * Website Production Observability runs this every 15 minutes. While Meta's
 * traffic permissions block a brand host, it keeps exactly one open issue,
 * opened by the Actions bot through openIssueOnce (tool/lib/github_issues.mjs,
 * one open issue per title even across parallel runs). A later run that finds
 * the same block leaves that issue alone; if the blocked hosts change, it
 * rewrites the issue body in place. No run comments, opens a second issue or
 * fails, so nobody is paged per run. When Meta lets the pixel run on every
 * brand host again, the run closes the issue with one comment.
 *
 * Meta's configuration not loading is not a block: that run warns and leaves
 * the issue as it is, so a network blip neither opens nor closes the alert.
 * The step fails only when the alert itself cannot be read or written.
 */
export const alertTitle = "Meta Pixel blocked on a brand host";

export function alertBody({failures, runUrl}) {
  return [
    "Meta drops every Pixel event in the browser on these hosts, so no PageView or Lead reaches Events Manager:",
    "",
    ...failures.map(failure => `- ${failure}`),
    "",
    "Fix it in Meta: Events Manager → the dataset → Settings → Traffic permissions → add each host above. " +
      "No code change is needed. The next Website Production Observability run after the change closes this issue.",
    "",
    `Diagnosis and history: #2980. Found by ${runUrl}.`,
    "",
    "This issue is updated in place, never commented on per run.",
  ].join("\n");
}

/** Applies one run's result to the alert. Returns what it did, for the log and the tests. */
export function settleAlert(api, result, {runUrl}) {
  const open = oldestOpen(api.listOpen(), alertTitle);
  if (result.kind === "unavailable") return {action: "none", issue: open?.number ?? null};
  if (result.kind === "allowed") {
    if (!open) return {action: "none", issue: null};
    api.comment(open.number, `Meta lets the pixel run on every brand host again (${runUrl}). Closing.`);
    api.close(open.number, "completed");
    return {action: "closed", issue: open.number};
  }
  const body = alertBody({failures: result.failures, runUrl});
  const blocked = text => text.split("\n").filter(line => line.startsWith("- ")).join("\n");
  let action = "opened";
  const {number} = openIssueOnce(api, {title: alertTitle, body, onExisting: existing => {
    const current = api.get(existing).body ?? "";
    if (blocked(current) === blocked(body)) {action = "kept"; return;}
    api.update(existing, body);
    action = "updated";
  }});
  return {action, issue: number};
}

/** The check's outcome: allowed, blocked (with the messages) or unavailable (Meta did not answer). */
export async function classify(check = checkMetaTraffic) {
  try {
    await check();
    return {kind: "allowed", failures: []};
  } catch (error) {
    const failures = String(error?.message ?? error).split("\n").filter(Boolean);
    return failures.some(failure => failure.startsWith("Meta traffic permissions block") || failure.startsWith("Meta prohibits")) ?
      {kind: "blocked", failures: failures.filter(failure => /^Meta (?:traffic permissions block|prohibits) /u.test(failure))} :
      {kind: "unavailable", failures};
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const {GITHUB_REPOSITORY: repository, GITHUB_SERVER_URL: server = "https://github.com", GITHUB_RUN_ID: run} = process.env;
  if (!repository || !run) throw new Error("metaTrafficAlert.mjs runs in GitHub Actions (GITHUB_REPOSITORY, GITHUB_RUN_ID)");
  const gh = (args, input) => execFileSync("gh", args, {input, encoding: "utf8"});
  const result = await classify();
  const settled = settleAlert(githubIssueApi(gh, repository), result, {runUrl: `${server}/${repository}/actions/runs/${run}`});
  for (const failure of result.failures) console.log(`::warning title=Meta Pixel::${failure}`);
  console.log(JSON.stringify({result: result.kind, ...settled}));
}
