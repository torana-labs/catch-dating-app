#!/usr/bin/env node

"use strict";

const fs = require("node:fs");
const {createHash} = require("node:crypto");
const path = require("node:path");
const {spawnSync} = require("node:child_process");

const functionsRoot = path.resolve(__dirname, "..");
// The strict emulator list is derived from file names, so adding a test edits
// no shared file: name a Functions test *.emulator.test.ts and a harness test
// *.emulator.test.cjs or *.rules.test.cjs. Sources are globbed, not lib/, so
// selection works before a build; compiled paths are what the runner executes.
const strictTestPatterns = ["src/**/*.emulator.test.ts", "test/**/*.emulator.test.cjs",
  "test/**/*.rules.test.cjs"];

// The emulator answers queries production refuses for want of an index.
const indexGuard = path.join(functionsRoot, "test/sweep/enforceIndexes.preload.cjs");

function discoverTestFiles(root = functionsRoot) {
  return fs.globSync(["lib/**/*.test.js", "test/**/*.test.cjs", "scripts/**/*.test.cjs"], {cwd: root})
    .filter((file) => !file.endsWith(".rules.test.cjs"))
    .map((file) => file.split(path.sep).join("/"))
    .sort();
}

function listedStrictTests(root = functionsRoot) {
  return fs.globSync(strictTestPatterns, {cwd: root})
    .map((file) => file.split(path.sep).join("/"))
    .map((file) => file.startsWith("src/") ? `lib/${file.slice(4, -3)}.js` : file)
    .sort();
}

async function run(argv = process.argv.slice(2), {root = functionsRoot,
  selectionPath = process.env.CATCH_UNIT_TEST_SELECTION,
  junitPath = process.env.CATCH_UNIT_TEST_JUNIT_PATH} = {}) {
  if (argv[0] === "--require-emulators") {
    const files = argv.slice(1);
    return runStrictFiles(files.length ? files : listedStrictTests());
  }
  const discovered = discoverTestFiles(root);
  if (argv.includes("--list")) {
    process.stdout.write(`${discovered.join("\n")}\n`);
    return 0;
  }
  if (discovered.length === 0) {
    console.error("No compiled Functions or harness tests were discovered.");
    return 1;
  }
  // Pull request CI may narrow discovery to the tests a change can reach
  // (tool/impact/functions_unit_test_selection.mjs); other runs keep them all.
  const {files: testFiles, selection} = narrowToSelection(discovered, selectionPath,
    {list: "the discovered Functions tests"});
  if (selection?.mode === "selected" && testFiles.length === 0) {
    console.log(`No Functions test can be affected by this change (0 of ${discovered.length}); ` +
      "the merge queue runs them all.");
    return 0;
  }
  console.log(selection?.mode === "selected" ?
    `Running ${testFiles.length} of ${discovered.length} discovered Functions test files this change can reach.` :
    `Running ${testFiles.length} discovered Functions test files.`);
  // Main and nightly CI also keep a JUnit report, whose testcases name the
  // file of every failure, for tool/ci/selection_miss_report.mjs.
  const reporters = [];
  if (junitPath) {
    const output = path.resolve(junitPath);
    fs.mkdirSync(path.dirname(output), {recursive: true});
    reporters.push("--test-reporter=spec", "--test-reporter-destination=stdout",
      "--test-reporter=junit", `--test-reporter-destination=${output}`);
  }
  const result = spawnSync(process.execPath, ["--test", ...reporters, ...testFiles], {
    cwd: root,
    stdio: "inherit",
  });
  return result.status ?? 1;
}

if (require.main === module) {
  run().then((status) => { process.exitCode = status; }).catch((error) => {
    console.error(error);
    process.exitCode = 1;
  });
}

// CI may split the strict list across parallel emulator jobs with
// CATCH_TEST_SHARD="<index>/<total>". Round-robin positions make the shards
// disjoint and together cover every listed file exactly once.
function shardFiles(files, shard, {allowEmpty = false} = {}) {
  if (!shard) return {files, shard: null};
  const match = /^([1-9][0-9]*)\/([1-9][0-9]*)$/u.exec(shard);
  if (!match || Number(match[1]) > Number(match[2])) {
    throw new Error(`Invalid CATCH_TEST_SHARD: ${shard}`);
  }
  const [index, total] = [Number(match[1]), Number(match[2])];
  const subset = files.filter((_, position) => position % total === index - 1);
  if (!subset.length && !allowEmpty) throw new Error(`Shard ${shard} selects no backend integration tests.`);
  return {files: subset, shard: {index, total, listed: files.length}};
}

