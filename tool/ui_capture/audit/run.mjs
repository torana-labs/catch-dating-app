#!/usr/bin/env node
// UI audit: renders every capture in one app's catalog with the measuring
// probe, scores the measurements against audit_rules.json, and writes
// report.json and a static index.html under build/ui_audit/<app>/<run-id>/.
// Report only: it exits 0 unless --strict or --counts is passed.
import fs from "node:fs";
import path from "node:path";
import {spawnSync} from "node:child_process";
import {parseArgs} from "node:util";
import {repoRoot} from "../../lib/repo_paths.mjs";
import {captureCatalogs, capturePackageDir} from "../lib/capture_catalog_sources.mjs";
import {diffReports} from "./lib/baseline.mjs";
import {compareCounts, countReport, countsMessage, defaultCountsPath, LARGE_TEXT, largeTextCountsPath, loweredCounts, readCounts, whyNotCounted, writeCounts} from "./lib/counts.mjs";
import {APPS, appCoverage} from "./lib/coverage.mjs";
import {DEFAULT_CLOCK, fixedClockEnv, parseClock} from "./lib/fixed_clock.mjs";
import {renderHtml} from "./lib/html.mjs";
import {comparePictures} from "./lib/pictures.mjs";
import {buildReport} from "./lib/report.mjs";
import {defaultRulesPath, loadRules} from "./lib/rules.mjs";

const HELP = `Usage: node tool/ui_capture/audit/run.mjs --app <host|consumer> [options]

Renders every capture in the app's catalog at 390x812 and 320x568 (wide
entries at their own device size), measures each full page, scores it against
the rules file and writes build/ui_audit/<app>/<run-id>/ with report.json,
index.html, and per screen and width the measurement JSON, the text-fit
findings and a PNG.

Options:
  --app <app>             App whose catalog to audit: host (default) or consumer,
                          the guest app.
  --ids <ids>             Comma-separated capture ids to limit the run.
  --text-scale <scale>    Text scale for every render, e.g. 1.3. Default 1.0.
  --phones <sizes>        Phone sizes. Default 390x812,320x568 (first counts first).
  --platform <platform>   Platform to draw as: ios (default) or android, whose lists
                          Host sets in Android's own look.
  --no-full-page          Render one screen only, as the capture runner does.
  --max-height <points>   Full-page height cap. Default 10000.
  --pixel-ratio <ratio>   PNG pixel ratio. Default 1.
  --clock <moment>        The moment every picture is drawn at, in UTC. Default
                          ${DEFAULT_CLOCK}. Needs Linux and a C compiler;
                          without them the pictures show the real time, and the
                          run says so.
  --run-id <id>           Run directory name. Default: a timestamp.
  --out <dir>             Parent of run directories. Default build/ui_audit/<app>.
  --baseline <run-dir>    Compare with an earlier run (a run directory, or
                          "previous" for the newest other run under --out).
  --same-pictures         With --baseline: exit 1 when a picture differs. Two runs
                          of one commit with two --clock moments name every
                          capture that reads the phone's own clock.
  --rescore <run-dir>     Score an existing run again (new rules) without Flutter.
  --rules <file>          Rules file. Default tool/ui_capture/audit/audit_rules.json.
  --counts <check|lower>  Hold the run against the kept counts per page and check, in
                          tool/ui_capture/audit/audit_counts.json. check exits 1
                          when a count went up or has no number yet, and only
                          prints one that went down. lower writes the
                          lower numbers, and still exits 1 for one that went up.
                          Needs a full run at 390x812, on Linux. With
                          --text-scale 2 it holds only what doesn't fit, against
                          audit_counts_large_text.json.
  --counts-file <file>    Counts file. Default tool/ui_capture/audit/audit_counts.json.
  --strict                Exit 1 when a render fails or any problem is found.
  -h, --help              Show this help.

Flutter must be on PATH (the pinned SDK). Never run it beside another
Flutter test or analyzer process.
`;

