#!/usr/bin/env node
/**
 * The one list of what is switched on and what is not
 * (tool/firebase/feature_states.json), and the check that keeps it true.
 *
 *   node tool/firebase/feature_states.mjs                 the list, by state
 *   node tool/firebase/feature_states.mjs --check         against this checkout
 *   node tool/firebase/feature_states.mjs --live prod     against production
 *
 * --check runs on every change. It refuses a feature switch, a sleeping
 * Function, a hard-coded off value, a backend action no screen calls or code
 * marked `@feature <id>` that the list doesn't explain. --live also reports reviews that are overdue. It
 * reads names and switch values only. The daily workflow (feature-states.yml)
 * runs it with --issue, which keeps one GitHub issue in step: opened on the
 * first finding, updated while any remain, closed when none do.
 */

import {execFileSync, spawnSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import {fileURLToPath} from "node:url";

import {githubIssueApi, keepIssue} from "../lib/github_issues.mjs";
import {listFirebaseFunctionExports, readDormantFirebaseFunctionTargets} from
  "./list_firebase_function_targets.mjs";
import {readFirebaseProjectAliases} from "../lib/firebase_project.mjs";

const defaultRepoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
export const listPath = "tool/firebase/feature_states.json";
const policyPath = "tool/firebase/environment_difference_policy.json";

export const states = Object.freeze(["on", "test", "off", "unfinished", "parked"]);
const audiences = new Set(["everyone", "guests", "hosts", "planners", "staff"]);
const waitingOn = new Set(["engineering", "owner", "provider", "legal", "organizer", "nobody"]);
const gateKinds = new Set(["param", "remote-config", "function", "callable", "constant"]);
const isoDate = /^20[0-9]{2}-(?:0[1-9]|1[0-2])-(?:0[1-9]|[12][0-9]|3[01])$/u;
const skippedSource = /(?:^|\/)(?:test|tests|test_support|generated|__fixtures__|integration_test)\/|\.(?:test|stories|g|freezed)\.|\.d\.ts$/u;

const listTracked = (repoRoot, roots) => execFileSync("git",
  ["ls-files", "-co", "--exclude-standard", "--", ...roots],
  {cwd: repoRoot, encoding: "utf8", maxBuffer: 1e8})
  .split("\n").filter((file) => /\.(?:dart|tsx?|mjs)$/u.test(file) && !skippedSource.test(file) &&
    fs.existsSync(path.join(repoRoot, file)));

/** Module-level `const somethingEnabled = false`: a feature off in every environment. */
export function hardCodedOff(sources) {
  const pattern = /^(?:export )?(?: {2}static )?(?:const|let|final|var) (?:bool )?(\w*(?:enabled|open|live)\w*)(?::[^=\n]+)? = false;/gimu;
  return Object.entries(sources).flatMap(([file, text]) =>
    [...text.matchAll(pattern)].map((match) => `${file}#${match[1]}`)).sort();
}

const background = /\bon(?:Schedule|Document|Request|Task|Message|Object|CustomEvent|Queue)|[tT]rigger|[sS]chedule|before(?:User|SignIn)/u;

/**
 * Deployed actions whose name appears in no app, website, Admin or operations
 * source. Everything that isn't declared as a job, a trigger or a web request
 * counts, however the file wraps it. An action only an assistant can reach is
 * reported too: no person has a screen for it.
 */
export function callablesWithoutClient({clientSources, exports, functionSources}) {
  const words = new Set();
  for (const text of Object.values(clientSources)) {
    for (const word of text.match(/[A-Za-z][A-Za-z0-9]{5,}/gu) ?? []) words.add(word);
  }
  const all = Object.values(functionSources).join("\n");
  const declared = new Map([...all.matchAll(/export (?:const|function) (\w+)\b([^;]{0,220})/gsu)]
    .map((match) => [match[1], match[2]]));
  return exports.filter((name) => !words.has(name) && declared.has(name) && !background.test(declared.get(name))).sort();
}

/** Feature ids code is kept for: `@feature <id>` in a comment, with the first file that says so. */
export function keptForFeatures(sources) {
  const kept = {};
  for (const [file, text] of Object.entries(sources)) {
    for (const [, id] of text.matchAll(/@feature\b[ \t]*([\w-]*)/gu)) kept[id || "(no id)"] ??= file;
  }
  return kept;
}

export function loadFeatureState(repoRoot = defaultRepoRoot) {
  const read = (file) => fs.readFileSync(path.join(repoRoot, file), "utf8");
  const readAll = (roots) => Object.fromEntries(
    listTracked(repoRoot, roots).map((file) => [file, read(file)]));
  const functionSources = readAll(["functions/src"]);
  const clientSources = readAll(["apps", "packages", "website", "admin", "operations/src"]);
  const policy = JSON.parse(read(policyPath));
  const bare = (name) => String(name).replace(/^functions:/u, "");
  const exports = [...listFirebaseFunctionExports(repoRoot)].map(bare);
  return {
    list: JSON.parse(read(listPath)),
    switches: Object.entries(policy.switches)
      .filter(([, entry]) => entry.class === "feature-gate").map(([name]) => name),
    dormant: [...readDormantFirebaseFunctionTargets(repoRoot)].map(bare),
    exports,
    hardCodedOff: hardCodedOff({...functionSources, ...clientSources}),
    keptFor: keptForFeatures({...functionSources, ...clientSources}),
    withoutClient: callablesWithoutClient({clientSources, exports, functionSources}),
    readFile: (file) => {
      const target = path.join(repoRoot, file);
      return fs.existsSync(target) ? fs.statSync(target).isDirectory() ? "" : fs.readFileSync(target, "utf8") : null;
    },
  };
}

function splitGate(gate) {
  const [, kind, name] = /^([a-z-]+):(.+)$/u.exec(gate) ?? [];
  return {kind, name};
}

/** The literal true or false a source file gives a name, or null. */
export function constantValue(text, name) {
  const match = new RegExp(`(?:^|[\\s({,])${name}(?::[^=\\n,]+ =| =|:) (true|false)\\b`, "mu").exec(text ?? "");
  return match ? match[1] === "true" : null;
}

export function evaluateFeatureStates(state) {
  const {list} = state;
  const violations = [];
  if (list?.version !== 1 || !Array.isArray(list.features) || typeof list.notFeatures !== "object") {
    return {ok: false, violations: [`${listPath} must be version 1 with features and notFeatures.`]};
  }
  const gated = new Map();
  const ids = new Set();
  const dormant = new Set(state.dormant);
  for (const entry of list.features) {
    const fail = (text) => violations.push(`${entry.id ?? "(no id)"}: ${text}`);
    if (!/^[a-z][a-z0-9-]+$/u.test(entry.id ?? "") || ids.has(entry.id)) fail("needs its own lower-case id.");
    ids.add(entry.id);
    if (!entry.title?.trim()) fail("needs a title that says what people get.");
    if (!audiences.has(entry.for)) fail(`\`for\` must be one of ${[...audiences].join(", ")}.`);
    if (!states.includes(entry.state)) fail(`state must be one of ${states.join(", ")}.`);
    if (entry.state !== "on") {
      if (!entry.why?.trim()) fail("say why it isn't on.");
      if (!entry.next?.trim()) fail("say what happens next.");
      if (!waitingOn.has(entry.waitingOn)) fail(`waitingOn must be one of ${[...waitingOn].join(", ")}.`);
      if (!isoDate.test(entry.review ?? "")) fail("needs a review date (YYYY-MM-DD).");
    }
    if (!(entry.gates?.length || entry.code)) fail("needs its gates, or the code it lives in.");
    if (entry.code && state.readFile(entry.code) === null) fail(`${entry.code} doesn't exist.`);
    for (const gate of entry.gates ?? []) {
      const {kind, name} = splitGate(gate);
      if (!gateKinds.has(kind)) {
        fail(`${gate} isn't a known gate.`);
        continue;
      }
      if (gated.has(gate)) fail(`${gate} is already listed by ${gated.get(gate)}.`);
      gated.set(gate, entry.id);
      if (["param", "remote-config"].includes(kind) && !state.switches.includes(name)) {
        fail(`${name} isn't a feature switch in ${policyPath}.`);
      }
      if (["function", "callable"].includes(kind) && !state.exports.includes(name)) {
        fail(`${name} isn't a deployed Function.`);
      }
      if (kind === "function" && dormant.has(name) === (entry.state === "on")) {
        fail(dormant.has(name) ? `listed as on, but ${name} is never released.` :
          `${name} is released now; update the state.`);
      }
      if (kind === "callable" && !state.withoutClient.includes(name)) {
        fail(`a screen calls ${name} now; update the entry.`);
      }
      if (kind === "constant") {
        const [file, constant] = name.split("#");
        const value = constantValue(state.readFile(file), constant);
        if (value === null) fail(`${file} no longer sets ${constant} to true or false.`);
        else if (value !== (entry.state === "on")) {
          fail(`${constant} is ${value} in ${file}, but the list says ${entry.state}.`);
        }
      }
    }
  }
  const need = (found, kinds, text) => {
    for (const name of found) {
      if (!kinds.some((kind) => gated.has(`${kind}:${name}`))) violations.push(`${name}: ${text}`);
    }
  };
  for (const [name, reason] of Object.entries(list.notFeatures)) {
    if (![...state.switches, ...state.withoutClient].includes(name) || !reason?.trim()) {
      violations.push(`${name}: notFeatures needs a real switch, or a backend action no screen calls, and a reason.`);
    }
  }
  const add = `add it to ${listPath}.`;
  need(state.switches.filter((name) => !(name in list.notFeatures)), ["param", "remote-config"],
    `a switch no feature explains; ${add}`);
  need(state.dormant, ["function"], `a Function that is never released; ${add}`);
  need(state.hardCodedOff, ["constant"], `a feature off in the code; ${add}`);
  need(state.withoutClient.filter((name) => !(name in list.notFeatures)), ["callable"], `a backend action no screen calls; ${add}`);
  for (const [id, file] of Object.entries(state.keptFor)) {
    const entry = list.features.find((candidate) => candidate.id === id);
    if (!entry) violations.push(`${id}: ${file} keeps unused code for it; ${add}`);
    else if (entry.state === "on") violations.push(`${id}: it is on, so ${file} no longer needs its @feature mark.`);
  }
  return {ok: violations.length === 0, violations};
}

const truthy = (value) => {
  const text = String(value ?? "").trim().toLowerCase();
  return !["", "false", "off", "none", "disabled"].includes(text);
};

/** Where production and the list disagree, and reviews that are overdue. */
export function compareLive({functions, list, now = new Date(), variables}) {
  const findings = [];
  const today = now.toISOString().slice(0, 10);
  for (const entry of list.features) {
    if (entry.state !== "on" && entry.review < today) {
      findings.push(`${entry.title}: its review was due ${entry.review}. ${entry.next}`);
    }
    for (const gate of entry.gates ?? []) {
      const {kind, name} = splitGate(gate);
      if (kind === "param" && variables) {
        const value = variables[name];
        const live = entry.state === "test" ? String(value) !== "live" && truthy(value) : truthy(value);
        // An unfinished or waiting feature may already hold its account ids.
        if (live !== (entry.state === "on" || entry.state === "test")) {
          findings.push(`${entry.title}: listed as ${entry.state}, but ${name} says ${truthy(value) ? "on" : "off"} in production.`);
        }
      }
      if (kind === "function" && functions && functions.has(name) !== (entry.state === "on")) {
        findings.push(`${entry.title}: listed as ${entry.state}, but ${name} is ${functions.has(name) ? "" : "not "}deployed.`);
      }
    }
  }
  return findings;
}

export function formatList(list) {
  const headings = {on: "On", test: "In test mode", off: "Off, waiting on something",
    unfinished: "Built, but the last step is missing", parked: "Off for now"};
  return states.map((name) => {
    const rows = list.features.filter((entry) => entry.state === name);
    return [`${headings[name]} (${rows.length})`, ...rows.map((entry) => name === "on" ?
      `  - ${entry.title}` :
      `  - ${entry.title}\n      ${entry.why} ${entry.next} [${entry.waitingOn}, review ${entry.review}]`)].join("\n");
  }).join("\n\n");
}

function run(command, args, input) {
  const result = spawnSync(command, args, {encoding: "utf8", input, maxBuffer: 1e8, timeout: 180_000});
  if (result.status !== 0) throw new Error(result.stderr || `${command} ${args[0]} failed`);
  return result.stdout;
}

function readLive(env, repoRoot) {
  const readJson = (file) => JSON.parse(fs.readFileSync(path.join(repoRoot, file), "utf8"));
  const projectId = readFirebaseProjectAliases(path.join(repoRoot, ".firebaserc"))[env];
  if (!projectId) throw new Error(`.firebaserc has no project for ${env}.`);
  // CI passes the job's own variables; a person's checkout asks GitHub.
  const variables = process.env.FEATURE_STATE_VARIABLES ? JSON.parse(process.env.FEATURE_STATE_VARIABLES) :
    Object.fromEntries(JSON.parse(run("gh", ["variable", "list", "--env", env, "--json", "name,value"]))
      .map(({name, value}) => [name, value]));
  const functions = JSON.parse(run("gcloud", ["functions", "list", "--v2", "--regions=-",
    `--project=${projectId}`, "--format=json(name)", "--quiet"]));
  return {
    functions: new Set(functions.map(({name}) => name.split("/").at(-1))),
    // Some switches are built into the apps instead of set on the backend.
    variables: {...readJson(`tool/env/dart_defines/${env}.json`), ...variables},
  };
}

export const issueTitle = "What is on and off needs a look";

/** The text of the one open issue about the list, or null when it can close. */
export function issueBody(findings) {
  if (!findings.length) return null;
  return ["The on/off list disagrees with production, or a review is overdue:", "",
    ...findings.map((finding) => `- ${finding}`), "",
    `Update \`${listPath}\` in the change that fixes each one.`].join("\n");
}

function main(argv) {
  const [mode, value] = argv;
  if (mode === undefined) {
    const list = JSON.parse(fs.readFileSync(path.join(defaultRepoRoot, listPath), "utf8"));
    console.log(formatList(list));
    return 0;
  }
  if (mode === "--check" && argv.length === 1) {
    const state = loadFeatureState();
    const {ok, violations} = evaluateFeatureStates(state);
    console.log(ok ? `Every one of ${state.list.features.length} features says whether it is on.` :
      violations.map((violation) => `- ${violation}`).join("\n"));
    return ok ? 0 : 1;
  }
  const wantsIssue = argv[2] === "--issue";
  if (mode === "--live" && ["dev", "prod"].includes(value) && argv.length === (wantsIssue ? 3 : 2)) {
    const list = JSON.parse(fs.readFileSync(path.join(defaultRepoRoot, listPath), "utf8"));
    const findings = compareLive({...readLive(value, defaultRepoRoot), list});
    console.log(findings.length ? findings.map((finding) => `- ${finding}`).join("\n") :
      `The on/off list matches ${value}, and no review is overdue.`);
    if (wantsIssue) {
      const api = githubIssueApi((args, input) => run("gh", args, input), process.env.GITHUB_REPOSITORY);
      console.log(`Issue: ${keepIssue(api, {title: issueTitle, body: issueBody(findings)})}.`);
      return 0;
    }
    return findings.length ? 1 : 0;
  }
  console.error("Usage: node tool/firebase/feature_states.mjs [--check | --live dev|prod [--issue]]");
  return 64;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = main(process.argv.slice(2));
}
