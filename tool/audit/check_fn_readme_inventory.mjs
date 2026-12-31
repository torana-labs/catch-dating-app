#!/usr/bin/env node
import fs from "node:fs";
import {createRequire} from "node:module";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";

const {FunctionEntryError, functionExports} = createRequire(import.meta.url)(
  "../../functions/scripts/functionExports.cjs");

// The README rows --write maintains sit between these markers.
export const INVENTORY_START_MARKER =
  "<!-- fn-inventory:start (generated rows: node tool/audit/check_fn_readme_inventory.mjs --write) -->";
export const INVENTORY_END_MARKER = "<!-- fn-inventory:end -->";
export const UNDESCRIBED_HEADING = "### Not yet described";
const UNDESCRIBED_PURPOSE = "Not yet described.";

const isCliEntrypoint =
  process.argv[1] != null &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isCliEntrypoint) runCli();

/**
 * Every exported Function has one described row, and every row names a
 * Function that exists. There is no list of exceptions.
 */
export function scanFunctionReadmeInventory({root}) {
  const readmePath = path.join(root, "functions/README.md");
  const readmeSource = fs.existsSync(readmePath)
    ? fs.readFileSync(readmePath, "utf8")
    : "";
  const exports = [...functionExportModules(root).keys()].sort();
  const documented = extractDocumentedFunctionNames(readmeSource);
  const exportNames = new Set(exports);
  const finding = (rule, reason) => (name) => ({rule, function: name, reason});
  const findings = [
    ...exports.filter((name) => !documented.has(name)).map(finding(
      "missingReadmeFunction", "functions/README.md must list every exported function")),
    ...[...documented].filter((name) => !exportNames.has(name)).map(finding(
      "staleReadmeFunction", "Current functions/README.md inventory row has no index.ts export")),
    ...undescribedFunctionNames(readmeSource).filter((name) => exportNames.has(name)).map(finding(
      "undescribedReadmeFunction",
      `Say what it does in one sentence and move its row out of "${UNDESCRIBED_HEADING.slice(4)}"`)),
  ];
  return {exports, documented: [...documented].sort(), findings};
}

export function extractDocumentedFunctionNames(source) {
  const names = new Set();
  const region = inventoryRegion(source);
  if (!region) return names;
  for (const line of source.slice(region.start, region.end).split(/\r?\n/u)) {
    for (const name of rowFunctionNames(line)) names.add(name);
  }
  return names;
}

/** Functions whose row still says nothing about what they do. */
function undescribedFunctionNames(source) {
  const region = inventoryRegion(source);
  if (!region) return [];
  return source.slice(region.start, region.end).split(/\r?\n/u)
    .filter((line) => {
      const purpose = line.trimEnd().replace(/\|$/u, "").split("|").at(-1).trim();
      return purpose === UNDESCRIBED_PURPOSE;
    })
    .flatMap(rowFunctionNames);
}

/**
 * The current inventory rows: the text between the generated-section markers
 * when the README has them, otherwise the "## Function inventory" section.
 */
function inventoryRegion(source) {
  const start = source.indexOf(INVENTORY_START_MARKER);
  const end = source.indexOf(INVENTORY_END_MARKER);
  if (start >= 0 && end > start) {
    return {start: start + INVENTORY_START_MARKER.length, end, marked: true};
  }
  const inventory = /^## Function inventory\s*$/gmu.exec(source);
  if (!inventory) return null;
  const sectionStart = inventory.index + inventory[0].length;
  const nextSection = /^## /gmu.exec(source.slice(sectionStart));
  return {
    start: sectionStart,
    end: nextSection ? sectionStart + nextSection.index : source.length,
    marked: false,
  };
}

function rowFunctionNames(line) {
  const firstCell = /^\|\s*([^|]+)\s*\|/u.exec(line)?.[1];
  if (!firstCell) return [];
  return [...firstCell.matchAll(/`([A-Za-z_$][\w$]*)`/gu)].map((match) => match[1]);
}

/**
 * Each exported Function's name mapped to the module it comes from ("./area/x"),
 * from functions/scripts/functionExports.cjs, the one reader of the entry
 * point's export list. A missing or empty entry point exports nothing.
 */
export function functionExportModules(root) {
  if (!fs.existsSync(path.join(root, "functions/src/index.ts"))) return new Map();
  try {
    return new Map(functionExports({root: path.join(root, "functions")})
      .map(({name, module}) => [name, `./${module}`]));
  } catch (error) {
    if (error instanceof FunctionEntryError && error.rule === "empty") return new Map();
    throw error;
  }
}

/**
 * Rewrites the inventory rows between the README markers so they match
 * index.ts: a removed export leaves its row (or just its name in a shared
 * row), and an export with no row gets one under "Not yet described" with its
 * source file. Every other row, description and section stays as written.
 * The check then fails until someone describes the new rows.
 */
