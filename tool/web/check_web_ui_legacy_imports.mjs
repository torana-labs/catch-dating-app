#!/usr/bin/env node
// Ratchet on legacy @catch/web-ui exports, the web counterpart of
// tool/design/check_library_shims.mjs (#1522).
//
// P2.1 named the system components in @catch/web-ui and kept the old ones for
// legacy callers until P7 deletes them. A legacy export is a public export of
// an @catch/web-ui entry point (package.json "exports") whose declaration
// carries a @deprecated JSDoc tag, or that a CatchLegacy* module declares.
//
// The baseline records the legacy exports and, per file under the web roots,
// the legacy exports it imports. A measured import the baseline does not
// record fails, so a new page or a redrawn one can never pick up a legacy
// component, and the importers record may not gain an entry against the merge
// base, so a PR cannot admit one by editing the baseline. A library PR that
// deprecates a component lists it under "deprecatedExports" by hand, so the
// rise is in its diff. Recorded entries that are no longer measured never
// fail; --update drops them. P7 brings both records to empty.
import {execFileSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import ts from "typescript";

export const baselinePath = "tool/web/web_ui_legacy_imports_baseline.json";
export const webRoots = ["website/src", "website/app", "admin/src"];
const packageRoot = "packages/web-ui";
const packageName = "@catch/web-ui";
const owner = "web_surface_architecture";
// The Flutter shim ratchet's target-zero phase: P7 deletes legacy exports on both stacks.
const targetPhase = "docs/app_architecture.md#phase-library-shims-reach-zero";
const sourceExtensions = new Set([".ts", ".tsx", ".mts", ".cts"]);
const object = (value) => value !== null && typeof value === "object" && !Array.isArray(value);
const sorted = (values) => [...new Set(values)].sort();

/** Import specifier → entry file, from the package's own "exports" map. */
export function packageEntries(root) {
  const manifest = JSON.parse(fs.readFileSync(path.join(root, packageRoot, "package.json"), "utf8"));
  const entries = new Map();
  for (const [subpath, target] of Object.entries(manifest.exports ?? {})) {
    const file = typeof target === "string" ? target : target.types ?? target.import;
    if (!file || !/\.[cm]?tsx?$/u.test(file)) continue;
    const specifier = subpath === "." ? packageName : `${packageName}/${subpath.replace(/^\.\//u, "")}`;
    entries.set(specifier, path.join(root, packageRoot, file));
  }
  return entries;
}

/** Legacy public exports per import specifier, each with its replacement note. */
export function legacyExports(root) {
  const entries = packageEntries(root);
  const program = ts.createProgram([...entries.values()], {
    allowJs: false,
    jsx: ts.JsxEmit.Preserve,
    module: ts.ModuleKind.ESNext,
    moduleResolution: ts.ModuleResolutionKind.Bundler,
    noEmit: true,
    skipLibCheck: true,
    target: ts.ScriptTarget.ES2022,
    types: [],
  });
  const checker = program.getTypeChecker();
  const result = new Map();
  for (const [specifier, file] of entries) {
    const source = program.getSourceFile(file);
    const module = source && checker.getSymbolAtLocation(source);
    const legacy = new Map();
    for (const exported of module ? checker.getExportsOfModule(module) : []) {
      const target = exported.flags & ts.SymbolFlags.Alias ? checker.getAliasedSymbol(exported) : exported;
      const note = legacyNote(target.declarations ?? []);
      if (note !== null) legacy.set(exported.name, note);
    }
    result.set(specifier, legacy);
  }
  return result;
}

function legacyNote(declarations) {
  for (const declaration of declarations) {
    const tag = ts.getJSDocDeprecatedTag(declaration);
    if (tag) return (ts.getTextOfJSDocComment(tag.comment) ?? "").replace(/\s+/gu, " ").trim();
  }
  const legacyModule = declarations.find((declaration) =>
    /^CatchLegacy[A-Z]/u.test(path.basename(declaration.getSourceFile().fileName)));
  return legacyModule ? `declared in legacy module ${path.basename(legacyModule.getSourceFile().fileName)}` : null;
}

/** The legacy names one source file imports or re-exports from @catch/web-ui. */
export function legacyImportsOf(text, fileName, legacy) {
  const source = ts.createSourceFile(fileName, text, ts.ScriptTarget.Latest, true,
    fileName.endsWith(".tsx") ? ts.ScriptKind.TSX : ts.ScriptKind.TS);
  const names = [];
  const namespaces = new Map();
  for (const statement of source.statements) {
    const specifier = statement.moduleSpecifier && ts.isStringLiteral(statement.moduleSpecifier)
      ? statement.moduleSpecifier.text : null;
    const known = specifier === null ? null : legacy.get(specifier);
    if (!known) continue;
    if (ts.isImportDeclaration(statement)) {
      const bindings = statement.importClause?.namedBindings;
      if (bindings && ts.isNamedImports(bindings)) {
        for (const element of bindings.elements) names.push((element.propertyName ?? element.name).text);
      } else if (bindings && ts.isNamespaceImport(bindings)) {
        namespaces.set(bindings.name.text, known);
      }
    } else if (ts.isExportDeclaration(statement)) {
      const clause = statement.exportClause;
      if (!clause) names.push(...known.keys());
      else if (ts.isNamedExports(clause)) {
        for (const element of clause.elements) names.push((element.propertyName ?? element.name).text);
      }
    }
  }
  if (namespaces.size > 0) {
    const visit = (node) => {
      const [left, right] = ts.isPropertyAccessExpression(node) ? [node.expression, node.name]
        : ts.isQualifiedName(node) ? [node.left, node.right] : [null, null];
      if (left && ts.isIdentifier(left) && namespaces.has(left.text) && namespaces.get(left.text).has(right.text)) {
        names.push(right.text);
      }
      ts.forEachChild(node, visit);
    };
    visit(source);
  }
  const all = new Map([...legacy.values()].flatMap((map) => [...map]));
  return sorted(names.filter((name) => all.has(name)));
}

function sourceFiles(root, relative) {
  const absolute = path.join(root, relative);
  if (!fs.existsSync(absolute)) return [];
  const files = [];
  for (const entry of fs.readdirSync(absolute, {withFileTypes: true})) {
    const file = `${relative}/${entry.name}`;
    if (entry.isDirectory()) {
      if (entry.name !== "node_modules") files.push(...sourceFiles(root, file));
    } else if (sourceExtensions.has(path.extname(entry.name)) && !entry.name.endsWith(".d.ts")) {
      files.push(file);
    }
  }
  return files;
}

/** The measured state: legacy exports, and the legacy names each web-root file imports. */
export function measure(root) {
  const legacy = legacyExports(root);
  const notes = new Map([...legacy.values()].flatMap((map) => [...map]));
  const importers = {};
  for (const file of webRoots.flatMap((relative) => sourceFiles(root, relative)).sort()) {
    const names = legacyImportsOf(fs.readFileSync(path.join(root, file), "utf8"), file, legacy);
    if (names.length > 0) importers[file] = names;
  }
  return {deprecatedExports: sorted(notes.keys()), importers, notes};
}

export function parseBaseline(document) {
  if (!object(document) || document.version !== 1 || document.owner !== owner || document.targetPhase !== targetPhase ||
      !Array.isArray(document.deprecatedExports) || !object(document.importers)) {
    throw new Error(`Invalid ${baselinePath}: needs version 1, owner ${owner}, targetPhase ${targetPhase}, ` +
      "deprecatedExports and importers");
  }
  const names = (values) => Array.isArray(values) && values.length > 0 &&
    values.every((name) => typeof name === "string" && /^[A-Za-z_$][\w$]*$/u.test(name)) &&
    new Set(values).size === values.length;
  if (!names(document.deprecatedExports) && document.deprecatedExports.length > 0) {
    throw new Error(`Invalid ${baselinePath}: deprecatedExports must be unique export names`);
  }
  for (const [file, imported] of Object.entries(document.importers)) {
    if (!webRoots.some((root) => file.startsWith(`${root}/`)) || file.split("/").includes("..") || !names(imported)) {
      throw new Error(`Invalid ${baselinePath}: importers.${file} must be a web-root file with unique names`);
    }
  }
  return document;
}

/** Only growth fails: against the recorded baseline, and the importers record against the merge base. */
export function ratchetFindings({measured, recorded, previous = null}) {
  const findings = [];
  const exportsAllowed = new Set(recorded.deprecatedExports);
  for (const name of measured.deprecatedExports) {
    if (!exportsAllowed.has(name)) {
      findings.push(`new legacy export ${name}: a library PR that deprecates a component lists it under ` +
        `deprecatedExports in ${baselinePath} by hand, so the rise is in its diff`);
    }
  }
  for (const [file, names] of Object.entries(measured.importers)) {
    const allowed = new Set(recorded.importers[file] ?? []);
    for (const name of names.filter((item) => !allowed.has(item))) {
      const note = measured.notes?.get(name);
      findings.push(`${file} imports legacy ${packageName} export ${name}${note ? ` (${note})` : ""}`);
    }
  }
  if (previous) {
    for (const [file, names] of Object.entries(recorded.importers)) {
      const before = new Set(previous.importers[file] ?? []);
      for (const name of names.filter((item) => !before.has(item))) {
        findings.push(`${baselinePath} gained importer ${file}: ${name}; the importers record may only shrink`);
      }
    }
  }
  return findings.sort();
}

/** Recorded entries that are no longer measured; never a failure. */
export function fixedAllowances({measured, recorded}) {
  const exportsNow = new Set(measured.deprecatedExports);
  let count = recorded.deprecatedExports.filter((name) => !exportsNow.has(name)).length;
  for (const [file, names] of Object.entries(recorded.importers)) {
    const now = new Set(measured.importers[file] ?? []);
    count += names.filter((name) => !now.has(name)).length;
  }
  return count;
}

export function serializeBaseline(measured) {
  return `${JSON.stringify({
    $comment: "Legacy @catch/web-ui exports and the web-root files that still import them (#1522). " +
      "A new import fails, and importers may only shrink against the merge base. A library PR that deprecates " +
      "a component adds it to deprecatedExports by hand. Drop fixed entries with " +
      "node tool/web/check_web_ui_legacy_imports.mjs --update. P7 deletes the legacy exports and empties both records.",
    version: 1,
    owner,
    targetPhase,
    deprecatedExports: measured.deprecatedExports,
    importers: measured.importers,
  }, null, 2)}\n`;
}

function previousBaseline(root) {
  const git = (args) => execFileSync("git", args, {cwd: root, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"]}).trim();
  const base = git(["merge-base", "origin/main", "HEAD"]);
  return git(["ls-tree", "--name-only", base, baselinePath])
    ? parseBaseline(JSON.parse(git(["show", `${base}:${baselinePath}`]))) : null;
}

function runCli(argv, root) {
  const known = new Set(["--check", "--update"]);
  const unknown = argv.filter((arg) => !known.has(arg));
  if (unknown.length > 0 || argv.length !== 1) {
    console.error("Usage: node tool/web/check_web_ui_legacy_imports.mjs --check|--update");
    return 64;
  }
  const measured = measure(root);
  const file = path.join(root, baselinePath);
  const previous = previousBaseline(root);
  if (argv[0] === "--update") {
    // An update may drop entries, never admit an import the merge base did not record.
    const findings = previous ? ratchetFindings({measured: {...measured, deprecatedExports: []}, recorded: previous}) : [];
    if (findings.length > 0) {
      console.error("Refusing to record new legacy imports:");
      findings.forEach((finding) => console.error(`- ${finding}`));
      return 1;
    }
    fs.writeFileSync(file, serializeBaseline(measured));
    console.log(`Recorded ${measured.deprecatedExports.length} legacy export(s) and ` +
      `${Object.keys(measured.importers).length} importing file(s) in ${baselinePath}.`);
    return 0;
  }
  const recorded = fs.existsSync(file) ? parseBaseline(JSON.parse(fs.readFileSync(file, "utf8"))) : null;
  if (!recorded) {
    console.error(`Missing ${baselinePath}; create it with --update.`);
    return 1;
  }
  const findings = ratchetFindings({measured, recorded, previous});
  if (findings.length > 0) {
    console.error(`Legacy @catch/web-ui import check failed (${findings.length} finding(s)):`);
    findings.forEach((finding) => console.error(`- ${finding}`));
    console.error("Use the system component the note names; the baseline cannot grow to admit a new import.");
    return 1;
  }
  const uses = Object.values(measured.importers).reduce((sum, names) => sum + names.length, 0);
  console.log(`Legacy @catch/web-ui import check passed: ${measured.deprecatedExports.length} legacy export(s), ` +
    `${uses} import(s) in ${Object.keys(measured.importers).length} file(s).`);
  const fixed = fixedAllowances({measured, recorded});
  if (fixed > 0) console.log(`${fixed} recorded entr${fixed === 1 ? "y is" : "ies are"} fixed; --update drops them.`);
  return 0;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
  process.exitCode = runCli(process.argv.slice(2), root);
}
