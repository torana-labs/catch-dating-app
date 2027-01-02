#!/usr/bin/env node
// Every story blocks on its accessibility findings: the previews set
// `a11y.test = "error"`, and no story or preview may weaken it. A story with a
// finding is fixed, not listed.
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";

const repoRoot = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  "../.."
);
const storyRoots = ["website/src", "admin/src", "packages/web-ui/src"];
const previews = ["website/.storybook/preview.ts", "admin/.storybook/preview.tsx"];

if (process.argv.includes("--self-test")) {
  const clean = "export const Clean = {parameters: {a11y: {test: \"error\"}}};\n";
  assert.deepEqual(weakenedLines(clean), []);
  assert.deepEqual(weakenedLines(`${clean}export const Todo = {parameters: {a11y: {test: "todo"}}};`), [2]);
  assert.deepEqual(weakenedLines("a11y: {\n  test: 'off',\n}"), [1]);
  assert.deepEqual(weakenedLines("a11y: {disable: true}"), [1]);
  assert.deepEqual(weakenedLines("a11y: {config: {}, disable: true}"), [1]);
  console.log("Storybook accessibility checker self-test passed.");
  process.exit(0);
}

const errors = [];
for (const file of [...previews, ...storyRoots.flatMap(storyFiles)]) {
  const source = fs.readFileSync(path.join(repoRoot, file), "utf8");
  for (const line of weakenedLines(source)) errors.push(`${file}:${line}`);
}
for (const file of previews) {
  const source = fs.readFileSync(path.join(repoRoot, file), "utf8");
  if (!/a11y\s*:\s*\{\s*test\s*:\s*["']error["']/u.test(source)) errors.push(`${file}: must set a11y.test to "error"`);
}

if (errors.length > 0) {
  console.error("A story may not turn its accessibility check down. Fix the finding instead:");
  for (const error of errors) console.error(`- ${error}`);
  process.exit(1);
}
console.log("Storybook accessibility check passed: every story blocks on its findings.");

function storyFiles(relativeDir) {
  return fs.readdirSync(path.join(repoRoot, relativeDir), {recursive: true})
    .filter((name) => name.endsWith(".stories.tsx"))
    .map((name) => path.posix.join(relativeDir, name.split(path.sep).join("/")))
    .sort();
}

/** The lines whose `a11y` parameter sets a test other than "error", or disables the check. */
function weakenedLines(source) {
  return [...source.matchAll(/\ba11y\s*:\s*\{/gu)]
    .filter(({index}) => {
      const parameter = block(source, source.indexOf("{", index));
      const test = parameter.match(/\btest\s*:\s*([^,}\s]+)/u)?.[1];
      return (test !== undefined && !/^["']error["']$/u.test(test)) || /\bdisable\s*:\s*true/u.test(parameter);
    })
    .map(({index}) => source.slice(0, index).split("\n").length);
}

/** The braces that open at `start`, with what they hold. */
function block(source, start) {
  let depth = 0;
  for (let index = start; index < source.length; index += 1) {
    if (source[index] === "{") depth += 1;
    if (source[index] === "}" && --depth === 0) return source.slice(start, index + 1);
  }
  return source.slice(start);
}
