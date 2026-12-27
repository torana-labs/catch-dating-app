#!/usr/bin/env node
// Scripts, tools, tests and workflows load the server's compiled files by path
// (functions/lib/...), which no compiler checks. Each one needs a source file.
import {spawnSync} from "node:child_process";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {createRepositorySnapshot} from "../lib/repository_snapshot.mjs";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const readable = /^(?:\.github\/workflows|functions\/(?:scripts|test)|tool|operations|website\/scripts|admin\/scripts)\/.*\.(?:cjs|mjs|js|ts|sh|ya?ml|json)$/u;
// Their paths are made up.
const madeUp = /\.test\.(?:cjs|mjs|sh)$|\/manifest\/|\/fixtures\//u;

/** Every compiled server file `text` names, as its path under functions/lib without the extension. */
export function compiledPaths(file, text) {
  const found = [];
  text.split("\n").forEach((line, index) => {
    for (const [, before, inside] of line.matchAll(/(?<![\w@.-])((?:\.{1,2}\/)*|\/)?(?:(?<=\/)|(?<![\w/-]))((?:functions\/)?lib\/[\w./-]*\w)/gu)) {
      const named = inside.startsWith("functions/")
        ? inside
        : before?.startsWith(".") ? path.posix.join(path.posix.dirname(file), before, inside) : null;
      if (named?.startsWith("functions/lib/")) {
        found.push({file, line: index + 1, module: named.slice("functions/lib/".length).replace(/\.js$/u, "")});
      }
    }
    // The story tests load by short name: lib("domain/events/plans.js"), path.join(LIB, "…").
    if (file.startsWith("functions/")) {
      for (const [, named] of line.matchAll(/(?:(?:\blib\(|\bLIB, )\s*["'`]|\$\{(?:libRoot|LIB)\}\/)([\w/.-]+?)(?:["'`]|\/\$\{)/gu)) {
        found.push({file, line: index + 1, module: named.replace(/\.js$/u, "")});
      }
    }
  });
  return found;
}

/** The named modules that have no source: neither a tracked file nor a generated one, nor a folder. */
export function withoutSource(found, files, isGenerated) {
  const folders = new Set([...files].flatMap((file) => {
    const parts = file.split("/");
    return parts.slice(1).map((_, index) => parts.slice(0, index + 1).join("/"));
  }));
  return found.filter(({module}) => {
    const source = `functions/src/${module}`;
    return ![`${source}.ts`, `${source}/index.ts`, source].some((it) => files.has(it)) && !folders.has(source) && !isGenerated(`${source}.ts`);
  });
}

function main() {
  const snapshot = createRepositorySnapshot({root});
  const tracked = snapshot.listFiles();
  const generated = new Map();
  const isGenerated = (file) => {
    if (!generated.has(file)) generated.set(file, spawnSync("git", ["check-ignore", "-q", "--", file], {cwd: root}).status === 0);
    return generated.get(file);
  };
  const found = [...snapshot.readTexts(tracked.filter((file) => readable.test(file) && !madeUp.test(file)), {required: true})]
    .flatMap(([file, text]) => compiledPaths(file, text));
  const missing = withoutSource(found, new Set(tracked), isGenerated);
  if (process.argv.includes("--list")) for (const it of found) console.log(`${it.file}:${it.line} ${it.module}`);
  if (missing.length === 0) {
    console.log(`All ${found.length} compiled server paths have a source file.`);
    return;
  }
  for (const {file, line, module} of missing) console.error(`${file}:${line} loads functions/lib/${module}, which has no source file.`);
  process.exitCode = 1;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) main();
