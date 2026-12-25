// Checks a tool's declared ciRequirements.setup against the executables its
// check commands run. CI installs only the declared setup (every Tools job
// also has Node, the Functions dependencies and the generated contracts), so
// a check that runs dart, flutter, rg or the root npm without declaring it
// would fail there with exit 127. This catches that gap before CI does.
//
// It reads each shell segment's executable: dart/flutter need flutter, rg
// needs ripgrep, and npm/npx need root-npm unless they target functions/. A
// Node script it runs needs root-npm when the script, or a repository file it
// imports at its top, imports a package. What a script loads later or spawns
// is out of its reach; those needs come from running the tool in its declared
// setup, and a missing toolchain there fails the check
// (tool_ci_requirements.test.mjs proves it fails, never skips).

import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const {dependencies, devDependencies} = JSON.parse(fs.readFileSync(path.join(repoRoot, "package.json"), "utf8"));
const rootPackages = new Set(Object.keys({...dependencies, ...devDependencies}));
const staticImport = /^(?:import\s*|(?:import|export)\b[^"'=;]*?\bfrom\s*)["']([^"']+)["']/gmu;

/** Whether loading a repository script loads a package the root package.json installs. */
function importsPackage(file, seen = new Set()) {
  // The Functions dependencies are installed in every Tools job.
  if (seen.has(file) || path.relative(repoRoot, file).startsWith("functions/")) return false;
  seen.add(file);
  if (!/\.(?:mjs|js)$/u.test(file) || !fs.existsSync(file)) return false;
  return [...fs.readFileSync(file, "utf8").matchAll(staticImport)].some(([, specifier]) =>
    specifier.startsWith(".") ? importsPackage(path.resolve(path.dirname(file), specifier), seen) : rootPackages.has(specifier.split("/").slice(0, specifier.startsWith("@") ? 2 : 1).join("/")));
}

function runsPackageImport(segment) {
  const words = segment.split(/\s+/u);
  return executableOf(segment) === "node" && !words.includes("--check") &&
    words.some((word) => /^[\w./-]+\.(?:mjs|js)$/u.test(word) && importsPackage(path.resolve(repoRoot, word)));
}

const executableRequirement = {dart: "flutter", flutter: "flutter", rg: "ripgrep", npm: "root-npm", npx: "root-npm"};

function segments(command) {
  return command.split(/&&|\|\||[;|]/u).map((segment) => segment.trim()).filter(Boolean);
}

function executableOf(segment) {
  // Leading VAR=value assignments are not the executable.
  return segment.split(/\s+/u).find((word) => !/^[A-Za-z_][A-Za-z0-9_]*=/u.test(word)) ?? "";
}

/** The setup requirements a tool's check commands invoke directly, each with the command that shows it. */
export function invokedSetupRequirements(tool) {
  const found = new Map();
  for (const check of tool.checks ?? []) {
    for (const segment of segments(check)) {
      const requirement = executableRequirement[executableOf(segment)] ?? (runsPackageImport(segment) ? "root-npm" : undefined);
      if (!requirement) continue;
      if (requirement === "root-npm" && /--prefix[\s=]+\.?\/?functions\b/u.test(segment)) continue;
      if (!found.has(requirement)) found.set(requirement, check);
    }
  }
  return [...found].map(([requirement, command]) => ({requirement, command}));
}

/** Requirements a declared tool's checks invoke but its ciRequirements.setup leaves out. */
export function missingSetupRequirements(tool) {
  if (!tool.ciRequirements) return [];
  const declared = new Set(tool.ciRequirements.setup);
  return invokedSetupRequirements(tool).filter(({requirement}) => !declared.has(requirement));
}
