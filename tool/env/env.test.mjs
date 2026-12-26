import assert from "node:assert/strict";
import {execFileSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {repoRoot} from "../lib/repo_paths.mjs";
import {contractsFinding, dartProblem, emulatorFindings, generatedProblem, npmProblem, setupFindings} from "./check_setup.mjs";
import {findFlutter, findJava, machineSettings, pinnedEnvironment, readPins} from "./pinned_toolchain.mjs";

const pinned = readPins().FLUTTER_VERSION;

function folder(t, files = {}) {
  const root = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), "catch-env-")));
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  for (const [name, content] of Object.entries(files)) {
    fs.mkdirSync(path.dirname(path.join(root, name)), {recursive: true});
    fs.writeFileSync(path.join(root, name), typeof content === "string" ? content : JSON.stringify(content), {mode: 0o755});
  }
  return root;
}
const sdk = (name, version) => ({[`${name}/bin/flutter`]: "#!/bin/sh\n",
  [`${name}/bin/cache/flutter.version.json`]: {frameworkVersion: version}});
const env = (root, name, extra = {}) => ({PATH: `${root}/${name}/bin:/usr/bin`, ...extra});

test("the pinned Flutter already first on PATH changes nothing", (t) => {
  const root = folder(t, sdk("flutter", pinned));
  const given = env(root, "flutter");
  assert.deepEqual(pinnedEnvironment({env: given, home: root, platform: "linux"}), {env: given, changed: false, problem: null});
});

test("another default Flutter gives way to the pinned one beside it", (t) => {
  const root = folder(t, {...sdk("flutter", "1.0.0"), ...sdk(`flutter-${pinned}`, pinned)});
  const result = pinnedEnvironment({env: env(root, "flutter"), home: root, platform: "linux"});
  assert.equal(result.problem, null);
  assert.equal(result.env.FLUTTER_ROOT, `${root}/flutter-${pinned}`);
  assert.equal(result.env.PATH, `${root}/flutter-${pinned}/bin:${root}/flutter/bin:/usr/bin`);
});

test("a leftover FLUTTER_ROOT for another version is corrected", (t) => {
  const root = folder(t, {...sdk("flutter", pinned), ...sdk("old", "1.0.0")});
  const result = pinnedEnvironment({env: env(root, "flutter", {FLUTTER_ROOT: `${root}/old`}), home: root, platform: "linux"});
  assert.equal(result.env.FLUTTER_ROOT, `${root}/flutter`);
});

test("a folder's name is not proof of its version", (t) => {
  const root = folder(t, {...sdk("flutter", "1.0.0"), ...sdk(`flutter-${pinned}`, "2.0.0")});
  assert.equal(findFlutter({version: pinned, env: env(root, "flutter"), home: root}).root, null);
});

test("a Flutter whose version file a Git hook made it delete is known by its release tag", (t) => {
  const root = folder(t, {...sdk("flutter", "1.0.0"), [`flutter-${pinned}/bin/flutter`]: "#!/bin/sh\n"});
  const sdkRoot = path.join(root, `flutter-${pinned}`);
  const git = (...args) => execFileSync("git", ["-C", sdkRoot, "-c", "user.name=Test", "-c", "user.email=test@example.com",
    "-c", "core.hooksPath=/dev/null", "-c", "commit.gpgsign=false", ...args], {env: {PATH: process.env.PATH}});
  assert.equal(findFlutter({version: pinned, env: env(root, "flutter"), home: root}).root, null);
  git("init", "-q");
  git("add", ".");
  git("commit", "-qm", "release");
  git("tag", pinned);
  assert.equal(findFlutter({version: pinned, env: env(root, "flutter"), home: root}).root, sdkRoot);
});

test("no pinned Flutter says what is there and what to do", (t) => {
  const root = folder(t, sdk("flutter", "1.0.0"));
  const result = pinnedEnvironment({env: env(root, "flutter"), home: root, platform: "linux"});
  assert.equal(result.changed, false);
  assert.match(result.problem, new RegExp(`needs Flutter ${pinned}; the one on PATH is 1\\.0\\.0.*CATCH_FLUTTER_ROOT`, "u"));
});