export function parseCli(argv) {
  const {values} = parseArgs({
    args: argv,
    options: {
      app: {type: "string"},
      ids: {type: "string"},
      "text-scale": {type: "string"},
      phones: {type: "string"},
      platform: {type: "string"},
      "no-full-page": {type: "boolean"},
      "max-height": {type: "string"},
      "pixel-ratio": {type: "string"},
      clock: {type: "string"},
      "same-pictures": {type: "boolean"},
      "run-id": {type: "string"},
      out: {type: "string"},
      baseline: {type: "string"},
      rescore: {type: "string"},
      rules: {type: "string"},
      strict: {type: "boolean"},
      counts: {type: "string"},
      "counts-file": {type: "string"},
      help: {type: "boolean", short: "h"},
    },
    strict: true,
    allowPositionals: false,
  });
  const app = values.app ?? "host";
  if (!values.help && !APPS[app]) throw new Error(`--app must be one of ${Object.keys(APPS).join(", ")}.`);
  const number = (flag, fallback) => {
    if (values[flag] === undefined) return fallback;
    const n = Number(values[flag]);
    if (!Number.isFinite(n) || n <= 0) throw new Error(`--${flag} must be a positive number.`);
    return n;
  };
  const phones = values.phones ?? "390x812,320x568";
  if (!/^\d+x\d+(,\d+x\d+)*$/u.test(phones)) throw new Error("--phones must look like 390x812,320x568.");
  const platform = values.platform ?? "ios";
  if (!["ios", "android"].includes(platform)) throw new Error("--platform must be ios or android.");
  if (values.counts !== undefined && !["check", "lower"].includes(values.counts)) throw new Error("--counts must be check or lower.");
  if (values["same-pictures"] && !values.baseline) throw new Error("--same-pictures needs --baseline.");
  const ids = values.ids ? values.ids.split(",").map(s => s.trim()).filter(Boolean) : null;
  return {
    help: Boolean(values.help),
    app,
    ids: ids && ids.length ? ids : null,
    textScale: number("text-scale", 1),
    phones,
    platform,
    fullPage: !values["no-full-page"],
    maxHeight: number("max-height", 10000),
    pixelRatio: number("pixel-ratio", 1),
    runId: values["run-id"] ?? null,
    out: values.out ?? path.join("build", "ui_audit", app),
    baseline: values.baseline ?? null,
    rescore: values.rescore ?? null,
    rules: values.rules ?? defaultRulesPath,
    strict: Boolean(values.strict),
    counts: values.counts ?? null,
    countsFile: values["counts-file"] ?? (number("text-scale", 1) === LARGE_TEXT ? largeTextCountsPath : defaultCountsPath),
    clock: parseClock(values.clock ?? DEFAULT_CLOCK),
    samePictures: Boolean(values["same-pictures"]),
  };
}

export function timestampRunId(date = new Date()) {
  const p = n => String(n).padStart(2, "0");
  return `${date.getFullYear()}${p(date.getMonth() + 1)}${p(date.getDate())}-${p(date.getHours())}${p(date.getMinutes())}${p(date.getSeconds())}`;
}

/** The newest run directory under `outDir` other than `exclude`. */
export function previousRun(outDir, exclude) {
  if (!fs.existsSync(outDir)) return null;
  const runs = fs.readdirSync(outDir)
    .filter(name => fs.existsSync(path.join(outDir, name, "report.json")))
    .map(name => path.join(outDir, name))
    .filter(dir => path.resolve(dir) !== path.resolve(exclude ?? ""))
    .sort((a, b) => fs.statSync(b).mtimeMs - fs.statSync(a).mtimeMs);
  return runs[0] ?? null;
}

