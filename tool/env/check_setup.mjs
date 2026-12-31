#!/usr/bin/env node
// Says whether this checkout is ready to work in: the pinned tools, installed
// packages that match the lock files, and the generated files that aren't in
// Git. Something missing here otherwise looks like broken code: dozens of
// tests fail on a package or a file nobody changed.
//
//   node tool/env/check_setup.mjs          # what is ready and what isn't
//   node tool/env/check_setup.mjs --fix    # install and generate what is missing
//   node tool/env/check_setup.mjs --only root,functions,flutter
//   node tool/env/check_setup.mjs --launchers   # make a bare flutter or dart open the pinned version
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {pathToFileURL} from "node:url";
import {repoRoot} from "../lib/repo_paths.mjs";
import {findFlutter, flutterVersion, javaVersion, launcherNumber, onPath, pinnedEnvironment, readPins} from "./pinned_toolchain.mjs";

export const FAMILIES = ["root", "functions", "flutter"];

const readJson = (file) => {
  try {
    return JSON.parse(fs.readFileSync(file, "utf8"));
  } catch {
    return null;
  }
};

/** Why the npm packages in this folder don't match its lock file, or null. */
export function npmProblem(folder) {
  const wanted = readJson(path.join(folder, "package-lock.json"))?.packages;
  const installed = readJson(path.join(folder, "node_modules/.package-lock.json"))?.packages;
  if (!wanted) return "package-lock.json can't be read";
  if (!installed) return "packages aren't installed";
  const different = Object.entries(wanted).filter(([name, entry]) =>
    name.includes("node_modules/") && !entry.link && !entry.optional && !entry.devOptional && !entry.peer &&
      installed[name]?.version !== entry.version);
  if (different.length === 0) return null;
  const [name, entry] = different[0];
  return `${different.length} package(s) differ from package-lock.json, such as ` +
    `${name.split("node_modules/").at(-1)} (needs ${entry.version}, has ${installed[name]?.version ?? "none"})`;
}

/** Why the Dart packages don't match pubspec.lock and the pinned Flutter, or null. */
export function dartProblem(root, flutterVersion) {
  const config = readJson(path.join(root, ".dart_tool/package_config.json"));
  if (!config) return "packages aren't resolved";
  if (config.flutterVersion && config.flutterVersion !== flutterVersion) {
    return `packages were resolved by Flutter ${config.flutterVersion}, not ${flutterVersion}`;
  }
  const folders = new Map(config.packages.map(({name, rootUri}) => [name, rootUri]));
  const lock = fs.readFileSync(path.join(root, "pubspec.lock"), "utf8");
  const hosted = [...lock.matchAll(/^ {2}(\w+):\n(?: {4}.*\n)*? {4}source: hosted\n {4}version: "([^"]+)"/gmu)];
  const different = hosted.filter(([, name, version]) => !folders.get(name)?.endsWith(`/${name}-${version}`));
  return different.length === 0 ? null :
    `${different.length} package(s) differ from pubspec.lock, such as ${different[0][1]} (needs ${different[0][2]})`;
}

/** Generated files every family reads; Git doesn't hold them. */
const GENERATED = {
  root: ["admin/src/generated/adminActionCatalog.ts", "admin/src/generated/contracts"],
  functions: ["functions/src/platform/generated/adminActionCatalog.ts"],
  flutter: ["packages/platform/lib/schema_contracts/generated", "packages/catch_ui/lib/catch_ui.dart",
    "packages/l10n/lib/generated/app_localizations.dart"],
};

export function generatedProblem(root, family) {
  const missing = GENERATED[family].filter((file) => !fs.existsSync(path.join(root, file)));
  return missing.length === 0 ? null : `generated files are missing, such as ${missing[0]}`;
}

/** The Firebase tools' version, read from the package the command belongs to. */
export function firebaseToolsVersion(env = process.env) {
  const command = onPath("firebase", env);
  return command ? readJson(path.resolve(path.dirname(command), "../../package.json"))?.version ?? null : null;
}

/** Java's major version, or null. */
export function javaMajor(env = process.env) {
  const command = onPath("java", env);
  return (command && javaVersion(path.resolve(command, "../.."))) ?? (env.JAVA_HOME ? javaVersion(env.JAVA_HOME) : null);
}