test("a Mac's linked temporary folder and missing language are corrected, and nothing else", (t) => {
  const root = folder(t, {"real/file": ""});
  fs.symlinkSync(path.join(root, "real"), path.join(root, "link"));
  const mac = (env) => machineSettings({env, platform: "darwin"});
  assert.deepEqual(mac({TMPDIR: `${root}/link/`}), {TMPDIR: `${root}/real`, LANG: "en_US.UTF-8"});
  assert.deepEqual(mac({TMPDIR: `${root}/real/`, LC_ALL: "C"}), {});
  assert.deepEqual(mac({TMPDIR: `${root}/gone`, LANG: "fr_FR.UTF-8"}), {});
  assert.deepEqual(machineSettings({env: {TMPDIR: `${root}/link`}, platform: "linux"}), {});
});

test("the pinned Java is found beside a newer default one", (t) => {
  const java = (home, version) => ({[`${home}/bin/java`]: "#!/bin/sh\n", [`${home}/release`]: `JAVA_VERSION="${version}.0.2"\n`});
  const kept = "brew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home";
  const root = folder(t, {...java("new", "23"), ...java(kept, "21"), ...sdk("flutter", pinned)});
  const find = (name, homebrew = [`${root}/brew`]) => findJava({version: "21", env: env(root, name), homebrew});
  assert.equal(find("new"), `${root}/${kept}`);
  assert.equal(find(kept), null);
  assert.equal(find("new", []), null);
  const given = {...env(root, "new"), TMPDIR: root, LANG: "C"};
  given.PATH = `${root}/flutter/bin:${given.PATH}`;
  const result = pinnedEnvironment({env: given, home: root, platform: "darwin", homebrew: [`${root}/brew`]});
  assert.equal(result.env.JAVA_HOME, `${root}/${kept}`);
  assert.equal(result.env.PATH, `${root}/${kept}/bin:${given.PATH}`);
});

test("a different Java or Firebase tools is a note; one too old, or none, is a problem", () => {
  const pins = {JAVA_VERSION: "21", FIREBASE_TOOLS_VERSION: "15.34.2"};
  const states = (java, firebase) => emulatorFindings({pins, java, firebase}).map(({problem, note}) => problem ? "problem" : note ? "note" : "ready");
  assert.deepEqual(states("21", "15.34.2"), ["ready", "ready"]);
  assert.deepEqual(states("23", "15.20.0"), ["note", "note"]);
  assert.deepEqual(states("17", null), ["problem", "problem"]);
  assert.deepEqual(states(null, "15.34.2"), ["problem", "ready"]);
});

test("npm packages are compared with the lock file, optional ones aside", (t) => {
  const lock = (version) => ({packages: {"": {}, "node_modules/left": {version}, "node_modules/mac-only": {version: "1.0.0", optional: true}}});
  const root = folder(t, {"package-lock.json": lock("2.0.0")});
  assert.equal(npmProblem(root), "packages aren't installed");
  fs.mkdirSync(path.join(root, "node_modules"));
  const install = (version) => fs.writeFileSync(path.join(root, "node_modules/.package-lock.json"),
    JSON.stringify({packages: {"node_modules/left": {version}}}));
  install("1.0.0");
  assert.match(npmProblem(root), /1 package\(s\) differ.*left \(needs 2\.0\.0, has 1\.0\.0\)/u);
  install("2.0.0");
  assert.equal(npmProblem(root), null);
});

test("Dart packages resolved by another Flutter, or an older lock file, are found", (t) => {
  const config = (flutterVersion, version) => ({flutterVersion, packages: [{name: "path", rootUri: `file:///cache/path-${version}`}]});
  const root = folder(t, {"pubspec.lock":
    "packages:\n  path:\n    dependency: transitive\n    description:\n      name: path\n    source: hosted\n    version: \"1.9.1\"\n"});
  assert.equal(dartProblem(root, "3.0.0"), "packages aren't resolved");
  fs.mkdirSync(path.join(root, ".dart_tool"));
  const resolve = (value) => fs.writeFileSync(path.join(root, ".dart_tool/package_config.json"), JSON.stringify(value));
  resolve(config("2.0.0", "1.9.1"));
  assert.match(dartProblem(root, "3.0.0"), /resolved by Flutter 2\.0\.0, not 3\.0\.0/u);
  resolve(config("3.0.0", "1.8.0"));
  assert.match(dartProblem(root, "3.0.0"), /path \(needs 1\.9\.1\)/u);
  resolve(config("3.0.0", "1.9.1"));
  assert.equal(dartProblem(root, "3.0.0"), null);
});