export function writeFunctionReadmeInventory({root}) {
  const readmePath = path.join(root, "functions/README.md");
  const readmeSource = fs.readFileSync(readmePath, "utf8");
  const region = inventoryRegion(readmeSource);
  if (!region?.marked) {
    throw new Error(`functions/README.md needs the ${INVENTORY_START_MARKER} and ${INVENTORY_END_MARKER} ` +
      "markers around its inventory rows before --write can maintain them.");
  }
  const result = scanFunctionReadmeInventory({root});
  const stale = new Set(result.findings
    .filter((finding) => finding.rule === "staleReadmeFunction").map((finding) => finding.function));
  const missing = result.findings
    .filter((finding) => finding.rule === "missingReadmeFunction").map((finding) => finding.function);

  const body = readmeSource.slice(region.start, region.end);
  const headingAt = body.search(new RegExp(`^${UNDESCRIBED_HEADING}\\s*$`, "mu"));
  const described = headingAt < 0 ? body : body.slice(0, headingAt);
  const undescribedRows = headingAt < 0 ? [] :
    body.slice(headingAt).split(/\r?\n/u).filter((line) => rowFunctionNames(line).length > 0);

  const pruned = described.split("\n").flatMap((line) => pruneRow(line, stale)).join("\n");
  const modules = functionExportModules(root);
  const rows = [
    ...undescribedRows.flatMap((line) => pruneRow(line, stale)),
    ...missing.map((name) => `| \`${name}\` | \`${sourceFileFor(root, modules.get(name))}\` | ${UNDESCRIBED_PURPOSE} |`),
  ].sort((left, right) => rowFunctionNames(left)[0].localeCompare(rowFunctionNames(right)[0]));
  const nextBody = rows.length === 0 ? `${pruned.replace(/\n+$/u, "")}\n` :
    `${pruned.replace(/\n+$/u, "")}\n\n${undescribedSection(rows)}`;
  const nextReadme = readmeSource.slice(0, region.start) + nextBody + readmeSource.slice(region.end);
  const changed = nextReadme !== readmeSource;
  if (changed) fs.writeFileSync(readmePath, nextReadme);
  return {changed, added: missing, removed: [...stale].sort(), result};
}

// A shared row loses only the removed names; a row naming nothing current goes.
function pruneRow(line, stale) {
  const names = rowFunctionNames(line);
  if (names.length === 0 || !names.some((name) => stale.has(name))) return [line];
  const kept = names.filter((name) => !stale.has(name));
  if (kept.length === 0) return [];
  const firstCell = /^\|\s*([^|]+?)\s*\|/u.exec(line);
  const separator = firstCell[1].includes(" / ") ? " / " : ", ";
  return [`| ${kept.map((name) => `\`${name}\``).join(separator)} |${line.slice(firstCell[0].length)}`];
}

function undescribedSection(rows) {
  return [
    UNDESCRIBED_HEADING,
    "",
    "`--write` adds each export missing from this inventory here; move its row to its section and describe it.",
    "",
    "| Function | File | Purpose |",
    "|----------|------|---------|",
    ...rows,
    "",
  ].join("\n");
}

function sourceFileFor(root, specifier) {
  if (!specifier) return "src/index.ts";
  const relative = path.posix.join("src", specifier.replace(/^\.\//u, "").replace(/\.js$/u, ""));
  for (const candidate of [`${relative}.ts`, `${relative}/index.ts`]) {
    if (fs.existsSync(path.join(root, "functions", candidate))) return candidate;
  }
  return relative;
}

function parseArgs(rawArgs) {
  const parsed = {
    help: false,
    json: false,
    root: null,
    write: false,
  };
  for (let index = 0; index < rawArgs.length; index += 1) {
    const arg = rawArgs[index];
    if (arg === "--help" || arg === "-h") {
      parsed.help = true;
    } else if (arg === "--json") {
      parsed.json = true;
    } else if (arg === "--check") {
      // The default mode, accepted explicitly.
    } else if (arg === "--write") {
      parsed.write = true;
    } else if (arg === "--root") {
      parsed.root = path.resolve(requireValue(rawArgs, (index += 1), arg));
    } else {
      console.error(`Unknown argument: ${arg}`);
      process.exit(2);
    }
  }
  return parsed;
}

function requireValue(argsList, index, flag) {
  const value = argsList[index];
  if (value == null || value.startsWith("--")) {
    console.error(`Missing value for ${flag}`);
    process.exit(2);
  }
  return value;
}

function printFindings(result) {
  console.error(`Functions README inventory check failed (${result.findings.length} finding(s)).`);
  for (const finding of result.findings) {
    console.error(`- ${finding.function}: ${finding.reason}`);
  }
  if (result.findings.some((finding) => finding.rule !== "undescribedReadmeFunction")) {
    console.error("Run `node tool/audit/check_fn_readme_inventory.mjs --write` to add missing rows and drop removed ones.");
  }
}

function runCli() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) {
    console.log(`Usage:
  node tool/audit/check_fn_readme_inventory.mjs
  node tool/audit/check_fn_readme_inventory.mjs --json
  node tool/audit/check_fn_readme_inventory.mjs --check
  node tool/audit/check_fn_readme_inventory.mjs --write

Diffs functions/src/index.ts exports against current Function inventory rows in
functions/README.md in both directions (--check, the default, fails on drift),
and fails on a row that does not say what its function does.
Historical mentions outside those rows are ignored. --write rewrites the rows
between the README's fn-inventory markers: removed exports leave, missing
exports gain a row under "Not yet described" for you to describe, and every
other row and description is kept.`);
    return;
  }

  const root = args.root ?? fromRepo();
  if (args.write) {
    let written;
    try {
      written = writeFunctionReadmeInventory({root});
    } catch (error) {
      console.error(error.message);
      process.exit(1);
    }
    const after = scanFunctionReadmeInventory({root});
    if (args.json) console.log(JSON.stringify({...after, written: {changed: written.changed, added: written.added, removed: written.removed}}, null, 2));
    else {
      console.log(written.changed ?
        `Updated functions/README.md inventory (${written.added.length} row(s) added, ${written.removed.length} removed export(s) dropped).` :
        "functions/README.md inventory is already current.");
    }
    if (after.findings.length > 0) {
      if (!args.json) printFindings(after);
      process.exit(1);
    }
    return;
  }

  const result = scanFunctionReadmeInventory({root});
  if (args.json) console.log(JSON.stringify(result, null, 2));
  if (result.findings.length > 0) {
    if (!args.json) printFindings(result);
    process.exit(1);
  }
  if (!args.json) {
    console.log(`Functions README inventory check passed (${result.exports.length} export(s) checked).`);
  }
}
