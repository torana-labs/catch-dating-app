#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import {spawnSync} from "node:child_process";
import {repoRoot} from "../lib/repo_paths.mjs";
import {
  captureCatalogById,
  capturePackageDir,
  readCaptureCatalogSource,
} from "./lib/capture_catalog_sources.mjs";

const args = process.argv.slice(2);
const profile = valueAfter("--profile");
const profileConfig = captureProfile(profile);

if (args.includes("--help") || args.includes("-h")) {
  printHelp();
  process.exit(0);
}

const idsArg = valueAfter("--ids");
const ids =
  args.includes("--all") || idsArg === "all" || (!idsArg && profileConfig.allIds)
    ? readCatalogIds().join(",")
    : idsArg ?? "profile_self";
const outputDir = valueAfter("--output-dir") ?? profileConfig.outputDir ?? "artifacts/ui-captures/review";
const deviceId = valueAfter("--device");
const textScale = valueAfter("--text-scale");
const scroll = valueAfter("--scroll");
const pixelRatio = valueAfter("--pixel-ratio") ?? profileConfig.pixelRatio;
const platform = valueAfter("--platform");
const sfFont = valueAfter("--sf-font");
if (platform && !["ios", "android"].includes(platform)) {
  console.error("--platform must be ios or android.");
  process.exit(64);
}
if (sfFont && (platform !== "ios" || !fs.existsSync(sfFont))) {
  console.error("--sf-font requires --platform ios and an existing local font file.");
  process.exit(64);
}
const outputLayout = valueAfter("--output-layout") ?? profileConfig.outputLayout;
// Coverage of one render process: the files it executed, which marketing
// provenance records. The exporter runs one capture per process, or a screen
// with its fragments (one family sharing the list); an unrelated batch would
// merge several captures' files.
const coveragePath = valueAfter("--coverage-path");
if (coveragePath && ids.split(",").filter(Boolean).length < 1) {
  console.error("--coverage-path requires a capture id.");
  process.exit(64);
}
// Each catalog half renders through its own runner, from the package that
// holds it, so paths handed to Flutter are absolute.
const batches = runnerBatches(ids.split(",").map(id => id.trim()).filter(Boolean));
if (coveragePath && batches.length > 1) {
  console.error("--coverage-path requires captures from one catalog.");
  process.exit(64);
}

const flutterArgs = [
  "test",
  `--dart-define=CAPTURE_OUTPUT_DIR=${path.resolve(repoRoot, outputDir)}`,
];
if (platform) flutterArgs.push(`--dart-define=CAPTURE_PLATFORM=${platform}`);
if (sfFont) flutterArgs.push(`--dart-define=CAPTURE_SF_FONT=${sfFont}`);
if (deviceId) flutterArgs.push(`--dart-define=CAPTURE_DEVICE_ID=${deviceId}`);
if (textScale) flutterArgs.push(`--dart-define=CAPTURE_TEXT_SCALE=${textScale}`);
if (pixelRatio) flutterArgs.push(`--dart-define=CAPTURE_DPR=${pixelRatio}`);
if (outputLayout) flutterArgs.push(`--dart-define=CAPTURE_OUTPUT_LAYOUT=${outputLayout}`);
// A coverage render is the exporter's, after the pinned `flutter pub get
// --enforce-lockfile`; resolving again in every render only costs time.
if (coveragePath) flutterArgs.push("--no-pub", "--coverage", `--coverage-path=${path.resolve(repoRoot, coveragePath)}`);

console.log(`Rendering UI captures: ${ids}`);
console.log(`Output directory: ${outputDir}`);
if (profile) console.log(`Profile: ${profile}`);
if (deviceId) console.log(`Device override: ${deviceId}`);
if (textScale) console.log(`Text scale: ${textScale}`);
if (pixelRatio) console.log(`Pixel ratio: ${pixelRatio}`);
if (outputLayout) console.log(`Output layout: ${outputLayout}`);