/** The throwaway test file that wires the app's catalog to the probe. */
export function probeEntrySource(catalogIndexAbsolute) {
  return `// Generated by tool/ui_capture/audit/run.mjs for one audit run.
import 'package:catch_test_support/ui_captures/audit/ui_audit_probe.dart';
import '${new URL(`file://${catalogIndexAbsolute}`).href}' as catalog;

void main() => runUiAuditProbe(
  catalogIds: () => [
    for (final entry in catalog.screenCaptureCatalog) entry.id,
    ...catalog.marketingScreenCaptures.keys,
  ],
  find: catalog.findScreenCapture,
);
`;
}

function renderRun(opts, runDir, fixedClock) {
  const half = captureCatalogs.find(c => c.id === APPS[opts.app].catalog);
  const probeDir = path.join(runDir, "_probe");
  fs.mkdirSync(probeDir, {recursive: true});
  const entry = path.join(probeDir, `${opts.app}_ui_audit_test.dart`);
  fs.writeFileSync(entry, probeEntrySource(path.join(repoRoot, half.index)));
  const packageDir = path.join(repoRoot, capturePackageDir(half.runner));
  const args = ["test", entry, "--concurrency=1"];
  // An installed workspace resolves without touching lock files.
  if (fs.existsSync(path.join(repoRoot, ".dart_tool", "package_config.json"))) args.push("--no-pub");
  console.log(`Rendering ${opts.ids ? opts.ids.length + " capture(s)" : "every capture"} of the ${opts.app} catalog into ${path.relative(repoRoot, runDir)}`);
  const started = Date.now();
  if (!fixedClock) console.warn("These pictures show the real time: fixing the date needs Linux and a C compiler (cc).");
  const result = spawnSync("flutter", args, {
    cwd: packageDir,
    stdio: "inherit",
    env: {
      ...process.env,
      ...fixedClock,
      UI_AUDIT_OUT: runDir,
      UI_AUDIT_IDS: (opts.ids ?? []).join(","),
      UI_AUDIT_PHONE: opts.phones,
      UI_AUDIT_PLATFORM: opts.platform,
      UI_AUDIT_WIDE_MIN: "600",
      UI_AUDIT_TEXT_SCALE: String(opts.textScale),
      UI_AUDIT_DPR: String(opts.pixelRatio),
      UI_AUDIT_FULL_PAGE: opts.fullPage ? "1" : "0",
      UI_AUDIT_MAX_HEIGHT: String(opts.maxHeight),
    },
  });
  if (result.error) throw new Error(`Could not start flutter: ${result.error.message}`);
  console.log(`Flutter finished with status ${result.status} after ${Math.round((Date.now() - started) / 1000)} s.`);
  if (!fs.existsSync(path.join(runDir, "catalog.json"))) {
    throw new Error("The probe wrote no catalog.json; the Flutter test did not load. See the output above.");
  }
  return result.status ?? 1;
}

/** Earlier PNGs for the compare view, as paths relative to the run dir. */
function baselineImages(baseReport, baseDir, runDir) {
  const out = {};
  for (const s of baseReport.screens ?? []) {
    for (const v of s.variants ?? []) {
      if (!v.png) continue;
      (out[s.id] ??= {})[v.label] = path.relative(runDir, path.join(baseDir, v.png)).split(path.sep).join("/");
    }
  }
  return out;
}

export function printSummary(report, runDir) {
  const lines = [];
  const t = report.totals;
  lines.push("", `UI audit ${report.app} · run ${report.runId}`);
  lines.push(`Screens ${t.screens} · renders ${t.renders} · failures ${t.failures} · own problems on ${t.screensWithOwnProblems} · text fit on ${t.screensWithFitProblems} · clean ${t.clean} · points ${t.points}`);
  for (const s of report.summary) {
    const label = s.label;
    lines.push("", `Checks at ${label === "wide" ? "own wide size" : label + " wide"} (${s.screens} screens): breaks / screens`);
    for (const c of s.checks) if (c.breaks) lines.push(`  ${c.check.padEnd(14)} ${String(c.breaks).padStart(5)} ${String(c.screens).padStart(5)}   ${c.mostly.slice(0, 3).map(m => `${m[0]} (${m[1]})`).join("; ")}`);
    for (const [name, fit] of [["fit", s.fit], ["fitLargeText", s.largeTextFit]]) {
      lines.push(`  ${name.padEnd(14)} ${String(fit.cut + fit.broken + fit.overflow).padStart(5)} ${String(fit.screens).padStart(5)}   cut ${fit.cut}; broken ${fit.broken}; overflow ${fit.overflow}; other errors ${fit.errors}`);
    }
  }
  lines.push("", "Kit-wide findings (screens):");
  for (const k of report.kitWide.slice(0, 12)) lines.push(`  ${String(k.screens.length).padStart(4)}  ${k.text}`);
  lines.push("", "Top 10 screens by points:");
  for (const s of report.top.slice(0, 10)) lines.push(`  ${String(s.score).padStart(4)}  ${s.id}`);
  if (report.samePictures?.length) {
    lines.push("", `Captures with the very same picture (${report.samePictures.length} groups):`);
    for (const g of report.samePictures) lines.push(`  @${g.variant} ${g.ids.join(" = ")}`);
  }
  if (report.coverage) {
    const c = report.coverage.totals;
    lines.push("", `Coverage: ${c.routes} routes, ${c.covered} covered by another route's captures, ${c.uncaptured} with no capture (${c.uncapturedScreens} screens), captured routes missing empty ${c.missingEmpty}, error ${c.missingError}, loading ${c.missingLoading}`);
  }
  if (report.baseline) {
    const b = report.baseline;
    lines.push("", `Since ${b.baseRunId}: points ${b.points.before} -> ${b.points.after}; improved ${b.screens.improved.length}, regressed ${b.screens.regressed.length}, new ${b.screens.new.length}, removed ${b.screens.removed.length}${b.limited ? ` (only the ${b.comparedScreens} shared screens compared)` : ""}`);
    if (b.pictures) {
      const {same, changed} = b.pictures;
      lines.push(`  pictures the same ${same}, changed ${changed.length}${changed.length ? `: ${changed.slice(0, 20).join(", ")}${changed.length > 20 ? `, and ${changed.length - 20} more` : ""}` : ""}`);
    }
    for (const c of b.checks.slice(0, 15)) lines.push(`  ${c.status.padEnd(9)} ${c.variant.padEnd(5)} ${c.check.padEnd(14)} ${c.before ? c.before.breaks : 0} -> ${c.after ? c.after.breaks : 0}`);
  }
  if (report.failures.length) {
    lines.push("", `Failures (${report.failures.length}):`);
    for (const f of report.failures.slice(0, 10)) lines.push(`  ${f.id}${f.variant ? " @" + f.variant : ""}: ${f.reason}`);
  }
  lines.push("", `Report: ${path.join(runDir, "index.html")}`);
  console.log(lines.join("\n"));
}

