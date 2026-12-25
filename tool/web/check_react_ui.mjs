#!/usr/bin/env node
// Runs the shared ESLint preset on each React surface. Every violation fails:
// ESLint and stylelint would read a suppression file on their own, so one that
// appears here fails too. The website's ESLint list is the last one. It holds
// only what other open pull requests' files still need, it may only shrink
// (check-eslint-suppressions.mjs), and an empty one fails until it is deleted.
import {spawn} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";

const surfaces = new Map([["website", "website"], ["admin", "admin"], ["web-ui", "packages/web-ui"]]);

const lastList = {surface: "website", file: "eslint-suppressions.json"};

/** The lists of allowed violations a surface keeps and may not. */
export function suppressionFiles(directory, surface = null) {
  return ["eslint-suppressions.json", "stylelint-suppressions.json"]
    .filter((file) => fs.existsSync(path.join(directory, file)))
    .filter((file) => surface !== lastList.surface || file !== lastList.file ||
      Object.keys(JSON.parse(fs.readFileSync(path.join(directory, file), "utf8"))).length === 0);
}

function run(command, cwd) {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, command, {cwd, stdio: ["ignore", "pipe", "pipe"]});
    let said = "";
    for (const stream of [child.stdout, child.stderr]) stream.on("data", (chunk) => { said += chunk; });
    child.on("error", reject);
    child.on("exit", (code) => resolve({code: code ?? 1, said}));
  });
}

async function runCli(args) {
  const index = args.indexOf("--surface");
  const surface = index < 0 ? "all" : args[index + 1];
  if (!args.every((arg, i) => arg === "--check" || arg === "--surface" || (index >= 0 && i === index + 1)) ||
      !["all", ...surfaces.keys()].includes(surface)) {
    throw new Error("Usage: check_react_ui.mjs [--check] [--surface all|website|admin|web-ui]");
  }
  const selected = surface === "all" ? [...surfaces.keys()] : [surface];
  const results = await Promise.all(selected.map(async (name) => {
    const cwd = fromRepo(surfaces.get(name));
    const commands = [[fromRepo("node_modules/eslint/bin/eslint.js"), "src/**/*.{js,jsx,ts,tsx}"]];
    if (name === lastList.surface && fs.existsSync(path.join(cwd, lastList.file))) {
      commands.push([fromRepo("packages/web-config/lint/check-eslint-suppressions.mjs")]);
    }
    return {name, lists: suppressionFiles(cwd, name), runs: await Promise.all(commands.map((command) => run(command, cwd)))};
  }));
  for (const {name, lists, runs} of results) {
    for (const {said} of runs) if (said) process.stdout.write(said);
    for (const file of lists) console.error(`${surfaces.get(name)}/${file}: fix the violations instead of listing them, then delete this file.`);
    if (runs.some(({code}) => code !== 0) || lists.length > 0) process.exitCode = 1;
    else console.log(`React UI lint passed: ${name}`);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) await runCli(process.argv.slice(2));
