#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";
import {contextPackageRoots, pagesPackageRoots} from "../lib/catch_source_roots.mjs";

// Promoted context packages keep their package path, like platform and apps.
// The shared pages and every context package, measured as lib/ was.
const contextRoots = [...pagesPackageRoots(fromRepo()), ...contextPackageRoots(fromRepo())];

const isCliEntrypoint =
  process.argv[1] != null &&
  path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);

if (isCliEntrypoint) {
  runCli(process.argv.slice(2));
}

export function buildCoverageReport(lcovSource) {
  const files = parseLcov(lcovSource);
  const handwrittenFiles = files.filter((file) => !isGeneratedDartPath(file.path));
  const generatedFiles = files.filter((file) => isGeneratedDartPath(file.path));
  const features = aggregateByFeature(handwrittenFiles);

  return {
    schemaVersion: 1,
    policy: "visibility_only_no_global_threshold",
    summary: summarize(handwrittenFiles),
    observedInstrumented: summarize(files),
    excludedGeneratedOrConfig: summarize(generatedFiles),
    features,
  };
}

export function parseLcov(source) {
  return [...parseLineHits(source).entries()]
    .map(([filePath, lineHits]) => ({
      path: filePath,
      linesFound: lineHits.size,
      linesHit: [...lineHits.values()].filter((hits) => hits > 0).length,
    }))
    .sort((a, b) => a.path.localeCompare(b.path));
}

function parseLineHits(source) {
  const byPath = new Map();
  let currentPath = null;

  for (const line of String(source).split(/\r?\n/u)) {
    if (line.startsWith("SF:")) {
      currentPath = normalizeSourcePath(line.slice(3));
      if (!byPath.has(currentPath)) byPath.set(currentPath, new Map());
      continue;
    }
    if (line === "end_of_record") {
      currentPath = null;
      continue;
    }
    if (currentPath == null || !line.startsWith("DA:")) continue;

    const [lineNumberSource, hitsSource] = line.slice(3).split(",", 2);
    const lineNumber = Number(lineNumberSource);
    const hits = Number(hitsSource);
    if (!Number.isInteger(lineNumber) || lineNumber <= 0 || !Number.isSafeInteger(hits) || hits < 0) {
      throw new Error(`Invalid LCOV line record: ${line}`);
    }
    const lineHits = byPath.get(currentPath);
    lineHits.set(lineNumber, Math.max(lineHits.get(lineNumber) ?? 0, hits));
  }

  return new Map([...byPath.entries()]
    .filter(([filePath]) => filePath === "lib" || filePath.startsWith("lib/") ||
      filePath.startsWith("packages/platform/lib/") || /^apps\/[^/]+\/lib\//u.test(filePath) ||
      contextRoots.some((root) => filePath.startsWith(`${root}/`))));
}

// The report measures whether a line was hit, not invocation counts. Max keeps
// repeated observations idempotent and makes the union independent of order.
export function mergeCoverageShards(sources, expectedShards) {
  if (!Number.isInteger(expectedShards) || expectedShards < 1 || sources.length !== expectedShards) {
    throw new Error(`Expected ${expectedShards} coverage shards; received ${sources.length}.`);
  }
  return mergeLcov(sources);
}

/**
 * Rewrites the relative `SF:` paths of an LCOV that `flutter test --coverage`
 * wrote in [packageDirectory] (`.`, `apps/<app>` or `packages/<package>`) to repository paths. Flutter
 * writes them relative to the package it ran in, so an app's own `lib/a.dart`
 * would otherwise read as the root package's.
 */
