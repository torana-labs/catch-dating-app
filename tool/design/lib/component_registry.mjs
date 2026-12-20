// The component registry, read and written in one place. Every tool that needs
// the assembled registry ({...header, components: [...]}) calls
// loadComponentRegistry, and every fixture seeds one with
// writeComponentRegistry, so where the records live is this module's business
// alone (docs/plans/parallel_lane_shared_files.md: one file per record, so
// parallel lanes that add components share no file).
import fs from "node:fs";
import path from "node:path";

import {repoRoot} from "../../lib/repo_paths.mjs";

/** The registry's entry file, which `$schema` and the docs name. */
export const registryPath = "design/components/catch.components.json";

/**
 * The repository paths whose change can change the assembled registry, as
 * globs: tool manifests and change detection list these.
 */
export const registryInputs = [registryPath];

/** Whether the repository at [root] has a component registry. */
export function hasComponentRegistry(root = repoRoot) {
  return fs.existsSync(path.join(root, registryPath));
}

/** The assembled registry of the repository at [root]. */
export function loadComponentRegistry(root = repoRoot) {
  const file = path.join(root, registryPath);
  let source;
  try {
    source = fs.readFileSync(file, "utf8");
  } catch (error) {
    throw new Error(`${registryPath} cannot be read: ${error.message}`);
  }
  try {
    return JSON.parse(source);
  } catch (error) {
    throw new Error(`${registryPath} is not valid JSON: ${error.message}`);
  }
}

/** The assembled registry's components, or [] when it has none. */
export function loadComponentRecords(root = repoRoot) {
  return loadComponentRegistry(root).components ?? [];
}

/**
 * Writes [registry] ({...header, components}) to the repository at [root], as
 * loadComponentRegistry reads it back. Fixtures seed registries through here.
 */
export function writeComponentRegistry(root, registry) {
  const file = path.join(root, registryPath);
  fs.mkdirSync(path.dirname(file), {recursive: true});
  fs.writeFileSync(file, `${JSON.stringify(registry, null, 2)}\n`);
}
