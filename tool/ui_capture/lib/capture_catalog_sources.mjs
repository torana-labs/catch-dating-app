import fs from "node:fs";
import path from "node:path";
import {repoRoot} from "../../lib/repo_paths.mjs";

// The screen capture catalog comes in two halves: guest and shared-page
// captures, and Host captures. Each half is an index plus one file per
// marketing capture, rendered by its own runner test from the package that
// holds it. Tools that read catalog entries read every file of both halves;
// none of them treats one index alone as the catalog.
export const captureCatalogs = [
  {
    id: "guest",
    index: "apps/consumer/test/ui_captures/catalog/screen_capture_catalog.dart",
    entriesDir: "apps/consumer/test/ui_captures/catalog/entries",
    runner: "apps/consumer/test/ui_captures/capture_runner_test.dart",
    testConfig: "apps/consumer/test/ui_captures/flutter_test_config.dart",
  },
  {
    id: "host",
    index: "apps/host/test/ui_captures/host_capture_catalog.dart",
    entriesDir: "apps/host/test/ui_captures/entries",
    runner: "apps/host/test/ui_captures/host_capture_runner_test.dart",
    testConfig: "apps/host/test/ui_captures/flutter_test_config.dart",
  },
];
export const captureCatalogIndexes = captureCatalogs.map(catalog => catalog.index);

/** The Flutter package folder that holds a repo path: apps/<app> or the root. */
export function capturePackageDir(file) {
  return file.match(/^(apps\/[^/]+)\//u)?.[1] ?? ".";
}

/** The catalog half whose index or entries folder holds `file`. */
export function captureCatalogOf(file) {
  return captureCatalogs.find(catalog => file === catalog.index ||
    file.startsWith(`${catalog.entriesDir}/`) ||
    path.posix.dirname(file) === path.posix.dirname(catalog.index)) ?? null;
}

/**
 * The marketing capture file that must declare the catalog entry `id`: the
 * existing entries/<id>.dart of either half, else the guest half's path.
 */
export function captureEntryPath(id, root = repoRoot) {
  const paths = captureCatalogs.map(catalog => `${catalog.entriesDir}/${id}.dart`);
  return paths.find(file => fs.existsSync(path.join(root, file))) ?? paths[0];
}

/** Repo-relative catalog files that declare entries: each index, its parts and every entry file. */
export function captureCatalogSourcePaths(root = repoRoot) {
  return captureCatalogs.flatMap(catalog => catalogSourcePaths(catalog, root));
}

/** One half's files: its index, the index's parts and its entry files. */
export function catalogSourcePaths(catalog, root = repoRoot) {
  const indexPath = path.join(root, catalog.index);
  if (!fs.existsSync(indexPath)) return [];
  const index = fs.readFileSync(indexPath, "utf8");
  const parts = [...index.matchAll(/^part\s+'([^']+)';/gmu)]
    .map(match => path.posix.join(path.posix.dirname(catalog.index), match[1]));
  const entriesDir = path.join(root, catalog.entriesDir);
  const entries = fs.existsSync(entriesDir)
    ? fs.readdirSync(entriesDir).filter(name => name.endsWith(".dart")).sort()
      .map(name => `${catalog.entriesDir}/${name}`)
    : [];
  return [catalog.index, ...parts, ...entries];
}

/** `{path, source}` for every catalog file, in captureCatalogSourcePaths order. */
export function readCaptureCatalogFiles(root = repoRoot) {
  return captureCatalogSourcePaths(root).map(file => ({
    path: file,
    source: fs.readFileSync(path.join(root, file), "utf8"),
  }));
}

/** Every catalog file's source, joined, for parsers that only need entry blocks. */
export function readCaptureCatalogSource(root = repoRoot) {
  return readCaptureCatalogFiles(root).map(file => file.source).join("\n");
}

/** Capture id to the catalog half that declares it, for every declared id. */
export function captureCatalogById(root = repoRoot) {
  const byId = new Map();
  for (const catalog of captureCatalogs) {
    for (const file of catalogSourcePaths(catalog, root)) {
      const source = fs.readFileSync(path.join(root, file), "utf8");
      for (const match of source.matchAll(/\bid:\s*'([^']+)'/gu)) byId.set(match[1], catalog);
    }
  }
  return byId;
}

/**
 * The one entry file that declares a marketing fixture key. Marketing entries
 * live alone in captureEntryPath(id), so a capture's render inputs start from
 * that file instead of the whole catalog.
 */
export function marketingEntryFile(fixtureKey, root = repoRoot) {
  const matches = captureCatalogs.flatMap(catalog => {
    const entriesDir = path.join(root, catalog.entriesDir);
    return (fs.existsSync(entriesDir) ? fs.readdirSync(entriesDir) : [])
      .filter(name => name.endsWith(".dart")).sort()
      .map(name => `${catalog.entriesDir}/${name}`);
  }).filter(file => marketingKeysIn(fs.readFileSync(path.join(root, file), "utf8")).includes(fixtureKey));
  if (matches.length !== 1) {
    const dirs = captureCatalogs.map(catalog => `${catalog.entriesDir}/`).join(" or ");
    throw new Error(`Marketing fixture ${fixtureKey} must be declared by exactly one file in ${dirs} (found ${matches.length}).`);
  }
  return matches[0];
}

function marketingKeysIn(source) {
  return [...source.matchAll(/\bmarketingFixtureKeys:\s*const\s*<String>\s*\[([\s\S]*?)\]/gu)]
    .flatMap(match => [...match[1].matchAll(/'([^']+)'/gu)].map(key => key[1]));
}