/** What the backend emulators run on: a note when it differs from GitHub's, a problem when it can't work. */
export function emulatorFindings({pins, java, firebase}) {
  return [
    {name: `Java ${pins.JAVA_VERSION}`,
      problem: java && Number(java) >= Number(pins.JAVA_VERSION) ? null :
        `the backend emulators need it; this machine has ${java ? `Java ${java}` : "none"}`,
      note: java === pins.JAVA_VERSION ? null : `this machine runs Java ${java}, GitHub ${pins.JAVA_VERSION}`},
    {name: `Firebase tools ${pins.FIREBASE_TOOLS_VERSION}`,
      problem: firebase ? null : `the backend emulators need them: npm install --global firebase-tools@${pins.FIREBASE_TOOLS_VERSION}`,
      note: firebase === pins.FIREBASE_TOOLS_VERSION ? null :
        `this machine has ${firebase}: npm install --global firebase-tools@${pins.FIREBASE_TOOLS_VERSION}`},
  ];
}

const LAUNCHER = path.join(repoRoot, "tool/env/bin/flutter_launcher.sh");
const COMMANDS = ["flutter", "dart"];

/** The PATH of a new shell that runs one command, as tools start them; null where that isn't known. */
export function newShellPath({platform = process.platform, home = os.homedir()} = {}) {
  if (platform !== "darwin") return null;
  const result = spawnSync("/bin/zsh", ["-c", 'print -r -- "$PATH"'],
    {env: {HOME: home, PATH: "/usr/bin:/bin:/usr/sbin:/sbin"}, encoding: "utf8", timeout: 10_000});
  return result.status === 0 ? result.stdout.trim().split("\n").at(-1) || null : null;
}

/** Why a flutter or dart typed directly wouldn't open the pinned version, or null. */
export function bareCommandNote({version, paths}) {
  for (const [where, PATH] of paths) {
    for (const name of COMMANDS) {
      const command = PATH && onPath(name, {PATH});
      if (!command) continue;
      const number = launcherNumber(command);
      if (number !== null && number < launcherNumber(LAUNCHER)) return "the installed launchers are out of date";
      if (number !== null) continue;
      const found = flutterVersion(path.resolve(command, "../.."));
      if (found !== version) return `in ${where}, ${name} opens ${found ? `Flutter ${found}` : command}`;
    }
  }
  return null;
}

/**
 * Installs the launchers in `flutter-launcher` beside the pinned SDK, where
 * neither a deleted worktree nor an older checkout's lookup loses them, and
 * links them from ~/.local/bin. Returns the folder to have on PATH.
 */
export function installLaunchers({sdkRoot, home = os.homedir()}) {
  const folder = path.join(path.dirname(sdkRoot), "flutter-launcher/bin");
  const links = path.join(home, ".local/bin");
  const replaceable = (file) => {
    const entry = fs.lstatSync(file, {throwIfNoEntry: false});
    return !entry || launcherNumber(file) !== null ||
      // A link left behind when the launcher folder went.
      (entry.isSymbolicLink() && /\/flutter-launcher\/bin\/\w+$/u.test(fs.readlinkSync(file)));
  };
  const kept = COMMANDS.flatMap((name) => [path.join(folder, name), path.join(links, name)]).find((file) => !replaceable(file));
  if (kept) throw new Error(`${kept} is something else; move it away, then run this again.`);
  // Renamed into place: a shell may be reading the old one.
  const place = (file, write) => {
    const temporary = `${file}.${process.pid}.new`;
    write(temporary);
    fs.renameSync(temporary, file);
  };
  fs.mkdirSync(folder, {recursive: true});
  fs.mkdirSync(links, {recursive: true});
  for (const name of COMMANDS) {
    place(path.join(folder, name), (file) => {
      fs.copyFileSync(LAUNCHER, file);
      fs.chmodSync(file, 0o755);
    });
    place(path.join(links, name), (file) => fs.symlinkSync(path.join(folder, name), file));
  }
  return links;
}

function runInstallLaunchers() {
  const version = readPins().FLUTTER_VERSION;
  const {root} = findFlutter({version});
  if (!root) {
    console.error(pinnedEnvironment().problem);
    return 1;
  }
  let links;
  try {
    links = installLaunchers({sdkRoot: root});
  } catch (error) {
    console.error(error.message);
    return 1;
  }
  console.log(`Installed flutter and dart launchers in ${links}.`);
  const note = bareCommandNote({version, paths: [["this shell", process.env.PATH], ["a new shell", newShellPath()]]});
  if (!note) return 0;
  console.log(`They don't come first yet (${note}).\n` +
    `Put "$HOME/.local/bin" before any other Flutter in your shell's PATH, in ~/.zshenv on a Mac, then open a new shell.`);
  return 1;
}

const CONTRACTS = "tool/contracts/generate_schema_contracts.mjs";

