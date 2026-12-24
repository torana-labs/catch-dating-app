#!/usr/bin/env node
import {spawn} from "node:child_process";
import {fromRepo} from "../lib/repo_paths.mjs";

const surfaces = new Map([["website", "website"], ["admin", "admin"], ["web-ui", "packages/web-ui"]]);
const args = process.argv.slice(2);
const index = args.indexOf("--surface");
const surface = index < 0 ? "all" : args[index + 1];
if (!args.every((arg, i) => arg === "--check" || arg === "--surface" || (index >= 0 && i === index + 1)) ||
    !["all", ...surfaces.keys()].includes(surface)) {
  throw new Error("Usage: check_react_ui.mjs [--check] [--surface all|website|admin|web-ui]");
}
const run = (command, cwd) => new Promise((resolve, reject) => {
  const child = spawn(process.execPath, command, {cwd, stdio: ["ignore", "pipe", "pipe"]});
  let said = "";
  for (const stream of [child.stdout, child.stderr]) stream.on("data", (chunk) => { said += chunk; });
  child.on("error", reject);
  child.on("exit", (code) => resolve({code: code ?? 1, said}));
});
const selected = surface === "all" ? [...surfaces.keys()] : [surface];
const results = await Promise.all(selected.map(async (name) => {
  const cwd = fromRepo(surfaces.get(name));
  return {name, runs: await Promise.all([
    run([fromRepo("node_modules/eslint/bin/eslint.js"), "src/**/*.{js,jsx,ts,tsx}"], cwd),
    run([fromRepo("packages/web-config/lint/check-eslint-suppressions.mjs")], cwd),
  ])};
}));
for (const {name, runs} of results) {
  for (const {said} of runs) if (said) process.stdout.write(said);
  if (runs.some(({code}) => code !== 0)) process.exitCode = 1;
  else console.log(`React UI lint passed: ${name}`);
}