test("the repository's own lock file names every hosted package", () => {
  const lock = fs.readFileSync(path.join(repoRoot, "pubspec.lock"), "utf8");
  const hosted = lock.match(/^ {4}source: hosted$/gmu).length;
  const config = path.join(repoRoot, ".dart_tool/package_config.json");
  if (!fs.existsSync(config)) return;
  assert.ok(hosted > 100);
  assert.doesNotMatch(dartProblem(repoRoot, pinned) ?? "", new RegExp(`^${hosted} package`, "u"));
});

test("schema contract files left behind by a merge are a problem that --fix repairs", () => {
  const asked = [];
  const finding = (status) => contractsFinding({run: (args) => (asked.push(args), {status})});
  assert.equal(finding(0).problem, null);
  assert.match(finding(1).problem, /out of date/u);
  assert.deepEqual(asked[1], ["tool/contracts/generate_schema_contracts.mjs", "--check"]);
  assert.deepEqual(finding(1).repair, ["tool/contracts/generate_schema_contracts.mjs"]);
});

test("only the families asked for are checked, and a wrong Node says how to fix it", (t) => {
  const root = folder(t, {"tool/ci/toolchain.env": `FLUTTER_VERSION=${pinned}\nNODE_VERSION=24\nJAVA_VERSION=21\nFIREBASE_TOOLS_VERSION=15.34.2\n`});
  const findings = setupFindings({root, families: ["functions"], nodeVersion: "v22.1.0"});
  assert.deepEqual(findings.map(({name}) => name),
    ["Node 24", "Backend packages", "Java 21", "Firebase tools 15.34.2", "Generated files (functions)"]);
  assert.match(findings[0].problem, /Node 22.*install_pinned_node/u);
  assert.match(generatedProblem(root, "functions"), /missing/u);
});

// GNU-only commands: each fails, or does something else, on a Mac.
const LINUX_ONLY = [
  [/\bdate\s+(?:-u\s+)?-d\b/u, "date -d (use jq's fromdateiso8601 and strftime, or node)"],
  [/\breadlink\s+-f\b/u, "readlink -f (use cd … && pwd -P)"],
  [/\bsed\s+-i\s+(?!''|"")/u, "sed -i without a suffix (write to a new file)"],
  [/\bgrep\s+-[a-zA-Z]*P/u, "grep -P (use git grep -P or node)"],
  [/\bsha256sum\s+(?:-c|--check)/u, "sha256sum -c (compare the digest itself)"],
  [/\b(?:mapfile|readarray)\s/u, "mapfile (a Mac's bash is 3.2: use while read)"],
  [/\bdeclare\s+-A\b/u, "declare -A (a Mac's bash is 3.2)"],
];

test("shell scripts people run locally work on a Mac as well as Linux", () => {
  const scripts = fs.readdirSync(path.join(repoRoot, "tool"), {recursive: true})
    .filter((file) => (file.endsWith(".sh") || file.startsWith("git/hooks/")) && !file.includes("node_modules"))
    .map((file) => path.join("tool", file)).filter((file) => fs.statSync(path.join(repoRoot, file)).isFile());
  assert.ok(scripts.length > 20);
  const found = scripts.flatMap((file) => fs.readFileSync(path.join(repoRoot, file), "utf8").split("\n").flatMap((line, index) =>
    line.trim().startsWith("#") ? [] : LINUX_ONLY.filter(([pattern]) => pattern.test(line))
      .map(([, name]) => `${file}:${index + 1} ${name}`)));
  assert.deepEqual(found, []);
});
