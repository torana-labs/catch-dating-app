#!/usr/bin/env node
// Keeps the public link redirect's request log out of a log sink. A request
// entry holds the full address, so it would keep a working link, the caller's
// IP address and their browser long after the link's own records are deleted.
//
// Only request entries are left out. What the redirect logs itself (failed
// lookups, opens it couldn't record) names no link and still reaches the
// sink, so the alerts on it still work.
//
// Without --apply it prints the change and changes nothing.
import {execFileSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {isDeepStrictEqual} from "node:util";
import {fileURLToPath} from "node:url";
import {assertProdWriteAllowed, resolveFirebaseProjectId} from
  "../lib/firebase_project.mjs";

export const EXCLUSION_NAME = "site-link-requests";
// openLink, and openOutreachLink until nothing routes to it.
export const EXCLUSION_FILTER = "resource.type=\"cloud_run_revision\" AND " +
  "resource.labels.service_name=(\"openlink\" OR \"openoutreachlink\") AND " +
  "log_id(\"run.googleapis.com/requests\")";
const EXCLUSION_DESCRIPTION = "Public link redirect request log";
const COUNT_LIMIT = 1000;

const usage = `Usage: node tool/firebase/link_log_exclusion.mjs --env dev|prod --sink <name>
  [--action add|remove|count]  add (default), remove, or count what the sink's
                               log bucket still holds from the last --minutes
  [--minutes <1-1440>]         for count; default 60
  [--save <new file>]          where --apply keeps the sink's settings first;
                               a path outside any Git checkout
  [--apply]                    make the change; otherwise only show it
  [--allow-prod]               required with --apply on prod`;

const values = {"--env": "env", "--sink": "sink", "--action": "action",
  "--minutes": "minutes", "--save": "save"};

/**
 * The saved settings name the sink, so they must never be committed. Follows
 * symlinks, then looks for a Git checkout in every folder above the file: that
 * covers this repository, its other worktrees and any other one.
 */
export function assertOutsideGit(file) {
  let folder;
  try {
    folder = fs.realpathSync(path.dirname(path.resolve(file)));
  } catch {
    throw new Error("The folder for --save doesn't exist.");
  }
  for (let above = folder; ; above = path.dirname(above)) {
    if (fs.existsSync(path.join(above, ".git"))) {
      throw new Error("--save must be outside any Git checkout, so the " +
        "sink's settings can't be committed.");
    }
    if (above === path.dirname(above)) return;
  }
}

export function parseArgs(argv) {
  const args = {action: "add", minutes: 60, apply: false, allowProd: false};
  const seen = new Set();
  for (let index = 0; index < argv.length; index++) {
    const flag = argv[index];
    if (seen.has(flag)) throw new Error(`Repeated argument: ${flag}`);
    seen.add(flag);
    if (flag === "--apply") args.apply = true;
    else if (flag === "--allow-prod") args.allowProd = true;
    else if (Object.hasOwn(values, flag)) {
      const value = argv[++index];
      if (!value || value.startsWith("--")) {
        throw new Error(`A value is required for ${flag}.`);
      }
      args[values[flag]] = value;
    } else throw new Error(`Unknown argument: ${flag}`);
  }
  if (!["dev", "prod"].includes(args.env)) {
    throw new Error("Use an explicit --env dev|prod.");
  }
  if (!/^[A-Za-z0-9_.-]{1,100}$/u.test(args.sink ?? "")) {
    throw new Error("Name the log sink with --sink.");
  }
  if (!["add", "remove", "count"].includes(args.action)) {
    throw new Error("--action is add, remove or count.");
  }
  args.minutes = Number(args.minutes);
  if (!Number.isInteger(args.minutes) || args.minutes < 1 ||
      args.minutes > 1440) {
    throw new Error("--minutes is a whole number from 1 to 1440.");
  }
  if (args.action === "count" && args.apply) {
    throw new Error("Counting changes nothing, so it takes no --apply.");
  }
  if (args.apply && !args.save) {
    throw new Error("--apply needs --save, to keep the sink's settings first.");
  }
  if (args.save) assertOutsideGit(args.save);
  assertProdWriteAllowed({env: args.env, apply: args.apply,
    allowProd: args.allowProd, action: "change a log sink in"});
  return args;
}

/** A sink without the time stamps every update changes. */
function settings(sink) {
  const {updateTime: _updateTime, ...rest} = sink;
  return {...rest, exclusions: (rest.exclusions ?? []).map(
    ({createTime: _created, updateTime: _updated, ...entry}) => entry)};
}

/** The gcloud arguments that make a change, or null when there is none. */
export function planChange(sink, action) {
  const ours = (sink.exclusions ?? []).find(
    (entry) => entry.name === EXCLUSION_NAME);
  if (action === "remove") {
    return ours ? [`--remove-exclusions=${EXCLUSION_NAME}`] : null;
  }
  if (!ours) {
    return [`--add-exclusion=name=${EXCLUSION_NAME},` +
      `description=${EXCLUSION_DESCRIPTION},filter=${EXCLUSION_FILTER}`];
  }
  if (ours.filter === EXCLUSION_FILTER && !ours.disabled) return null;
  throw new Error(`The sink already has a different ${EXCLUSION_NAME} ` +
    "exclusion. Remove it first, then add this one.");
}

/** What the sink should be afterwards; everything else stays as it was. */
export function expectedAfter(sink, action) {
  const before = settings(sink);
  const others = before.exclusions.filter(
    (entry) => entry.name !== EXCLUSION_NAME);
  return {...before, exclusions: action === "remove" ? others : [...others,
    {name: EXCLUSION_NAME, description: EXCLUSION_DESCRIPTION,
      filter: EXCLUSION_FILTER}]};
}

/** The log bucket a sink writes to, from its destination. */
export function sinkBucket(destination) {
  const match = /^logging\.googleapis\.com\/projects\/([^/]+)\/locations\/([^/]+)\/buckets\/([^/]+)$/u
    .exec(destination ?? "");
  if (!match) throw new Error("This sink doesn't write to a log bucket.");
  return {project: match[1], location: match[2], bucket: match[3]};
}

const byName = (exclusions) => [...exclusions].sort(
  (a, b) => a.name.localeCompare(b.name));
const sameSettings = (a, b) => isDeepStrictEqual(
  {...a, exclusions: byName(a.exclusions)},
  {...b, exclusions: byName(b.exclusions)});
const shellQuoted = (part) => /^[\w@%+=:,./-]+$/u.test(part) ? part :
  `'${part.replaceAll("'", "'\\''")}'`;

export function run(args, {gcloud, writeNew, log, projectId}) {
  const read = () => JSON.parse(gcloud(["logging", "sinks", "describe",
    args.sink, `--project=${projectId}`, "--format=json"]));
  const sink = read();

  if (args.action === "count") {
    const {project, location, bucket} = sinkBucket(sink.destination);
    // Only ids are asked for: a request's address is never printed.
    const ids = gcloud(["logging", "read", EXCLUSION_FILTER,
      `--project=${project}`, `--location=${location}`, `--bucket=${bucket}`,
      "--view=_AllLogs", `--freshness=${args.minutes}m`,
      `--limit=${COUNT_LIMIT}`, "--format=value(insertId)"])
      .split("\n").filter(Boolean).length;
    log(`${ids === COUNT_LIMIT ? `At least ${ids}` : ids} redirect request ` +
      `entries from the last ${args.minutes} minutes.`);
    return {changed: false, count: ids};
  }

  const change = planChange(sink, args.action);
  if (!change) {
    log(args.action === "add" ? "Already left out. Nothing to change." :
      "Not left out. Nothing to change.");
    return {changed: false};
  }
  const command = ["logging", "sinks", "update", args.sink, ...change,
    `--project=${projectId}`];
  const undo = `node tool/firebase/link_log_exclusion.mjs --env ${args.env} ` +
    `--sink ${args.sink} --action ${args.action === "add" ? "remove" : "add"}` +
    ` --save <new file outside the repo> --apply${args.env === "prod" ? " --allow-prod" : ""}`;
  log(`Exclusions now: ${(sink.exclusions ?? []).map((entry) => entry.name)
    .join(", ") || "none"}`);
  log(`${args.action === "add" ? "Adds" : "Removes"} ${EXCLUSION_NAME}: ` +
    EXCLUSION_FILTER);
  log(`Command: ${["gcloud", ...command].map(shellQuoted).join(" ")}`);
  log(`Undo: ${undo}`);
  if (!args.apply) {
    log("Dry run. Nothing changed.");
    return {changed: false};
  }
  writeNew(args.save, `${JSON.stringify(sink, null, 2)}\n`);
  log(`Saved the current settings to ${args.save}`);
  gcloud(command);
  if (!sameSettings(settings(read()), expectedAfter(sink, args.action))) {
    throw new Error("The sink isn't what was expected after the change. " +
      `Compare it with ${args.save}. To undo: ${undo}`);
  }
  log("Done. Only this exclusion changed.");
  return {changed: true};
}

if (process.argv[1] &&
    path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const argv = process.argv.slice(2);
  if (argv.length === 0 || argv.includes("--help")) {
    console.log(usage);
  } else {
    try {
      const args = parseArgs(argv);
      run(args, {
        projectId: resolveFirebaseProjectId({env: args.env}),
        gcloud: (command) => execFileSync("gcloud", [...command, "--quiet"],
          {encoding: "utf8", stdio: ["ignore", "pipe", "pipe"]}),
        // "wx" refuses to replace an earlier copy; only the owner can read it.
        writeNew: (file, text) => fs.writeFileSync(file, text,
          {flag: "wx", mode: 0o600}),
        log: console.log,
      });
    } catch (error) {
      console.error(error.message);
      process.exitCode = 1;
    }
  }
}
