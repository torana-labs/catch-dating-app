#!/usr/bin/env node
// Finds the Flutter and Java that tool/ci/toolchain.env pins and puts them first
// on PATH, so project commands work on a machine whose default Flutter is another
// version. A wrong Flutter rarely fails: it rewrites generated files instead.
//
//   eval "$(node tool/env/pinned_toolchain.mjs --shell)"   # this shell
//   node tool/env/pinned_toolchain.mjs flutter test …      # one command
//
// It also fills in two settings a Mac leaves in a form tools trip on: the
// temporary folder's real path (/var is a link, so a test comparing paths fails)
// and a UTF-8 language when none is set (CocoaPods stops without one).
//
// It looks at the Flutter on PATH, FLUTTER_ROOT, CATCH_FLUTTER_ROOT, a folder
// named flutter-<version> beside the Flutter on PATH, and FVM's folder.
//
// A command typed directly goes through tool/env/bin/flutter_launcher.sh instead,
// once check_setup.mjs --launchers has installed it. It has the same rules.
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {pathToFileURL} from "node:url";
import {repoRoot} from "../lib/repo_paths.mjs";

export class ToolchainError extends Error {}

/** The version pins, by name. */
export function readPins(root = repoRoot) {
  const text = fs.readFileSync(path.join(root, "tool/ci/toolchain.env"), "utf8");
  return Object.fromEntries([...text.matchAll(/^([A-Z_]+)=(.+)$/gmu)].map(([, name, value]) => [name, value.trim()]));
}

