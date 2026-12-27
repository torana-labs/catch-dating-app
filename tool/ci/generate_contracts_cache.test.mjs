import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {GENERATOR_INPUTS} from "../harness/lib/flutter_contract_outputs.mjs";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const actionDir = path.join(root, ".github/actions/generate-contracts-cached");
const action = fs.readFileSync(path.join(actionDir, "action.yml"), "utf8");
const plainAction = fs.readFileSync(path.join(root, ".github/actions/generate-contracts/action.yml"), "utf8");
const digest = path.join(actionDir, "outputs_digest.sh");

// Validation lanes that may restore generated contracts from the cache. A
// delivery, release or generator-checking workflow must regenerate.
const CACHE_ALLOWED = new Set([
  "app-build-matrix.yml",
  "firestore-rules-ci.yml",
  "operations-ci.yml",
  "planted-faults.yml",
  "react-surface-validation.yml",
  "tools-ci.yml",
  "visual-integration-ci.yml",
]);
const TRACKED = ["brand.ts", "notificationCopyEn.ts", "marketCatalog.ts"];

const step = (name) => {
  const start = action.indexOf(`- name: ${name}\n`);
  assert.ok(start >= 0, `missing step: ${name}`);
  const rest = action.slice(start + 1);
  const end = rest.search(/\n {4}(?:#|- )/u);
  return end < 0 ? rest : rest.slice(0, end);
};

test("the cache lives only in its own action, keyed on every generator input", () => {
  // Delivery, release and dispatched workflows use the plain action, which
  // has no cache step, so a ref they check out can never write an entry.
  assert.doesNotMatch(plainAction, /actions\/cache|cache-scope|inputs\.cache/u);
  assert.doesNotMatch(action, /\ninputs:/u, "the cached action has no root to point elsewhere");
  const key = action.match(/key: (schema-contracts-v\d+-.+)\n/u)?.[1];
  assert.ok(key, "restore step declares the content key");
  for (const input of [...GENERATOR_INPUTS, "functions/package.json", "functions/package-lock.json"]) {
    const glob = input.endsWith(".json") ? input : `${input}/**`;
    assert.ok(key.includes(`'${glob}'`), `cache key misses generator input ${glob}`);
  }
  assert.ok(key.includes("steps.toolchain.outputs.node-version"), "Node version is part of the key");
  assert.ok(key.includes("'.github/actions/generate-contracts-cached/action.yml'"));
  assert.match(action, /if: \$\{\{ steps\.cache-scope\.outputs\.enabled == 'true' \}\}\n {6}uses: actions\/cache\/restore@/u);
});

test("the cache only holds outputs of the run's own commit, never a dispatched ref", () => {
  const scope = action.slice(action.indexOf("- id: cache-scope\n"), action.indexOf("- id: restore\n"));
  assert.match(scope, /if: \$\{\{ github\.event_name != 'workflow_dispatch' \}\}/u);
  assert.match(scope, /if \[\[ "\$\(git rev-parse HEAD\)" == "\$GITHUB_SHA" \]\]; then\n {10}echo "enabled=true" >> "\$GITHUB_OUTPUT"/u);
  // Restore and save both depend on that scope; nothing else enables them.
  assert.equal(action.match(/steps\.cache-scope\.outputs\.enabled == 'true'/gu)?.length, 2);
  assert.match(step("Save the generated outputs"),
    /if: \$\{\{ steps\.cache-scope\.outputs\.enabled == 'true' && steps\.restore\.outputs\.cache-hit != 'true' \}\}/u);
});

test("restore and save never touch tracked files in the generated folder", () => {
  const paths = [...action.matchAll(/path: \|\n((?: {10}.+\n)+)/gu)].map((match) => match[1]);
  assert.equal(paths.length, 2, "restore and save declare their paths");
  assert.equal(paths[0], paths[1], "restore and save cover the same outputs");
  for (const file of TRACKED) {
    assert.ok(paths[0].includes(`!functions/src/platform/generated/${file}`), `${file} is excluded`);
  }
  // actions/cache resolves paths without implicit descendants and hands each
  // match to tar, which archives a listed folder whole. An exclusion under a
  // listed folder is then ignored, and a restore overwrites the tracked file.
  assert.doesNotMatch(paths[0], /^ {10}functions\/src\/platform\/generated\/?\n/mu,
    "list the folder's entries (generated/*), not the folder, so the exclusions apply");
  assert.match(paths[0], /^ {10}functions\/src\/platform\/generated\/\*\n/mu);
});

test("a cache hit skips only the generator; dependencies install as before", () => {
  // Generated validators load their runtime from functions/node_modules.
  assert.doesNotMatch(step("Install the generator's dependencies"), /\n {6}if:/u);
  assert.match(step("Generate the schema contract outputs"),
    /if: \$\{\{ steps\.restore\.outputs\.cache-hit != 'true' \|\| github\.event_name == 'schedule' \}\}/u);
  assert.match(action, /# Later job steps may rely on the Node version set here, so it always runs\.\n {4}- uses: actions\/setup-node@[0-9a-f]{40}[^\n]*\n {6}with:/u);
});

test("nightly regenerates from scratch and fails when the cache differs", () => {
  assert.match(step("Record the restored outputs for the nightly comparison"),
    /cache-hit == 'true' && github\.event_name == 'schedule'/u);
  assert.match(step("Generate the schema contract outputs"), /outputs_digest\.sh" --remove/u);
  const compare = step("Compare regenerated outputs with the cache");
  assert.match(compare, /diff -u/u);
  assert.match(compare, /::error::Cached schema contract outputs differ from a fresh generation/u);
  assert.match(compare, /exit 1/u);
});

test("only validation lanes use the cached action; delivery and generator checks regenerate", () => {
  const dir = path.join(root, ".github/workflows");
  const optedIn = [];
  for (const name of fs.readdirSync(dir).filter((file) => /\.ya?ml$/u.test(file))) {
    const source = fs.readFileSync(path.join(dir, name), "utf8");
    assert.doesNotMatch(source, /cache: "true"/u, `${name} uses the old cache input`);
    if (source.includes("uses: ./.github/actions/generate-contracts-cached\n")) {
      optedIn.push(name);
    }
  }
  for (const name of optedIn) assert.ok(CACHE_ALLOWED.has(name), `${name} must not restore cached contracts`);
  assert.ok(optedIn.length > 0);
  for (const name of ["contracts-ci.yml", "_backend-deploy.yml", "_web-hosting-build.yml",
    "widgetbook-golden-baselines.yml"]) {
    assert.ok(!optedIn.includes(name), name);
  }
});

test("the digest lists generated outputs and --remove keeps tracked files", (context) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "contracts-digest-"));
  context.after(() => fs.rmSync(dir, {recursive: true, force: true}));
  const write = (file, content) => {
    fs.mkdirSync(path.dirname(path.join(dir, file)), {recursive: true});
    fs.writeFileSync(path.join(dir, file), content);
  };
  write("packages/platform/lib/schema_contracts/generated/a.g.dart", "a");
  write("packages/catch_events/lib/data/generated/b.g.dart", "b");
  write("functions/src/platform/generated/schemaPaths.ts", "c");
  write("functions/src/platform/generated/adminActionCatalog.ts", "admin generator");
  for (const file of TRACKED) write(`functions/src/platform/generated/${file}`, "tracked");
  const run = (...args) => spawnSync("bash", [digest, ...args], {cwd: dir, encoding: "utf8"});

  const listed = run();
  assert.equal(listed.status, 0, listed.stderr);
  const files = listed.stdout.trim().split("\n").map((line) => line.split(/\s+/u)[1]);
  assert.deepEqual(files, [
    "functions/src/platform/generated/schemaPaths.ts",
    "packages/catch_events/lib/data/generated/b.g.dart",
    "packages/platform/lib/schema_contracts/generated/a.g.dart",
  ]);

  assert.equal(run("--remove").status, 0);
  assert.equal(run().stdout, "");
  for (const file of [...TRACKED, "adminActionCatalog.ts"]) {
    assert.ok(fs.existsSync(path.join(dir, "functions/src/platform/generated", file)), `${file} survives`);
  }
});

// mobile-beta, the store builds and every Flutter CI job compile against the
// untracked catch_ui export list, so each place that generates contracts writes
// it, with the one command the generator family declares.
const exportListStep = (source) => {
  const start = source.indexOf("- name: Write the catch_ui export list\n");
  assert.ok(start >= 0, "missing step: Write the catch_ui export list");
  const rest = source.slice(start + 1);
  const end = rest.search(/\n {4}(?:#|- )/u);
  return end < 0 ? rest : rest.slice(0, end);
};

test("every contract generation writes the catch_ui export list with one command", () => {
  const graph = JSON.parse(fs.readFileSync(path.join(root, "tool/harness/component_graph.json"), "utf8"));
  const family = graph.compileCodegen.find((entry) => entry.id === "catch_ui.barrel");
  const command = family.writeCommand;
  assert.equal(command, "node tool/design/generate_catch_ui_barrel.mjs");
  const run = (stepText) => /\n\s+run: (.+)/u.exec(stepText)?.[1].replace('"$ROOT/', "").replace(/\.mjs"$/u, ".mjs");
  for (const [name, source] of [["generate-contracts", plainAction], ["generate-contracts-cached", action]]) {
    const stepText = exportListStep(source);
    assert.equal(run(stepText), command, name);
    // Never skipped, by a cache hit or anything else.
    assert.doesNotMatch(stepText, /\n\s+if:/u, name);
    assert.ok(source.indexOf("- name: Write the catch_ui export list") > source.indexOf("generate_schema_contracts.mjs"),
      `${name} writes the list after the schema contracts`);
  }
  const bootstrap = fs.readFileSync(path.join(root, "tool/git/bootstrap_worktree.sh"), "utf8");
  const generate = /generate_contracts\(\) \{[\s\S]*?\n\}/u.exec(bootstrap)?.[0] ?? "";
  assert.match(generate, /npm run generate:contracts\n\s+node tool\/design\/generate_catch_ui_barrel\.mjs\n/u);
});

test("the plain action's step writes the export list into the checkout it is given", () => {
  // Under the unresolved temp path: on macOS /var is a symlink, and a run
  // through one must still write the list.
  const checkout = fs.mkdtempSync(path.join(os.tmpdir(), "export-list-"));
  try {
    for (const file of ["tool/design/generate_catch_ui_barrel.mjs", "tool/lib/repo_paths.mjs"]) {
      fs.mkdirSync(path.dirname(path.join(checkout, file)), {recursive: true});
      fs.copyFileSync(path.join(root, file), path.join(checkout, file));
    }
    const lib = "packages/catch_ui/lib";
    fs.cpSync(path.join(root, lib), path.join(checkout, lib), {recursive: true,
      filter: (source) => !source.includes(`${path.sep}src${path.sep}generated`)});
    const list = path.join(checkout, lib, "src/generated/catch_ui_exports.dart");
    assert.ok(!fs.existsSync(list));
    const command = /\n\s+run: (.+)/u.exec(exportListStep(plainAction))[1];
    const result = spawnSync("bash", ["-c", command], {cwd: os.tmpdir(), encoding: "utf8", env: {...process.env, ROOT: checkout}});
    assert.equal(result.status, 0, result.stderr);
    const written = fs.readFileSync(list, "utf8");
    assert.ok(written.split("\n").filter((line) => line.startsWith("export '")).length > 100);
    const check = spawnSync("node", [path.join(checkout, "tool/design/generate_catch_ui_barrel.mjs"), "--check"], {encoding: "utf8"});
    assert.equal(check.status, 0, check.stderr + check.stdout);
  } finally {
    fs.rmSync(checkout, {recursive: true, force: true});
  }
});
