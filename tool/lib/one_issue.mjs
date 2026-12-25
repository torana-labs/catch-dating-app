// Keeps one GitHub issue in step with a check: opened on the first finding,
// updated while the findings change, closed when none are left. For checks that
// run on a schedule from GitHub Actions, as github-actions[bot].
import {execFileSync} from "node:child_process";

/** What to do with the one open issue. `body` is null when there is nothing to report. */
export function decideIssue({body, openIssue}) {
  if (body === null) return openIssue ? {action: "close", number: openIssue.number} : {action: "none"};
  if (!openIssue) return {action: "open", body};
  return openIssue.body?.trim() === body.trim() ? {action: "none"} : {action: "update", body, number: openIssue.number};
}

const runGh = (args, input) => execFileSync("gh", args, {encoding: "utf8", input});
const issuesPath = () => `repos/${process.env.GITHUB_REPOSITORY}/issues`;

/** The open issue with this title, or null. Needs GH_TOKEN and GITHUB_REPOSITORY. */
export function findIssue({title, gh = runGh}) {
  return JSON.parse(gh(["api", `${issuesPath()}?state=open&creator=github-actions%5Bbot%5D&per_page=100`]))
    .find((issue) => issue.title === title && !issue.pull_request) ?? null;
}

/** Opens, updates or closes the issue with this title. Needs GH_TOKEN and GITHUB_REPOSITORY. */
export function keepIssue({title, body, gh = runGh}) {
  const issues = issuesPath();
  const openIssue = findIssue({title, gh});
  const decided = decideIssue({body, openIssue});
  if (decided.action === "open") gh(["api", "-X", "POST", issues, "-f", `title=${title}`, "-F", "body=@-"], body);
  if (decided.action === "update") gh(["api", "-X", "PATCH", `${issues}/${decided.number}`, "-F", "body=@-"], body);
  if (decided.action === "close") gh(["api", "-X", "PATCH", `${issues}/${decided.number}`, "-f", "state=closed"]);
  return decided.action;
}
