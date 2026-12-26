#!/usr/bin/env node
// The website and Admin keep every feature in the same four folders:
//   src/features/<area>/ui/           what is drawn (*.tsx)
//   src/features/<area>/controllers/  hooks (use*.ts)
//   src/features/<area>/api/          the network and stored records
//   src/features/<area>/model/        plain rules, types, wording and samples
// A test sits beside the file it tests. --check fails on a file in the wrong
// place; --apply moves it and rewrites every import and path that names it.
import {execFileSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {isMain} from "../lib/cli_args.mjs";
import {repoRoot} from "../lib/repo_paths.mjs";

const posix = path.posix;
export const layers = ["ui", "controllers", "api", "model"];
const featureFile = /^((?:website|admin)\/src\/features\/[^/]+)\/(.+)$/u;
const testFile = /\.(?:test|stories)\.tsx?$/u;
// Folders that only say what the four layers already say.
const dropped = new Set(["organizer", "owner", "leads", "custom", "assets", "renderers"]);
const reachesNetwork = /(?<![\w.])fetch\(|typeof fetch\b|\bhttpsCallable\b|from "firebase\/|\bgetDocs?\(|\bonSnapshot\(/u;
// Admin's own rule (tool/admin/check_import_boundaries.mjs): only api reads a contract's schema.
const readsContract = /from "(?:\.\.\/)+contracts\/[^"]+\.schema\.json"/u;
const apiName = /(?:Repository|Storage|Submit|Api|Client|Transport)\.ts$/u;

/** The folder a source file belongs in, or null for data and styles, which follow their neighbors. */
export function layerOf(file, text) {
  const name = posix.basename(file);
  if (name.endsWith(".tsx")) return "ui";
  if (!name.endsWith(".ts")) return null;
  if (/^use[A-Z]/u.test(name)) return "controllers";
  return apiName.test(name) || reachesNetwork.test(text) || readsContract.test(text) ? "api" : "model";
}

function placeIn(root, rest, layer) {
  const parts = rest.split("/");
  const name = parts.pop();
  const kept = parts.filter((part) => !layers.includes(part) && !(dropped.has(part) && (layer !== "ui" || part === "organizer")));
  return [root, layer, ...kept, name].join("/");
}

const stem = (file) => posix.basename(file).replace(/\.(?:test|stories)\.tsx?$|\.[^.]+$/u, "");

/** Where every feature file belongs: Map of current path to its place, only for files that must move. */
export function planMoves(files, read) {
  const moves = new Map();
  const placed = new Map();
  const features = files.filter((file) => featureFile.test(file));
  for (const file of features.filter((it) => !testFile.test(it))) {
    const [, root, rest] = featureFile.exec(file);
    const layer = layerOf(file, read(file));
    if (layer) placed.set(file, placeIn(root, rest, layer));
  }
  for (const file of features.filter((it) => !placed.has(it))) {
    const [, root, rest] = featureFile.exec(file);
    const siblings = [...placed].filter(([it]) => posix.dirname(it) === posix.dirname(file));
    const text = testFile.test(file) ? read(file) : "";
    const imported = [...text.matchAll(/from "(\.\/[^"]+)"/gu)].map(([, it]) => posix.join(posix.dirname(file), it));
    const subject = siblings.filter(([it]) => stem(file).startsWith(stem(it))).sort((a, b) => stem(b[0]).length - stem(a[0]).length)[0] ??
      siblings.find(([it]) => imported.includes(it.replace(/\.tsx?$/u, "")));
    if (subject) placed.set(file, `${posix.dirname(subject[1])}/${posix.basename(file)}`);
    else if (!layers.includes(rest.split("/")[0])) placed.set(file, placeIn(root, rest, file.endsWith(".ts") ? "model" : "ui"));
  }
  const taken = new Map();
  for (const [from, to] of placed) {
    if (taken.has(to)) throw new Error(`${from} and ${taken.get(to)} would both be ${to}`);
    taken.set(to, from);
    if (from !== to) moves.set(from, to);
  }
  return moves;
}

const extensions = ["", ".ts", ".tsx", ".mjs", ".js", ".json", ".css", "/index.ts", "/index.tsx"];

/** `text` of `file` with its relative paths and every named path pointing where the files now are. */
export function rewrite(file, text, moves, exists, isFolder = () => false) {
  const [oldDir, newDir] = [posix.dirname(file), posix.dirname(moves.get(file) ?? file)];
  let next = text;
  if (/^(?:website|admin)\/.*\.(?:tsx?|mjs|css)$/u.test(file)) {
    next = next.replace(/(["'])(\.{1,2}\/[^"'\n?]*)(\?[\w-]+)?\1/gu, (whole, quote, named, query = "") => {
      const target = posix.join(oldDir, named);
      const ending = extensions.find((it) => exists(target + it));
      // A folder above the feature, such as the repository's root.
      if (ending == null && oldDir !== newDir && isFolder(target) && !target.includes("/src/features/")) {
        return `${quote}${posix.relative(newDir, target)}${quote}`;
      }
      // Generated files may not be made yet; their folder is there.
      if (ending == null && !(oldDir !== newDir && /\/generated\//u.test(target) && isFolder(posix.dirname(target)))) return whole;
      const to = moves.get(target + ending) ?? target + (ending ?? "");
      if (oldDir === newDir && to === target + (ending ?? "")) return whole;
      // Cut the ending last: a file may sit beside a folder of its own name.
      const full = posix.relative(newDir, to);
      const relative = ending ? full.slice(0, -ending.length) : full;
      return `${quote}${relative.startsWith(".") ? relative : `./${relative}`}${query}${quote}`;
    });
  }
  // Paths named from the repository, from the app's own folder, or from its src/.
  return next.replace(/(?:(?<![\w-])((?:website|admin)\/)|(?<![\w/.-]))(src\/|(?=features\/))([\w/.-]*\w)/gu, (whole, app, src, rest) => {
    const own = app ?? /^(?:website|admin)\//u.exec(file)?.[0];
    const homes = own ? [own] : /^tool\//u.test(file) ? ["website/", "admin/"] : [];
    const found = homes.flatMap((home) => extensions.filter((it) => moves.has(`${home}src/${rest}${it}`)).slice(0, 1)
      .map((ending) => ({home, ending, to: moves.get(`${home}src/${rest}${ending}`)})));
    if (found.length !== 1 || (app && !src)) return whole;
    const [{home, ending, to}] = found;
    return `${app ?? ""}${src}${(ending ? to.slice(0, -ending.length) : to).slice(`${home}src/`.length)}`;
  });
}

function main(argv) {
  const apply = argv.includes("--apply");
  const list = (...args) => execFileSync("git", ["ls-files", ...args], {cwd: repoRoot, encoding: "utf8", maxBuffer: 1 << 28}).split("\n").filter(Boolean);
  const at = (file) => path.join(repoRoot, file);
  const files = list().filter((file) => fs.existsSync(at(file)));
  const read = (file) => fs.readFileSync(at(file), "utf8");
  const moves = planMoves(files, read);
  if (!apply) {
    if (moves.size === 0) return console.log("Every website and Admin feature file is in its folder.");
    for (const [from, to] of moves) console.error(`${from} belongs at ${to}`);
    console.error("Run: node tool/web/move_web_features.mjs --apply");
    process.exitCode = 1;
    return undefined;
  }
  const known = new Set(files);
  const exists = (file) => known.has(file) || (/^(?:website|admin)\//u.test(file) && fs.existsSync(at(file)) && fs.statSync(at(file)).isFile());
  const isFolder = (file) => fs.existsSync(at(file)) && fs.statSync(at(file)).isDirectory();
  const texts = files.filter((file) => /\.(?:tsx?|m?js|cjs|css|jsonc?|md|ya?ml|dart|sh|html)$/u.test(file) &&
    !/(?:^|\/)package-lock\.json$|^docs\/(?:plans|audits)\//u.test(file));
  let changed = 0;
  for (const file of texts) {
    const text = read(file);
    const next = rewrite(file, text, moves, exists, isFolder);
    if (next === text) continue;
    fs.writeFileSync(at(file), next);
    changed += 1;
  }
  for (const [from, to] of moves) {
    fs.mkdirSync(path.dirname(at(to)), {recursive: true});
    fs.renameSync(at(from), at(to));
  }
  console.log(`Moved ${moves.size} files and updated ${changed}.`);
  return undefined;
}

if (isMain(import.meta.url)) main(process.argv.slice(2));