export function rebaseLcov(source, packageDirectory) {
  if (packageDirectory !== "." && !/^(?:apps|packages)\/[^/]+$/u.test(packageDirectory)) {
    throw new Error(`Unsupported test package directory: ${packageDirectory}`);
  }
  return String(source).split(/\r?\n/u).map((line) => {
    if (!line.startsWith("SF:")) return line;
    const sourcePath = line.slice(3).replaceAll("\\", "/");
    if (path.posix.isAbsolute(sourcePath) || /^[A-Za-z]:\//u.test(sourcePath)) return line;
    const rebased = path.posix.normalize(path.posix.join(packageDirectory, sourcePath));
    if (rebased === ".." || rebased.startsWith("../")) {
      throw new Error(`LCOV source outside the repository: ${sourcePath} (from ${packageDirectory})`);
    }
    return `SF:${rebased}`;
  }).join("\n");
}

/**
 * One shard's LCOV from the `flutter test --coverage` run of each package
 * group it ran: `[{packageDirectory, source}]`.
 */
export function combinePackageCoverage(runs) {
  if (runs.length === 0) throw new Error("No package coverage to combine.");
  return mergeLcov(runs.map(({packageDirectory, source}) => rebaseLcov(source, packageDirectory)));
}

function mergeLcov(sources) {
  for (const [index, source] of sources.entries()) {
    if (typeof source !== "string") throw new Error(`Invalid coverage input ${index}.`);
    parseLineHits(source); // Validate even when a test-only shard observes no lib/ lines.
  }
  return [...parseLineHits(sources.join("\n")).entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([filePath, lines]) => {
      const records = [...lines.entries()].sort(([a], [b]) => a - b);
      return [
        "TN:", `SF:${filePath}`,
        ...records.map(([line, hits]) => `DA:${line},${hits}`),
        `LF:${lines.size}`,
        `LH:${records.filter(([, hits]) => hits > 0).length}`,
        "end_of_record",
      ].join("\n");
    }).join("\n") + "\n";
}

export function renderCoverageMarkdown(report) {
  const summary = report.summary;
  const generated = report.excludedGeneratedOrConfig;
  const rows = report.features
    .map(
      (feature) =>
        `| ${feature.feature} | ${feature.linesHit} / ${feature.linesFound} | ` +
        `${formatPercent(feature.percent)} | ${feature.files} |`,
    )
    .join("\n");

  return `# Flutter coverage visibility

- Handwritten lines observed: ${summary.linesHit} / ${summary.linesFound} (${formatPercent(summary.percent)})
- Handwritten files observed: ${summary.files}
- Generated/config lines excluded from the headline: ${generated.linesFound}

This report is visibility-only. It intentionally does not impose an aggregate
percentage threshold; feature-level gaps should drive focused test decisions.
Files that the test process never loads are not represented in LCOV and are not
silently counted as covered.
Change-scoped runs include only selected tests; use nightly full-suite reports
when comparing overall coverage over time.

| Feature | Covered / observed lines | Coverage | Files |
| --- | ---: | ---: | ---: |
${rows || "| (none) | 0 / 0 | n/a | 0 |"}
`;
}

function aggregateByFeature(files) {
  const groups = new Map();
  for (const file of files) {
    const feature = featureForPath(file.path);
    const aggregate = groups.get(feature) ?? {
      feature,
      files: 0,
      linesFound: 0,
      linesHit: 0,
      percent: null,
    };
    aggregate.files += 1;
    aggregate.linesFound += file.linesFound;
    aggregate.linesHit += file.linesHit;
    groups.set(feature, aggregate);
  }

  return [...groups.values()]
    .map((entry) => ({
      ...entry,
      percent:
        entry.linesFound === 0 ? null : (entry.linesHit / entry.linesFound) * 100,
    }))
    .sort(
      (a, b) =>
        b.linesFound - a.linesFound || a.feature.localeCompare(b.feature),
    );
}

function summarize(files) {
  const linesFound = files.reduce((sum, file) => sum + file.linesFound, 0);
  const linesHit = files.reduce((sum, file) => sum + file.linesHit, 0);
  return {
    files: files.length,
    linesFound,
    linesHit,
    percent: linesFound === 0 ? null : (linesHit / linesFound) * 100,
  };
}

function normalizeSourcePath(sourcePath) {
  const platform = sourcePath.replaceAll("\\", "/").match(/(?:^|\/)((?:packages\/platform|apps\/[^/]+)\/lib\/.+)$/u);
  if (platform) return platform[1];
  const normalized = sourcePath.replaceAll("\\", "/");
  for (const root of contextRoots) {
    const index = normalized.lastIndexOf(`${root}/`);
    if (index === 0 || (index > 0 && normalized[index - 1] === "/")) return normalized.slice(index);
  }
  const libIndex = normalized.lastIndexOf("/lib/");
  if (libIndex >= 0) return normalized.slice(libIndex + 1);
  return normalized.replace(/^\.?\//u, "");
}

function featureForPath(filePath) {
  if (filePath.startsWith("packages/platform/lib/")) return "platform";
  const contextRoot = contextRoots.find((root) => filePath.startsWith(`${root}/`));
  if (contextRoot) return contextRoot.split("/")[1];
  const app = filePath.match(/^apps\/([^/]+)\/lib\/(.+)$/u);
  if (app) return app[2].includes("/") ? `${app[1]}/${app[2].split("/", 1)[0]}` : `${app[1]} (app root)`;
  const relative = filePath.replace(/^lib\/?/u, "");
  if (!relative.includes("/")) return "(app root)";
  return relative.split("/", 1)[0];
}

function isGeneratedDartPath(filePath) {
  return (
    filePath.endsWith(".g.dart") ||
    filePath.endsWith(".freezed.dart") ||
    filePath.startsWith("packages/l10n/lib/generated/") ||
    /^lib\/firebase_options(?:_[^/]+)?\.dart$/u.test(filePath)
  );
}

function formatPercent(value) {
  return value == null ? "n/a" : `${value.toFixed(1)}%`;
}

/**
 * The LCOV of each downloaded coverage shard artifact under [directory]: one
 * subdirectory per artifact. actions/download-artifact extracts a lone matching
 * artifact straight into [directory], so a single expected shard may also be
 * an `lcov.info` file at its top level.
 */
export function readShardSources(directory, expectedShards) {
  const entries = fs.readdirSync(directory, {withFileTypes: true});
  if (expectedShards === 1 && entries.length > 0 && entries.every((entry) => !entry.isDirectory())) {
    const lcov = path.join(directory, "lcov.info");
    if (!fs.existsSync(lcov) || !fs.lstatSync(lcov).isFile()) {
      throw new Error("Invalid coverage shard: the single artifact has no lcov.info.");
    }
    return [fs.readFileSync(lcov, "utf8")];
  }
  if (entries.some((entry) => !entry.isDirectory())) {
    throw new Error("Coverage shard input must contain only artifact directories.");
  }
  return entries.sort((a, b) => a.name.localeCompare(b.name)).map((entry) => {
    const lcov = path.join(directory, entry.name, "lcov.info");
    if (!fs.existsSync(lcov) || !fs.lstatSync(lcov).isFile()) throw new Error(`Invalid coverage shard: ${entry.name}`);
    return fs.readFileSync(lcov, "utf8");
  });
}

function runCli(argv) {
  const args = parseArgs(argv);
  if (args.packageLcov.length > 0) {
    if (!args.output) throw new Error("--package-lcov requires --output.");
    const runs = args.packageLcov.map((packageDirectory) => {
      const lcov = path.resolve(fromRepo(), packageDirectory, "coverage/lcov.info");
      if (!fs.existsSync(lcov)) throw new Error(`LCOV file not found: ${path.relative(fromRepo(), lcov)}`);
      return {packageDirectory, source: fs.readFileSync(lcov, "utf8")};
    });
    const combined = combinePackageCoverage(runs);
    const output = path.resolve(fromRepo(), args.output);
    fs.mkdirSync(path.dirname(output), {recursive: true});
    fs.writeFileSync(output, combined);
    console.log(`Combined ${runs.length} package coverage runs into ${args.output}.`);
    return;
  }
  if (args.mergeShards) {
    if (!args.output) throw new Error("--merge-shards requires --output.");
    const directory = path.resolve(fromRepo(), args.mergeShards);
    const sources = readShardSources(directory, args.expectedShards);
    const output = path.resolve(fromRepo(), args.output);
    fs.mkdirSync(path.dirname(output), {recursive: true});
    fs.writeFileSync(output, mergeCoverageShards(sources, args.expectedShards));
    console.log(`Merged ${sources.length} coverage shards into ${args.output}.`);
    return;
  }
  const lcovPath = path.resolve(fromRepo(), args.lcov);
  if (!fs.existsSync(lcovPath)) {
    throw new Error(
      `LCOV file not found: ${args.lcov}. Run flutter test --coverage first.`,
    );
  }
  const report = buildCoverageReport(fs.readFileSync(lcovPath, "utf8"));
  const rendered =
    args.format === "json"
      ? `${JSON.stringify(report, null, 2)}\n`
      : renderCoverageMarkdown(report);

  if (args.output == null) {
    process.stdout.write(rendered);
    return;
  }
  const outputPath = path.resolve(fromRepo(), args.output);
  fs.mkdirSync(path.dirname(outputPath), {recursive: true});
  fs.writeFileSync(outputPath, rendered);
  console.log(`Wrote ${path.relative(fromRepo(), outputPath)}.`);
}

function parseArgs(argv) {
  const args = {
    lcov: "coverage/lcov.info",
    format: "markdown",
    output: null,
    mergeShards: null,
    expectedShards: null,
    packageLcov: [],
  };
  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index];
    if (arg === "--lcov") args.lcov = requireValue(argv, ++index, arg);
    else if (arg === "--format") args.format = requireValue(argv, ++index, arg);
    else if (arg === "--output") args.output = requireValue(argv, ++index, arg);
    else if (arg === "--merge-shards") args.mergeShards = requireValue(argv, ++index, arg);
    else if (arg === "--expected-shards") args.expectedShards = Number(requireValue(argv, ++index, arg));
    else if (arg === "--package-lcov") args.packageLcov.push(requireValue(argv, ++index, arg));
    else if (arg === "--help" || arg === "-h") {
      printHelp();
      process.exit(0);
    } else {
      throw new Error(`Unknown argument: ${arg}`);
    }
  }
  if (!["markdown", "json"].includes(args.format)) {
    throw new Error("--format must be markdown or json.");
  }
  return args;
}

function requireValue(argv, index, flag) {
  const value = argv[index];
  if (value == null || value.startsWith("--")) {
    throw new Error(`${flag} requires a value.`);
  }
  return value;
}

function printHelp() {
  console.log(`Usage: node tool/test/flutter_coverage_report.mjs [options]

Options:
  --lcov <path>       LCOV input (default: coverage/lcov.info)
  --format <format>   markdown or json (default: markdown)
  --output <path>     Write the rendered report instead of stdout
  --merge-shards <directory>  Merge artifact subdirectories into LCOV at --output
  --expected-shards <count>   Required exact shard count when merging
  --package-lcov <directory>  A package directory (. or apps/<app>) whose
                              coverage/lcov.info joins one shard's LCOV at
                              --output, its paths rebased to the repository;
                              repeat once per package the shard ran
`);
}
