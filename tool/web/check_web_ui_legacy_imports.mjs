#!/usr/bin/env node
// @catch/web-ui publishes no legacy component, the web counterpart of
// tool/design/check_library_shims.mjs (#1522).
//
// A legacy export is a public export of an @catch/web-ui entry point
// (package.json "exports") whose declaration carries a @deprecated JSDoc tag,
// or that a CatchLegacy* module declares. The website and Admin have moved off
// all of them, so the check refuses every one: what an entry point does not
// export, TypeScript stops an app from importing. To replace a component, move
// its callers and take the old name out of the entry point in the same change.
// The library's own modules may still draw with a legacy part by relative
// import until that part is redrawn.
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import ts from "typescript";

const packageRoot = "packages/web-ui";
const packageName = "@catch/web-ui";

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

/** One finding per legacy export, naming its replacement. */
export function legacyExportFindings(root) {
  return [...legacyExports(root)].flatMap(([specifier, names]) =>
    [...names].map(([name, note]) => `${specifier} exports legacy ${name}${note ? ` (${note})` : ""}`)).sort();
}

function runCli(argv, root) {
  if (argv.length !== 1 || argv[0] !== "--check") {
    console.error("Usage: node tool/web/check_web_ui_legacy_imports.mjs --check");
    return 64;
  }
  const findings = legacyExportFindings(root);
  if (findings.length > 0) {
    console.error(`Legacy ${packageName} export check failed (${findings.length} finding(s)):`);
    findings.forEach((finding) => console.error(`- ${finding}`));
    console.error("Move its callers to the component that replaces it and stop exporting it in the same change.");
    return 1;
  }
  console.log(`Legacy ${packageName} export check passed: every entry point exports only current components.`);
  return 0;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
  process.exitCode = runCli(process.argv.slice(2), root);
}
