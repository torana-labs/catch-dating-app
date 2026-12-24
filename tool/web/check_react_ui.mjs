#!/usr/bin/env node
// Runs the shared ESLint preset on each React surface. Every violation fails:
// ESLint and stylelint would read a suppression file on their own, so one that
// appears here fails too.
import {spawn} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";

const surfaces = new Map([["website", "website"], ["admin", "admin"], ["web-ui", "packages/web-ui"]]);

/** The lists of allowed violations a surface keeps; there may be none. */
export function suppressionFiles(directory) {
  return ["eslint-suppressions.json", "stylelint-suppressions.json"]
    .filter((file) => fs.existsSync(path.join(directory, file)));
}

function eslint(cwd) {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [fromRepo("node_modules/eslint/bin/eslint.js"), "src/**/*.{js,jsx,ts,tsx}"],
      {cwd, stdio: ["ignore", "pipe", "pipe"]});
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
    return {name, lists: suppressionFiles(cwd), run: await eslint(cwd)};
  }));
  for (const {name, lists, run} of results) {
    if (run.said) process.stdout.write(run.said);
    for (const file of lists) console.error(`${surfaces.get(name)}/${file}: fix the violations instead of listing them, then delete this file.`);
    if (run.code !== 0 || lists.length > 0) process.exitCode = 1;
    else console.log(`React UI lint passed: ${name}`);
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) await runCli(process.argv.slice(2));