/** The number of the Catch launcher this file is, or null when it is anything else. */
export function launcherNumber(file) {
  try {
    const descriptor = fs.openSync(file, "r");
    const start = Buffer.alloc(200);
    const length = fs.readSync(descriptor, start, 0, start.length, 0);
    fs.closeSync(descriptor);
    const found = start.toString("latin1", 0, length).match(/^#![^\n]*\n# Catch Flutter launcher (\d+)\n/u);
    return found ? Number(found[1]) : null;
  } catch {
    return null;
  }
}

/** The first executable of this name on PATH, through any links, or null. */
export function onPath(name, env = process.env, {skip = () => false} = {}) {
  for (const folder of (env.PATH ?? "").split(path.delimiter).filter(Boolean)) {
    const file = path.join(folder, name);
    try {
      fs.accessSync(file, fs.constants.X_OK);
      if (fs.statSync(file).isFile() && !skip(file)) return fs.realpathSync(file);
    } catch {
      // Not in this folder.
    }
  }
  return null;
}

/** A Flutter SDK folder's version, read from its files: running it can take seconds. */
export function flutterVersion(root) {
  try {
    return JSON.parse(fs.readFileSync(path.join(root, "bin/cache/flutter.version.json"), "utf8")).frameworkVersion ?? null;
  } catch {
    // A folder that has never run has no cache yet; older releases ship this file.
  }
  try {
    const version = fs.readFileSync(path.join(root, "version"), "utf8").trim();
    if (version) return version;
  } catch {
    // Newer releases don't write it.
  }
  // Flutter deletes both files when it runs inside a Git hook, whose GIT_DIR
  // makes it read this project's commit as its own. The release tag remains.
  if (!fs.existsSync(path.join(root, ".git"))) return null;
  const env = Object.fromEntries(Object.entries(process.env).filter(([name]) => !name.startsWith("GIT_")));
  const tag = spawnSync("git", ["-C", root, "describe", "--tags", "--exact-match", "HEAD"], {env, encoding: "utf8"});
  return tag.status === 0 ? tag.stdout.trim() || null : null;
}

/** The pinned Flutter's folder, and what is on PATH instead when it differs. */
export function findFlutter({version, env = process.env, home = os.homedir()}) {
  const isLauncher = (file) => launcherNumber(file) !== null;
  const active = onPath("flutter", env, {skip: isLauncher});
  const launcher = onPath("flutter", env, {skip: (file) => !isLauncher(file)});
  const activeRoot = active ? path.dirname(path.dirname(active)) : null;
  const activeVersion = activeRoot ? flutterVersion(activeRoot) : null;
  const candidates = [
    activeRoot,
    env.CATCH_FLUTTER_ROOT,
    env.FLUTTER_ROOT,
    activeRoot && path.join(path.dirname(activeRoot), `flutter-${version}`),
    launcher && path.join(path.dirname(launcher), "../..", `flutter-${version}`),
    path.join(home, "fvm/versions", version),
    path.join(home, ".fvm/versions", version),
  ].filter(Boolean);
  const root = candidates.find((candidate) => flutterVersion(candidate) === version) ?? null;
  return {root, activeRoot, activeVersion};
}

/** A Java home folder's major version, read from its release file. */
export function javaVersion(home) {
  try {
    return fs.readFileSync(path.join(home, "release"), "utf8").match(/^JAVA_VERSION="(\d+)/mu)?.[1] ?? null;
  } catch {
    return null;
  }
}

const HOMEBREW = ["/opt/homebrew", "/usr/local"];

/** The pinned Java's home when another one is on PATH; null when it is already active, or isn't here. */
export function findJava({version, env = process.env, homebrew = HOMEBREW}) {
  const active = onPath("java", env);
  if (active && javaVersion(path.dirname(path.dirname(active))) === version) return null;
  return [env.JAVA_HOME, ...homebrew.map((folder) => path.join(folder, `opt/openjdk@${version}/libexec/openjdk.jdk/Contents/Home`))]
    .filter(Boolean).find((home) => javaVersion(home) === version) ?? null;
}

/** The settings to correct on this machine, as variables. */
export function machineSettings({env = process.env, platform = process.platform} = {}) {
  if (platform !== "darwin") return {};
  const settings = {};
  const temporary = env.TMPDIR ?? os.tmpdir();
  try {
    const real = fs.realpathSync(temporary);
    if (real !== path.resolve(temporary)) settings.TMPDIR = real;
  } catch {
    // A temporary folder that is gone is the caller's to notice.
  }
  if (!env.LC_ALL && !env.LC_CTYPE && !env.LANG) settings.LANG = "en_US.UTF-8";
  return settings;
}

/**
 * The environment to run project commands in: `env` itself when its Flutter is
 * the pinned one, a copy with the pinned one first when it is elsewhere, and
 * `env` with a `problem` when no pinned Flutter is on this machine.
 */
export function pinnedEnvironment({env: given = process.env, home, root = repoRoot, platform = process.platform, homebrew} = {}) {
  const settings = machineSettings({env: given, platform});
  const pins = readPins(root);
  const java = platform === "darwin" ? findJava({version: pins.JAVA_VERSION, env: given, homebrew}) : null;
  if (java) Object.assign(settings, {JAVA_HOME: java, PATH: [path.join(java, "bin"), given.PATH].filter(Boolean).join(path.delimiter)});
  const env = Object.keys(settings).length > 0 ? {...given, ...settings} : given;
  const version = pins.FLUTTER_VERSION;
  const found = findFlutter({version, env, ...(home ? {home} : {})});
  if (!found.root) {
    const instead = found.activeRoot ? `the one on PATH is ${found.activeVersion ?? "an unknown version"}` : "there is none on PATH";
    return {env, changed: env !== given, problem: `This project needs Flutter ${version}; ${instead}. ` +
      `Install ${version}, then set CATCH_FLUTTER_ROOT to its folder.`};
  }
  // A leftover FLUTTER_ROOT would send dart to the other SDK's packages.
  if (found.root === found.activeRoot && (!env.FLUTTER_ROOT || path.resolve(env.FLUTTER_ROOT) === found.root)) {
    return {env, changed: env !== given, problem: null};
  }
  return {changed: true, problem: null, env: {...env, FLUTTER_ROOT: found.root,
    PATH: [path.join(found.root, "bin"), env.PATH].filter(Boolean).join(path.delimiter)}};
}

/**
 * Points this process, and everything it starts, at the pinned tools. Returns
 * the problem, if any. `replaceOnly` leaves a PATH without Flutter alone: a
 * GitHub job that declares no Flutter must fail for want of it, not find one.
 */
export function usePinnedToolchain({replaceOnly = false, ...options} = {}) {
  if (replaceOnly && !onPath("flutter", options.env)) return null;
  const {env, changed, problem} = pinnedEnvironment(options);
  if (changed) Object.assign(process.env, env);
  return problem;
}

const quoted = (value) => `'${value.replaceAll("'", "'\\''")}'`;

function main(args) {
  if (args.length === 0 || args[0] === "--help") {
    console.log("Usage: node tool/env/pinned_toolchain.mjs --shell | <command> [arguments]");
    return args.length === 0 ? 64 : 0;
  }
  const {env, problem} = pinnedEnvironment();
  if (problem) {
    console.error(problem);
    return 1;
  }
  if (args[0] === "--shell") {
    const changed = ["FLUTTER_ROOT", "JAVA_HOME", "PATH", "TMPDIR", "LANG"].filter((name) => env[name] !== process.env[name]);
    if (changed.length > 0) console.log(`export ${changed.map((name) => `${name}=${quoted(env[name])}`).join(" ")}`);
    return 0;
  }
  const result = spawnSync(args[0], args.slice(1), {env, stdio: "inherit"});
  if (result.error) console.error(result.error.message);
  return result.status ?? 1;
}

if (process.argv[1] && import.meta.url === pathToFileURL(fs.realpathSync(process.argv[1])).href) {
  process.exitCode = main(process.argv.slice(2));
}
