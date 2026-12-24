#!/usr/bin/env node
// STR-10 (issue #2532): every callable states who may call it. The only way to
// build one is callable() or a sibling in
// functions/src/platform/callables/callable.ts, whose policy argument is
// required, so this check refuses `onCall` anywhere else in functions/src.
// functions/test/callable-app-check.test.cjs then loads every Function and
// matches each callable to its policy by name.
import fs from "node:fs";
import path from "node:path";
import {pathToFileURL} from "node:url";
import {repoRoot} from "../lib/repo_paths.mjs";

const SOURCE = "functions/src";
const WRAPPER = "functions/src/platform/callables/callable.ts";

// The last callables without a policy, in files two open pull requests are
// changing. Both checks compare this list exactly, so nothing can join it
// unnoticed, and it goes with the last of them.
export const waiting = {
  "functions/src/commands/createPromotionKit.ts": ["createPromotionKit"],
  "functions/src/demoOps/suvbot.ts":
    ["listSuvbotDemoActions", "requestSuvbotDemoOperation"],
  "functions/src/events/inviteLinks.ts": [
    "createAttendeeInviteLink", "createEventInviteLink", "disableEventInviteLink",
    "getEventInviteLinkToken", "recordEventInviteLinkOpen", "recordEventShareIntent",
    "resolveEventInviteLanding"],
  "functions/src/organizers/organizerCampaigns.ts":
    ["cancelOrganizerCampaign", "getOrganizerCampaignReport"],
  "functions/src/safety/wiring/accountDeletion.ts": ["requestAccountDeletion"],
};

function sourceFiles(root) {
  return fs.globSync(`${SOURCE}/**/*.ts`, {cwd: root})
    .map((file) => file.split(path.sep).join("/"))
    .filter((file) => file !== WRAPPER && !file.endsWith(".test.ts") &&
      !/\/(generated|testing)\//u.test(file))
    .sort();
}

function stripComments(source) {
  return source.replace(/\/\*[\s\S]*?\*\//gu, (m) => m.replace(/[^\n]/gu, " "))
    .replace(/(^|[^:"'`])\/\/[^\n]*/gu, (m, lead) => lead + " ".repeat(m.length - lead.length));
}

/**
 * Where one file reaches for onCall, under any alias or namespace.
 * @param {string} file Repo path.
 * @param {string} source File text.
 * @return {string|null} The problem, or null.
 */
export function rawCallableProblem(file, source) {
  const code = stripComments(source);
  const raw = /\bonCall\b/u.exec(code);
  return raw && `${file}:${code.slice(0, raw.index).split("\n").length} uses onCall; ` +
    `build the callable with callable() from ${WRAPPER} and a policy from policies.ts (STR-10, #2532).`;
}

export function rawCallableProblems(root = repoRoot) {
  return sourceFiles(root).map((file) => {
    const problem = rawCallableProblem(file, fs.readFileSync(path.join(root, file), "utf8"));
    if (!waiting[file]) return problem;
    return problem ? null : `${file} has no raw callable left; take it out of "waiting".`;
  }).filter(Boolean);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const problems = rawCallableProblems();
  for (const problem of problems) console.error(`- ${problem}`);
  if (problems.length) process.exitCode = 1;
  else console.log(`Callable policy: every callable names who may call it, except ${
    Object.values(waiting).flat().length} waiting for open pull requests.`);
}