/** Holds `report` against the kept counts; the exit code, 0 when they agree. */
export function holdCounts(report, {app, mode, file, os = process.platform, log = console.log}) {
  const why = whyNotCounted(report, {os});
  if (why) {
    log(`\nCounts: not compared, because ${why}.`);
    return 1;
  }
  const all = fs.existsSync(file) ? readCounts(file) : {};
  const counted = countReport(report);
  let result = compareCounts(all[app], counted);
  if (mode === "lower" && (!result.passed || result.down.length)) {
    writeCounts({...all, [app]: loweredCounts(all[app], counted)}, file);
    log(`\nWrote ${path.relative(repoRoot, file)}.`);
    result = compareCounts(readCounts(file)[app], counted);
  }
  log(["", `Counts of ${app}:`, ...countsMessage(app, result).map(line => `  ${line}`)].join("\n"));
  return result.passed ? 0 : 1;
}

/** The moment the run to compare with was drawn at: null for the real time, undefined without such a run. */
function baselineClock(baseline, outDir, runDir) {
  const dir = baseline === "previous" ? previousRun(outDir, runDir) : baseline && path.resolve(repoRoot, baseline);
  const file = dir && path.join(dir, "report.json");
  return file && fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, "utf8")).options?.clock ?? null : undefined;
}

/** Why pictures drawn at `clock` can't be compared with ones drawn at `base`, or null when they can. */
export function clockMismatch(clock, base) {
  if (base === undefined || clock === base) return null;
  const name = moment => moment ? `${moment} UTC` : "the real time";
  return `These pictures would be drawn at ${name(clock)}, and the run to compare with was drawn at ${name(base)}. Every date would differ. Draw that run again, or pass its --clock.`;
}

