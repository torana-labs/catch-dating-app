#!/usr/bin/env node
// Every source file a maintained document names in backticks exists.
//
// Moves leave documents behind, and a reader then hunts for a file that is
// gone. A paragraph or list item may still name a retired file, when it says so.
import {spawnSync} from "node:child_process";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {createRepositorySnapshot} from "../lib/repository_snapshot.mjs";

const root = fileURLToPath(new URL("../../", import.meta.url));

// Dated work records and imported design packs describe their own moment.
const historical = [
  "docs/audits/", "docs/plans/", "docs/design_parity/", "docs/store/catch_host/review_notes.md", "design/source_packs/", "packages/phosphor_flutter/",
];
const topFolders = "apps|packages|functions|website|admin|tool|contracts|design|docs|test|lib|widgetbook|integration_test|\\.github";
// The source folders the servers are split into. Documents name a server file
// from them: the backend's anywhere, another server's from inside its package.
const serverFolders = "domain|entries|platform|surfaces";
const pathPattern = new RegExp(
  "`((?:" + topFolders + "|" + serverFolders + ")/[\\w@/.\\-]+\\.(?:dart|tsx?|mjs|cjs|js|json|ya?ml|sh|py|md|css|swift|kt|arb|rules))`", "g",
);
const isServerName = new RegExp(`^(?:${serverFolders})/`);
const enclosingFolders = (file) => file.split("/").slice(0, -1).map((_, depth, all) => all.slice(0, depth + 1).join("/"));
const saysGone = /\b(retired|deleted|superseded)\b/i;

export function isMaintained(file) {
  return file.endsWith(".md") && !file.endsWith("_tracker.md")
    && !historical.some((prefix) => file.startsWith(prefix));
}

/** The paths [text] names that [exists] cannot find, with their line numbers. */
export function missingPaths(file, text, exists) {
  const found = [];
  const lines = text.split("\n");
  const blank = (line) => line === undefined || line.trim() === "";
  const startsItem = (line) => /^\s*(?:[-*]|\d+\.|\||#)\s?/.test(line);
  lines.forEach((line, index) => {
    for (const [, named] of line.matchAll(pathPattern)) {
      const candidates = [named, path.posix.join(path.posix.dirname(file), named)];
      if (isServerName.test(named)) candidates.push(...["functions/src", ...enclosingFolders(file)].map((folder) => `${folder}/${named}`));
      if (candidates.some(exists)) continue;
      let start = index;
      let end = index;
      while (!startsItem(lines[start]) && !blank(lines[start - 1])) start -= 1;
      while (!blank(lines[end + 1]) && !startsItem(lines[end + 1])) end += 1;
      if (saysGone.test(lines.slice(start, end + 1).join(" "))) continue;
      found.push({file, line: index + 1, named});
    }
  });
  return found;
}

// A generated file is written by a command and ignored by git.
function isGenerated(file, named) {
  const candidates = [named, path.posix.join(path.posix.dirname(file), named)].filter((it) => !it.startsWith(".."));
  return candidates.some((it) => spawnSync("git", ["check-ignore", "-q", "--no-index", "--", it], {cwd: root}).status === 0);
}

function main() {
  // The snapshot reads documents a sparse checkout left out from the index.
  const snapshot = createRepositorySnapshot({root});
  const tracked = snapshot.listFiles();
  const known = new Set(tracked);
  const missing = [...snapshot.readTexts(tracked.filter(isMaintained), {required: true})]
    .flatMap(([file, text]) => missingPaths(file, text, (named) => known.has(named)))
    .filter(({file, named}) => !isGenerated(file, named));
  if (missing.length === 0) {
    console.log("Every source file the documents name exists.");
    return;
  }
  for (const {file, line, named} of missing) console.error(`${file}:${line} names ${named}, which does not exist.`);
  console.error("Name the file's new home, or say in the paragraph that it was retired.");
  process.exitCode = 1;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main();
