#!/usr/bin/env node
// Which part of the product owns each contract (issue #1350, step 4).
//
// The area is worked out, not written down: a Firestore contract belongs to
// the context that writes its collection (writerContext in the registry), and
// any other contract to the backend context or surface whose code uses its
// type or validator, or defines the function it is named after. A schema only
// other schemas use belongs with them. So an area can't go stale, and moving a
// handler moves its contracts.
//
//   node tool/contracts/contract_areas.mjs --list [--area <name>]
//   node tool/contracts/contract_areas.mjs --check
//
// --check fails when a contract has no area: nothing in the backend uses it.
// Delete it, or, if something else reads it, name that file in
// contract_areas.json, which --check reads to see that it still does.
import path from "node:path";
import {fileURLToPath} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";
import {createRepositorySnapshot} from "../lib/repository_snapshot.mjs";
import {loadContextMap} from "../architecture/check_context_map.mjs";
import {loadFunctionsContextMap} from "../architecture/check_functions_contexts.mjs";
import {loadFirestoreContractFromSnapshot} from "./lib/firestore_contract.mjs";

const appMapPath = "tool/architecture/context_map.json";
const functionsMapPath = "tool/architecture/functions_context_map.json";
const exceptionsPath = "tool/contracts/contract_areas.json";
const schemaPath = /^contracts\/.+\.schema\.json$/u;
const sourcePath = /^functions\/src\/(?!platform\/generated\/).+(?<!\.test)\.ts$/u;

/** The context, surface or "platform" a backend file sits in. */
export function areaOfModule(file) {
  const [, layer, name] = file.match(/^functions\/src\/([^/]+)\/([^/]+)\//u) ?? [];
  if (layer === "domain" || layer === "surfaces") return name;
  return layer === "platform" ? "platform" : null;
}

/**
 * Every contract's area.
 * @param {{schemas: Map<string, object>, sources: Map<string, string>,
 *   writers: Map<string, string>, areas: string[], contexts: Set<string>,
 *   exceptions: object, readText: Function}} input
 *   Parsed schemas and backend sources by path, writer contexts by path,
 *   known areas in order, which of them are contexts, those named by hand,
 *   and a reader for the files they name (null when a file is missing).
 * @return {{areas: Map<string, string>, problems: string[]}} Areas by schema.
 */
export function contractAreas({schemas, sources, writers, areas: known, contexts, exceptions, readText}) {
  const rank = new Map(known.map((area, index) => [area, index]));
  const byTitle = new Map();
  for (const [file, schema] of schemas) {
    if (schema.title) byTitle.set(typeName(schema), file);
  }
  // Votes: how many files of each area name the type or its validator.
  const votes = new Map();
  const definedIn = new Map();
  for (const [file, source] of sources) {
    const area = areaOfModule(file);
    if (!area) continue;
    for (const [, name] of source.matchAll(/^export const (\w+)/gmu)) definedIn.set(name, area);
    for (const word of new Set(source.match(/\b\w+\b/gu) ?? [])) {
      const contract = byTitle.get(word) ?? byTitle.get(word.replace(/^validate/u, ""));
      if (!contract) continue;
      const counts = votes.get(contract) ?? new Map();
      counts.set(area, (counts.get(area) ?? 0) + 1);
      votes.set(contract, counts);
    }
  }
  // A context outranks a surface that shows its data, and both outrank platform.
  const layer = (area) => contexts.has(area) ? 2 : area === "platform" ? 0 : 1;
  const elect = (counts) => [...counts].sort(([left, a], [right, b]) =>
    layer(right) - layer(left) || b - a || rank.get(left) - rank.get(right))[0][0];

  const areas = new Map();
  for (const [file, schema] of schemas) {
    const writer = writers.get(pathShape(schema["x-firestore-path"]));
    const definer = functionNames(file, schema).map((name) => definedIn.get(name)).find(Boolean);
    if (writer) areas.set(file, writer);
    else if (votes.has(file)) areas.set(file, elect(votes.get(file)));
    else if (definer) areas.set(file, definer);
  }

  // Contracts only a client, a tool or a rules file reads, named by hand.
  const problems = [];
  const exactFirst = Object.entries(exceptions).sort(([left], [right]) => left.endsWith("*") - right.endsWith("*"));
  for (const [pattern, {area, readBy}] of exactFirst) {
    const matches = [...schemas.keys()].filter((file) => !areas.has(file) &&
      (pattern.endsWith("*") ? file.startsWith(pattern.slice(0, -1)) : file === pattern));
    if (matches.length === 0) problems.push(`${exceptionsPath}: ${pattern} matches no contract that needs it; remove its line.`);
    const reader = readText(readBy) ?? "";
    for (const file of matches) {
      const schema = schemas.get(file);
      const stem = path.posix.basename(file, ".schema.json");
      const names = [stem, camelCase(stem), typeName(schema), lowerFirst(typeName(schema)), schema["x-storage-rules-match"]].filter(Boolean);
      if (names.some((name) => reader.includes(name))) areas.set(file, area);
      else problems.push(`${file}: ${readBy} no longer reads it, though ${exceptionsPath} says so.`);
    }
  }

  // A part of other schemas belongs with them: one area, else shared.
  const users = new Map();
  for (const [file, schema] of schemas) {
    for (const ref of refs(schema)) {
      const target = path.posix.join(path.posix.dirname(file), ref);
      if (target !== file && schemas.has(target)) (users.get(target) ?? users.set(target, new Set()).get(target)).add(file);
    }
  }
  for (let changed = true; changed;) {
    changed = false;
    for (const file of schemas.keys()) {
      if (areas.has(file)) continue;
      const found = new Set([...(users.get(file) ?? [])].map((user) => areas.get(user)).filter(Boolean));
      if (found.size === 0) continue;
      areas.set(file, found.size === 1 ? [...found][0] : "shared");
      changed = true;
    }
  }

  const named = new Set(problems.map((problem) => problem.split(":")[0]));
  for (const file of schemas.keys()) {
    const area = areas.get(file);
    if (!area && !named.has(file)) problems.push(`${file}: nothing uses it. Delete it, or name what reads it in ${exceptionsPath}.`);
    else if (area && area !== "shared" && !rank.has(area)) problems.push(`${file}: ${area} is not an area in ${functionsMapPath}.`);
  }
  return {areas, problems};
}

/** The backend functions a payload or response serves: named in it, or its file's name. */
export function functionNames(file, schema = {}) {
  return [schema["x-callable"], schema["x-callables"], schema["x-callable-aliases"],
    camelCase(path.posix.basename(file, ".schema.json")
      .replace(/_(?:callable_)?(?:payload|response|input|output|receipt|result)$/u, ""))].flat().filter(Boolean);
}

const camelCase = (name) => name.replace(/_([a-z0-9])/gu, (match, letter) => letter.toUpperCase());

const lowerFirst = (name) => name && name[0].toLowerCase() + name.slice(1);

/** The TypeScript type a schema generates: its title without spaces. */
const typeName = (schema) => schema.title?.replaceAll(/\s/gu, "");

/** A Firestore path without its placeholder names. */
function pathShape(value) {
  return typeof value === "string" ? value.replace(/\{[^}]*\}/gu, "{}") : null;
}