/** Whether the schema contract outputs match their sources: a merge changes the sources only. Takes about 15 seconds. */
export function contractsFinding({run = (args) => spawnSync(process.execPath, args, {cwd: repoRoot, encoding: "utf8"})} = {}) {
  return {name: "Schema contract files", repair: [CONTRACTS],
    problem: run([CONTRACTS, "--check"]).status === 0 ? null : "out of date, as after a merge"};
}

/** Every finding, as {name, problem, family}; a null problem is ready and a note is only a difference. */
export function setupFindings({root = repoRoot, families = FAMILIES, env: given = process.env, nodeVersion = process.version,
  shellPath = newShellPath} = {}) {
  const {env} = pinnedEnvironment({env: given, root});
  const pins = readPins(root);
  const node = nodeVersion.replace(/^v/u, "").split(".")[0];
  const findings = [{
    name: `Node ${pins.NODE_VERSION}`,
    problem: node === pins.NODE_VERSION ? null : `this shell runs Node ${node}: bash tool/ci/install_pinned_node.sh`,
  }];
  if (families.includes("root")) findings.push({name: "Website, Admin and tool packages", family: "root", problem: npmProblem(root)});
  if (families.includes("functions")) {
    findings.push({name: "Backend packages", family: "functions", problem: npmProblem(path.join(root, "functions"))});
    findings.push(...emulatorFindings({pins, java: javaMajor(env), firebase: firebaseToolsVersion(env)}));
  }
  if (families.includes("flutter")) {
    findings.push({name: `Flutter ${pins.FLUTTER_VERSION}`, problem: pinnedEnvironment({env, root}).problem});
    const bare = bareCommandNote({version: pins.FLUTTER_VERSION, paths: [["this shell", given.PATH], ["a new shell", shellPath()]]});
    findings.push({name: "A bare flutter or dart command", problem: null,
      note: bare && `${bare}: node tool/env/check_setup.mjs --launchers`});
    findings.push({name: "App packages", family: "flutter", problem: dartProblem(root, pins.FLUTTER_VERSION)});
  }
  for (const family of families) findings.push({name: `Generated files (${family})`, family, problem: generatedProblem(root, family)});
  return findings;
}

function main(args) {
  if (args.includes("--help")) {
    console.log("Usage: node tool/env/check_setup.mjs [--fix] [--only root,functions,flutter] | --launchers");
    return 0;
  }
  if (args.length === 1 && args[0] === "--launchers") return runInstallLaunchers();
  const only = args.includes("--only") ? args[args.indexOf("--only") + 1]?.split(",") ?? [] : FAMILIES;
  const known = new Set(["--fix", "--only", only.join(",")]);
  if (args.some((arg) => !known.has(arg)) || only.length === 0 || only.some((family) => !FAMILIES.includes(family))) {
    console.error("Usage: node tool/env/check_setup.mjs [--fix] [--only root,functions,flutter] | --launchers");
    return 64;
  }
  const report = (findings) => {
    for (const {name, problem, note} of findings) {
      console.log(problem ? `✖ ${name}: ${problem}` : note ? `● ${name}: ${note}` : `✔ ${name}`);
    }
    return findings.filter(({problem}) => problem);
  };
  // Checked only once the packages it needs are in place.
  const findings = () => {
    const setup = setupFindings({families: only});
    const generator = setup.every(({family, problem}) => !family || !problem) && fs.existsSync(path.join(repoRoot, "functions/node_modules"));
    return generator ? [...setup, contractsFinding()] : setup;
  };
  let left = report(findings());
  if (left.length > 0 && args.includes("--fix")) {
    for (const family of new Set(left.map((finding) => finding.family).filter(Boolean))) {
      const result = spawnSync("bash", ["tool/git/bootstrap_worktree.sh", "--target", family], {cwd: repoRoot, stdio: "inherit"});
      if (result.status !== 0) return result.status ?? 1;
    }
    for (const {repair} of left.filter((finding) => finding.repair)) {
      const result = spawnSync(process.execPath, repair, {cwd: repoRoot, stdio: "inherit"});
      if (result.status !== 0) return result.status ?? 1;
    }
    left = report(findings());
  }
  if (left.length === 0) return 0;
  if (!args.includes("--fix") && left.some(({family, repair}) => family || repair)) console.log("Install what is missing: node tool/env/check_setup.mjs --fix");
  return 1;
}

if (process.argv[1] && import.meta.url === pathToFileURL(fs.realpathSync(process.argv[1])).href) {
  process.exitCode = main(process.argv.slice(2));
}
