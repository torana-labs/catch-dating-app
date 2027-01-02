import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {spawnSync} from "node:child_process";
import {fileURLToPath} from "node:url";
import test from "node:test";
import YAML from "yaml";

const repoRoot = fileURLToPath(new URL("../../", import.meta.url));
const inputs = [
  "tool/ci/check_toolchain_consistency.sh",
  "tool/ci/toolchain.env",
  "tool/app_targets.json",
  "functions/package.json",
  "pubspec.yaml",
  ".github/workflows/app-build-matrix.yml",
  ".github/workflows/mobile-beta.yml",
  ".github/workflows/mobile-production.yml",
  ".github/workflows/_mac-release-checks.yml",
];

function check(root) {
  return spawnSync("bash", [path.join(root, inputs[0])], {
    cwd: root, encoding: "utf8",
  });
}

function fixture(t, {xcode, firebase}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-toolchain-"));
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  for (const input of inputs) {
    const destination = path.join(root, input);
    fs.mkdirSync(path.dirname(destination), {recursive: true});
    fs.copyFileSync(path.join(repoRoot, input), destination);
  }
  const pins = path.join(root, "tool/ci/toolchain.env");
  fs.writeFileSync(pins, fs.readFileSync(pins, "utf8")
    .replace(/^XCODE_MIN_VERSION=.*$/m, `XCODE_MIN_VERSION=${xcode}`));
  const targets = path.join(root, "tool/app_targets.json");
  const manifest = JSON.parse(fs.readFileSync(targets, "utf8"));
  manifest.appleNativeDependencies.firebaseAppleSdkVersion = firebase;
  fs.writeFileSync(targets, JSON.stringify(manifest));
  return root;
}

test("checked-in dependency and Xcode pins are compatible", () => {
  const result = check(repoRoot);
  assert.equal(result.status, 0, result.stdout + result.stderr);
});

// The Tools preflight checks out only the files it lists, and only the merge
// queue runs it, so a file missing there shows nowhere else.
test("the pins pass on exactly the files the Tools preflight checks out", (t) => {
  const {jobs} = YAML.parse(fs.readFileSync(path.join(repoRoot, ".github/workflows/tools-ci.yml"), "utf8"));
  const steps = jobs.preflight.steps;
  assert.ok(steps.some((step) => step.run === `bash ${inputs[0]}`));
  const listed = steps.find((step) => step.uses?.startsWith("actions/checkout@")).with["sparse-checkout"].trim().split("\n");
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-toolchain-"));
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  for (const input of [...inputs, ...listed.filter((entry) => !entry.endsWith("/")).map((entry) => entry.slice(1))]) {
    if (!listed.some((entry) => `/${input}` === entry || entry.endsWith("/") && `/${input}`.startsWith(entry))) continue;
    fs.mkdirSync(path.dirname(path.join(root, input)), {recursive: true});
    fs.copyFileSync(path.join(repoRoot, input), path.join(root, input));
  }
  const result = check(root);
  assert.equal(result.status, 0, result.stdout + result.stderr);
});

for (const firebase of ["12.12.0", "12.18.0"]) {
  test(`Firebase ${firebase} rejects the former Xcode 26.1.1 floor`, (t) => {
    const result = check(fixture(t, {firebase, xcode: "26.1.1"}));
    assert.notEqual(result.status, 0);
    assert.match(result.stdout + result.stderr, /Firebase Apple SDK .* requires Xcode 26\.2\.0/);
  });
}

for (const xcode of ["26.2.0", "26.10.0"]) {
  test(`Firebase 12.18.0 accepts compatible Xcode ${xcode}`, (t) => {
    const result = check(fixture(t, {firebase: "12.18.0", xcode}));
    assert.equal(result.status, 0, result.stdout + result.stderr);
  });
}

test("older Firebase retains the existing connectivity dependency floor", (t) => {
  const result = check(fixture(t, {firebase: "12.11.0", xcode: "26.1.1"}));
  assert.equal(result.status, 0, result.stdout + result.stderr);
});

for (const firebase of [undefined, "not-a-version"]) {
  test(`missing or malformed Firebase pin fails before reporting consistency (${firebase})`, (t) => {
    const result = check(fixture(t, {firebase, xcode: "26.2.0"}));
    assert.notEqual(result.status, 0);
    assert.match(result.stdout + result.stderr, /valid Firebase Apple SDK version/);
  });
}

for (const [name, edit] of [
  ["without the limit", (text) => text.replace(/^  GIT_HTTP_LOW_SPEED_TIME: .*\n/m, "")],
  ["with the limit on one job only", (text) => text
    .replace(/^  GIT_HTTP_LOW_SPEED_TIME: .*\n/m, "")
    .replace(/^jobs:\n/m, "jobs:\n  GIT_HTTP_LOW_SPEED_TIME: \"60\"\n")],
]) {
  test(`a workflow that checks out code ${name} is rejected`, (t) => {
    const root = fixture(t, {firebase: "12.18.0", xcode: "26.10.0"});
    const workflow = path.join(root, ".github/workflows/mobile-production.yml");
    const before = fs.readFileSync(workflow, "utf8");
    fs.writeFileSync(workflow, edit(before));
    assert.notEqual(fs.readFileSync(workflow, "utf8"), before);
    const result = check(root);
    assert.notEqual(result.status, 0);
    assert.match(result.stdout, /mobile-production\.yml checks out code/);
  });
}