/** Every file a schema points at with $ref. */
function refs(node, found = new Set()) {
  if (Array.isArray(node)) for (const item of node) refs(item, found);
  else if (node && typeof node === "object") {
    for (const [key, value] of Object.entries(node)) {
      if (key === "$ref" && typeof value === "string" && !value.startsWith("#")) found.add(value.split("#")[0]);
      else refs(value, found);
    }
  }
  return found;
}

/** Reads the repository into contractAreas' input. */
export function readContractAreaInput(snapshot = createRepositorySnapshot({root: fromRepo()})) {
  const read = (file) => snapshot.readText(file);
  const readAll = (prefix, pattern) =>
    snapshot.readTexts(snapshot.listFiles({prefix}).filter((file) => pattern.test(file)), {required: true});
  const map = loadFunctionsContextMap(read(functionsMapPath), loadContextMap(read(appMapPath)));
  const registry = loadFirestoreContractFromSnapshot(snapshot);
  return {
    schemas: new Map([...readAll("contracts/", schemaPath)].map(([file, text]) => [file, JSON.parse(text)])),
    sources: readAll("functions/src/", sourcePath),
    writers: new Map(registry.collections.filter((entry) => entry.writerContext)
      .map((entry) => [pathShape(entry.path), entry.writerContext])),
    areas: [...map.contextRank.keys(), ...map.surfaces, "platform"],
    contexts: new Set(map.contextRank.keys()),
    exceptions: JSON.parse(read(exceptionsPath)).contracts,
    readText: (file) => snapshot.exists(file) ? read(file) : null,
  };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2);
  const {areas, problems} = contractAreas(readContractAreaInput());
  if (args.includes("--list")) {
    const only = args[args.indexOf("--area") + 1];
    const groups = Map.groupBy([...areas].sort(([left], [right]) => left < right ? -1 : 1), ([, area]) => area);
    for (const [area, rows] of [...groups].sort(([left], [right]) => left < right ? -1 : 1)) {
      if (args.includes("--area") && area !== only) continue;
      console.log(`${area} (${rows.length})`);
      for (const [file] of rows) console.log(`  ${file}`);
    }
  }
  if (problems.length > 0) {
    console.error(`Contract areas: ${problems.length} problem(s).\n- ${problems.join("\n- ")}`);
    process.exitCode = 1;
  } else if (!args.includes("--list")) console.log(`Contract areas: ${areas.size} contracts, each with an area.`);
}