export async function main(argv = process.argv.slice(2)) {
  let opts;
  try {
    opts = parseCli(argv);
  } catch (error) {
    console.error(error.message);
    console.error("Run with --help for usage.");
    return 64;
  }
  if (opts.help) {
    console.log(HELP);
    return 0;
  }
  const {rules, sha256} = loadRules(path.resolve(repoRoot, opts.rules));
  const outDir = path.resolve(repoRoot, opts.out);
  let runDir;
  let flutterStatus = 0;
  let renderOptions = {ids: opts.ids, phones: opts.phones};
  if (opts.rescore) {
    runDir = path.resolve(repoRoot, opts.rescore);
    const old = path.join(runDir, "report.json");
    if (fs.existsSync(old)) renderOptions = JSON.parse(fs.readFileSync(old, "utf8")).options ?? renderOptions;
  } else {
    const runId = opts.runId ?? timestampRunId();
    runDir = path.join(outDir, runId);
    if (fs.existsSync(runDir)) {
      console.error(`${path.relative(repoRoot, runDir)} already exists; pass another --run-id.`);
      return 64;
    }
    const fixedClock = fixedClockEnv(opts.clock, path.join(runDir, "_probe"));
    renderOptions.clock = fixedClock ? opts.clock : null;
    const wrong = opts.samePictures ? null : clockMismatch(renderOptions.clock, baselineClock(opts.baseline, outDir, runDir));
    if (wrong) {
      fs.rmSync(runDir, {recursive: true, force: true});
      console.error(wrong);
      return 1;
    }
    fs.mkdirSync(runDir, {recursive: true});
    flutterStatus = renderRun(opts, runDir, fixedClock);
  }
  const rendered = new Set();
  const report = buildReport({
    runDir,
    rules,
    rulesInfo: {path: path.relative(repoRoot, path.resolve(repoRoot, opts.rules)), sha256, version: rules.version},
    app: opts.app,
    appName: APPS[opts.app].name,
    runId: path.basename(runDir),
    options: {ids: renderOptions.ids ?? null, phonesArg: renderOptions.phones ?? opts.phones, clock: renderOptions.clock ?? null, flutterStatus},
    coverage: null,
  });
  for (const s of report.screens) rendered.add(s.id);
  report.coverage = appCoverage(opts.app, {rendered});

  let images = {};
  const baseArg = opts.baseline === "previous" ? previousRun(outDir, runDir) : opts.baseline && path.resolve(repoRoot, opts.baseline);
  if (opts.baseline && !baseArg) console.error("No earlier run to compare with.");
  if (baseArg) {
    const baseFile = path.join(baseArg, "report.json");
    if (!fs.existsSync(baseFile)) {
      console.error(`${baseFile} does not exist; no baseline comparison.`);
    } else {
      const base = JSON.parse(fs.readFileSync(baseFile, "utf8"));
      report.baseline = diffReports(base, report);
      report.baseline.baseDir = path.relative(runDir, baseArg).split(path.sep).join("/");
      images = baselineImages(base, baseArg, runDir);
      report.baseline.pictures = comparePictures(base, baseArg, report, runDir);
    }
  }
  fs.writeFileSync(path.join(runDir, "report.json"), `${JSON.stringify(report)}\n`);
  fs.writeFileSync(path.join(runDir, "index.html"), renderHtml(report, {baselineImages: images}));
  printSummary(report, runDir);
  const changedPictures = report.baseline?.pictures?.changed ?? [];
  if (opts.samePictures && (!report.baseline || changedPictures.length)) {
    console.error(report.baseline
      ? `--same-pictures: ${changedPictures.length} picture(s) differ: ${changedPictures.join(", ")}.`
      : "--same-pictures: there is no run to compare with.");
    return 1;
  }
  if (opts.strict) {
    const problems = report.failures.length + report.screens.reduce((n, s) => n + s.issues.length + s.kit.length, 0);
    if (problems || flutterStatus !== 0) {
      console.error(`--strict: ${report.failures.length} failure(s) and ${problems - report.failures.length} problem(s).`);
      return 1;
    }
  }
  if (opts.counts) return holdCounts(report, {app: opts.app, mode: opts.counts, file: path.resolve(repoRoot, opts.countsFile)});
  return 0;
}

if (import.meta.url === new URL(`file://${process.argv[1]}`).href) {
  main().then(code => process.exit(code), error => {
    console.error(error.stack ?? error.message);
    process.exit(1);
  });
}