// Ids travel in the environment, not as a define, so renders of different
// captures with the same options reuse one compiled test.
let status = 0;
for (const batch of batches) {
  const packageDir = path.join(repoRoot, capturePackageDir(batch.runner));
  const result = spawnSync("flutter", [flutterArgs[0], path.relative(packageDir, path.join(repoRoot, batch.runner)), ...flutterArgs.slice(1)], {
    cwd: packageDir,
    env: {...process.env, CAPTURE_IDS: batch.ids.join(","), ...(scroll ? {CAPTURE_SCROLL: scroll} : {})},
    stdio: "inherit",
  });
  if ((result.status ?? 1) !== 0) status = result.status ?? 1;
}

process.exit(status);

/** The ids grouped by the runner of the catalog half that declares each. */
function runnerBatches(captureIds) {
  const catalogs = captureCatalogById();
  const byRunner = new Map();
  for (const id of captureIds) {
    const catalog = catalogs.get(id);
    if (!catalog) {
      console.error(`No capture catalog declares ${id}.`);
      process.exit(65);
    }
    if (!byRunner.has(catalog.runner)) byRunner.set(catalog.runner, []);
    byRunner.get(catalog.runner).push(id);
  }
  return [...byRunner].map(([runner, batchIds]) => ({runner, ids: batchIds}));
}

function valueAfter(flag) {
  const index = args.indexOf(flag);
  if (index === -1) return null;
  const value = args[index + 1];
  if (!value || value.startsWith("--")) {
    console.error(`${flag} requires a value.`);
    process.exit(64);
  }
  return value;
}

function captureProfile(name) {
  if (!name) return {};
  if (name === "design-gallery") {
    return {
      allIds: true,
      outputDir: "build/design_gallery",
      outputLayout: "theme-first",
      pixelRatio: "3.0",
    };
  }
  console.error(`Unknown capture profile: ${name}`);
  process.exit(64);
}

function readCatalogIds() {
  const source = readCaptureCatalogSource();
  const ids = [...source.matchAll(/\bScreenCaptureEntry\(\s*id:\s*'([^']+)'/gu)].map(
    (match) => match[1]
  );
  if (ids.length === 0) {
    console.error("No ScreenCaptureEntry ids found in the capture catalog.");
    process.exit(65);
  }
  return ids;
}

function printHelp() {
  console.log(`Usage: node tool/ui_capture/run_captures.mjs [options]

Options:
  --ids <ids>              Comma-separated capture ids, or "all". Default: profile_self.
  --all                    Render every capture id declared in the catalog.
  --output-dir <path>      Artifact output directory. Default: artifacts/ui-captures/review.
  --device <id>            Override catalog devices, e.g. design-phone or iphone-17-pro.
  --platform <name>        Explicit ios or android widget behavior; otherwise test default.
  --sf-font <path>         Local native iOS font for ios captures (never bundled or copied).
  --text-scale <scale>     MediaQuery text scale, e.g. 1.5 or 2.0.
  --scroll <offsets>       Scroll the page this far first, e.g. 0,24,300. Beyond 0 the id gains _at_<offset>.
  --pixel-ratio <scale>    PNG raster scale passed to RenderRepaintBoundary.toImage.
  --output-layout <layout> capture-first (id/theme.png) or theme-first (theme/id.png).
  --coverage-path <file>   Write lcov coverage of a single capture's render (one id only).
  --profile <name>         Named profile. Use design-gallery for 3x theme-first PNGs in build/design_gallery.

Examples:
  node tool/ui_capture/run_captures.mjs --ids profile_self
  node tool/ui_capture/run_captures.mjs --all
  node tool/ui_capture/run_captures.mjs --ids match_chat_context --device iphone-17-pro
  node tool/ui_capture/run_captures.mjs --ids member_event_discovery --text-scale 2.0
  node tool/ui_capture/run_captures.mjs --profile design-gallery
`);
}