// Pull request CI may narrow the strict list to the tests a change can reach
// (tool/impact/emulator_test_selection.mjs); every other run keeps the full list.
function narrowToSelection(files, selectionPath, {list = "the strict list"} = {}) {
  if (!selectionPath) return {files, selection: null};
  const selection = JSON.parse(fs.readFileSync(selectionPath, "utf8"));
  if (!["full", "selected"].includes(selection.mode) || !Array.isArray(selection.tests)) {
    throw new Error(`Invalid CATCH_TEST_SELECTION: ${selectionPath}`);
  }
  const unknown = selection.tests.filter((test) => !files.includes(test));
  if (unknown.length) throw new Error(`Selection names tests outside ${list}: ${unknown.join(", ")}`);
  const summary = {mode: selection.mode, listed: files.length, reasons: selection.reasons ?? []};
  if (selection.mode === "full") return {files, selection: summary};
  return {files: files.filter((file) => selection.tests.includes(file)), selection: summary};
}

// The ordinary Functions lane intentionally allows emulator-only tests to skip.
// Its integration owner must use this mode inside emulators:exec instead.
async function runStrictFiles(files, {root = functionsRoot, shard = process.env.CATCH_TEST_SHARD,
  selectionPath = process.env.CATCH_TEST_SELECTION} = {}) {
  for (const key of ["FIRESTORE_EMULATOR_HOST", "FIREBASE_STORAGE_EMULATOR_HOST"]) {
    if (!process.env[key]) throw new Error(`${key} is required for backend integration tests.`);
  }
  if (!files.length || new Set(files).size !== files.length) {
    throw new Error("Backend integration requires nonempty, unique test files.");
  }
  const narrowed = narrowToSelection(files, selectionPath);
  const listed = narrowed.files.map((file) => {
    const absolute = path.resolve(root, file);
    if (!absolute.startsWith(`${path.resolve(root)}${path.sep}`) ||
        !/\.test\.(?:js|cjs)$/u.test(file)) {
      throw new Error(`Invalid backend integration test path: ${file}`);
    }
    return fs.realpathSync(absolute);
  });
  const {files: selected, shard: shardIdentity} = shardFiles(listed, shard,
    {allowEmpty: narrowed.selection?.mode === "selected"});
  if (selected.length === 0) {
    console.log("No strict emulator test can be affected by this change; the merge queue runs them all.");
    return writeEvidence({kind: "backend-integration-execution", shard: shardIdentity,
      selection: narrowed.selection, selected, executed: [], summaries: {}, success: true}, 0);
  }
  const {run: runTests} = require("node:test");
  const summaries = new Map();
  const executed = [];
  let failed = false;
  for await (const event of runTests({files: selected, concurrency: 1,
    execArgv: ["--require", indexGuard]})) {
    const data = event.data;
    if (event.type === "test:pass" || event.type === "test:fail") {
      const skipped = Object.hasOwn(data, "skip") && data.skip !== false;
      const todo = Object.hasOwn(data, "todo") && data.todo !== false;
      executed.push({file: data.file, name: data.name, line: data.line,
        status: skipped ? "skipped" : todo ? "todo" : event.type.slice(5)});
      if (event.type === "test:fail" || skipped || todo) failed = true;
      console.log(`${event.type}: ${data.file}:${data.line} ${data.name}${skipped ? " SKIPPED" : ""}${todo ? " TODO" : ""}`);
      if (data.details?.error) console.error(data.details.error);
    }
    if (event.type === "test:stdout" || event.type === "test:stderr") {
      process.stderr.write(data.message);
    }
    if (event.type === "test:summary") {
      if (!data.success || data.counts.failed || data.counts.cancelled ||
          data.counts.skipped || data.counts.todo) failed = true;
      if (data.file) summaries.set(fs.realpathSync(data.file), data.counts);
    }
  }
  for (const file of selected) {
    if (!(summaries.get(file)?.tests > 0)) {
      console.error(`No executed tests proved for ${file}`);
      failed = true;
    }
  }
  const source = spawnSync("git", ["rev-parse", "HEAD"], {cwd: root, encoding: "utf8"});
  const inputFiles = [...selected, path.join(root, "package-lock.json"), __filename]
    .filter((file) => fs.existsSync(file));
  const evidence = {kind: "backend-integration-execution", node: process.version,
    sourceSha: source.status === 0 ? source.stdout.trim() : null,
    platform: process.platform, architecture: process.arch,
    inputHashes: Object.fromEntries(inputFiles.map(file => [path.relative(root, file),
      createHash("sha256").update(fs.readFileSync(file)).digest("hex")])),
    shard: shardIdentity, selection: narrowed.selection, selected, executed,
    summaries: Object.fromEntries(summaries), success: !failed};
  return writeEvidence(evidence, failed ? 1 : 0);
}

function writeEvidence(evidence, status) {
  if (process.env.CATCH_TEST_EVIDENCE_PATH) {
    const output = path.resolve(process.env.CATCH_TEST_EVIDENCE_PATH);
    fs.mkdirSync(path.dirname(output), {recursive: true});
    fs.writeFileSync(output, `${JSON.stringify(evidence, null, 2)}\n`);
  }
  console.log(JSON.stringify(evidence));
  return status;
}

module.exports = {discoverTestFiles, listedStrictTests, narrowToSelection, run, runStrictFiles, shardFiles,
  strictTestPatterns};
