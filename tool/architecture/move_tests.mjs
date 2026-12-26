#!/usr/bin/env node
// Moves every Dart test beside the code it tests: `apps/<app>/test/` and
// `packages/<package>/test/` mirror their `lib/`, and the root `test/` keeps
// only repo-wide checks. Everything is computed from the tree it runs on.
//
//   node tool/architecture/move_tests.mjs            what would move
//   node tool/architecture/move_tests.mjs --list     every move, with why
//   node tool/architecture/move_tests.mjs --json f   the plan as JSON
//   node tool/architecture/move_tests.mjs --check    fail if a test must move
//   node tool/architecture/move_tests.mjs --apply    move and rewrite
//
// --apply refuses a dirty tree and two files bound for one path. A second run
// moves nothing. It runs no Dart: see the end of its output for what to run.
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {barrelPath, exportsPath, packageSource} from "../design/generate_catch_ui_barrel.mjs";
import {
  dedupeImports, directivePattern, git, libPackageOf, packageOfPath, packageRoots, resolveUri, rewriteDartDirectives,
  trackedFiles,
} from "./lib/dart_moves.mjs";

const posix = path.posix;
const testSupport = "packages/catch_test_support";
const repoFileUri = "package:catch_test_support/repo_file.dart";

// Suites with a CI job or a runner of their own, in whichever package.
const ownSuites = /^(?:goldens|integration|screens|ui_captures)\//u;
// Root folders that hold repo-wide checks. Any other root test that belongs to
// no single package moves to test/architecture/.
const rootSuites = /^(?:architecture|tool|tooling)\//u;
const rootChecks = /^(?:lint_contracts|routing)\//u;
// Importing one of these says nothing about what a test is about.
const neutralPackages = new Set(["catch_test_support", "catch_l10n", "catch_dating_app", "widgetbook_workspace", "catch_tokens"]);
const toolPackages = new Set(["catch_ui_lints"]);
// A test over this many packages that do not depend on each other checks the
// repository, not one of them.
const wideCheck = 4;

// catch_ui's own tests may not import the test-support package or the app's
// copy: either would pull every package into the closure that decides when the
// Catch UI suite runs (no_root_test_imports_test.dart). It keeps copies of
// three helpers; a moved test that needs only those uses the copies.
const kit = "packages/catch_ui/";
const kitHelpers = new Map([
  ["package:catch_test_support/test_pump_helpers.dart",
    {to: `${kit}test/support/pump_helpers.dart`, names: {pumpFeatureUi: "pumpUi", pumpFeatureUiFor: "pumpUiFor"}}],
  ["package:catch_test_support/tooltip_finder.dart", {to: `${kit}test/support/tooltip_finder.dart`, names: {findByTooltip: "findByTooltip"}}],
  ["package:catch_test_support/catch_test_fonts.dart",
    {to: `${kit}test/goldens/support/catch_test_fonts.dart`, names: {loadCatchTestFonts: "loadCatchTestFonts"}}],
]);
// Any other test of a kit component goes to the first package above the kit
// that may have those imports, under test/catch_ui/, which mirrors the kit.
const aboveKit = "catch_platform";
const kitFolder = "catch_ui";

// Choices the rule cannot make. An entry whose file is gone is ignored.
// `name` renames, `to` places the file whole.
export const overrides = {
  // packages/catch_ui already tests this component under the same file name.
  "test/core/catch_choice_input_test.dart": {name: "catch_choice_input_states_test.dart"},
  // A tour of the kit that pumps one page, the splash screen.
  "test/core/catch_primitives_test.dart": {to: "packages/catch_pages/test/catch_ui/primitives/catch_primitives_test.dart"},
  // Reads one repository through the planner's fixtures; it is about the inbox.
  "apps/host/test/hosts/programs/planner/inbox/program_inbox_send_test.dart":
    {to: "apps/host/test/programs/planner/inbox/program_inbox_send_test.dart"},
  // Run by hand, so no test names it.
  "test/core/persistence/fixtures/journal_crash_writer.dart": {to: "packages/platform/test/persistence/fixtures/journal_crash_writer.dart"},
  // Only the capture entries use these; the other captures files sit in support/.
  "apps/host/test/hosts/onboarding/onboarding_captures.dart": {to: "apps/host/test/support/onboarding/onboarding_captures.dart"},
  "apps/host/test/hosts/organizer/organizer_captures.dart": {to: "apps/host/test/support/organizer/organizer_captures.dart"},
  // Builds an app for widget tests, not for captures: material_sdk_bridge_roots_test.dart
  // holds every app root under apps/host/test/support/ to the captures' setup.
  "apps/host/test/hosts/people/people_test_pump.dart": {to: "apps/host/test/people/people_test_pump.dart"},
  // No test imports it.
  "apps/host/test/hosts/forms/support/response_filter_fixtures.dart": {to: "apps/host/test/forms/support/response_filter_fixtures.dart"},
};

// ---------------------------------------------------------------- reading

export function readTree(root, files = trackedFiles(root)) {
  const present = files.filter((file) => fs.existsSync(path.join(root, file)));
  const packages = packageRoots(root, present)
    .map((entry) => ({...entry, dependencies: null}));
  const read = (file) => fs.readFileSync(path.join(root, file), "utf8");
  for (const entry of packages) entry.dependencies = pubspecSection(read(`${entry.dir}pubspec.yaml`), "dependencies");
  const sources = new Map();
  for (const file of present) if (file.endsWith(".dart")) sources.set(file, read(file));
  // The kit's export list is generated and not tracked; derive it, so a fresh
  // checkout places the kit's tests as a prepared one does.
  if (sources.get(barrelPath)?.includes(posix.basename(exportsPath))) sources.set(exportsPath, packageSource(root, exportsPath));
  return {root, files: present, packages, sources, read};
}

/** The entries of one top-level pubspec section: name -> its lines, comments left out. */
export function pubspecSection(source, section) {
  const entries = new Map();
  let inside = false;
  let current = null;
  for (const line of source.split("\n")) {
    if (/^\S/u.test(line)) {
      if (!line.startsWith("#")) inside = line.startsWith(`${section}:`);
      current = null;
      continue;
    }
    if (!inside || /^\s*(?:#|$)/u.test(line)) continue;
    const name = /^ {2}([A-Za-z_]\w*):/u.exec(line)?.[1];
    if (name) entries.set(current = name, [line]);
    else if (current) entries.get(current).push(line);
  }
  return entries;
}

/** Package names each package reaches through `dependencies`. */
export function dependencyClosures(packages) {
  const byName = new Map(packages.map((entry) => [entry.name, entry]));
  return new Map(packages.map((entry) => {
    const seen = new Set();
    const walk = (name) => {
      for (const next of byName.get(name)?.dependencies.keys() ?? []) {
        if (byName.has(next) && !seen.has(next)) {
          seen.add(next);
          walk(next);
        }
      }
    };
    walk(entry.name);
    return [entry.name, seen];
  }));
}

export function directives(source) {
  return [...source.matchAll(directivePattern)].flatMap(([, keyword, body]) =>
    [...body.replace(/\b(?:show|hide)\b[^;]*/u, "").matchAll(/(['"])([^'"]+)\1/gu)].map(([, , uri]) => ({keyword, uri})));
}

const testFolderOf = (file) => /^((?:(?:apps|packages)\/[^/]+\/)?)test\//u.exec(file)?.[0] ?? null;
const isGenerated = (file) => /\.(?:g|freezed|mocks)\.dart$/u.test(file);
const isTest = (file) => testFolderOf(file) != null && file.endsWith("_test.dart");

/** The names a library declares at its top level, with the providers Riverpod generates from them. */
export function declaredNames(source) {
  const names = new Set();
  const lines = source.replace(/\/\*[\s\S]*?\*\//gu, "").split("\n");
  let provider = false;
  for (const line of lines) {
    if (/^@(?:R|r)iverpod\b/u.test(line)) {
      provider = true;
      continue;
    }
    if (/^(?:\/\/|\s|$|@|[})\]])/u.test(line)) continue;
    const type = /^(?:abstract |final |sealed |base |interface |mixin )*(?:class|enum|mixin|extension type(?: const)?|extension|typedef) (\w+)/u.exec(line)?.[1];
    const value = /^(?:const|final|late final|var) (?:[\w<>?, ()]+ )?(\w+) =/u.exec(line)?.[1];
    const callable = type || value ? null : /(?:^|\s)(\w+)(?:<[^>]*>)?\(/u.exec(line.replace(/\bFunction\([^)]*\)\??/gu, "F"))?.[1];
    const name = type ?? value ?? callable;
    if (name != null && name.length > 3 && !/^(?:import|export|part|library)$/u.test(name)) {
      names.add(name);
      if (provider) names.add(`${name[0].toLowerCase()}${name.slice(1)}Provider`);
    }
    provider = false;
  }
  return names;
}

// ---------------------------------------------------------------- placing

/**
 * Where each test belongs: file -> {to, why, subject}.
 *
 * The package is the most downstream one the test imports. The folder is the
 * one of the library it tests: the library whose name begins the test's name,
 * then, for a test that already sits in a folder mirroring code it uses, that
 * folder, then the library whose rarest names it uses most.
 */
export function placeTests({packages, sources}) {
  const closures = dependencyClosures(packages);
  const byName = new Map(packages.map((entry) => [entry.name, entry]));
  const libraries = [...sources.keys()].filter((file) => !isGenerated(file) && libPackageOf(file, packages) != null);
  const declared = new Map(libraries.map((file) => [file, declaredNames(sources.get(file))]));
  const exportsOf = new Map(libraries.map((file) => [file, directives(sources.get(file))
    .filter(({keyword}) => keyword === "export").map(({uri}) => resolveUri(file, uri, packages)).filter(Boolean)]));
  const reach = (file, seen = new Set()) => {
    if (seen.has(file)) return seen;
    seen.add(file);
    for (const next of exportsOf.get(file) ?? []) reach(next, seen);
    return seen;
  };
  const foldersOf = new Map(packages.map((entry) => [entry.name, new Set()]));
  for (const file of libraries) {
    let folder = mirrorOf(file, packages);
    const folders = foldersOf.get(libPackageOf(file, packages).name);
    for (; folder !== "."; folder = posix.dirname(folder)) folders.add(folder);
  }

  const tests = [...sources.keys()].filter(isTest).sort();
  const words = new Map(tests.map((file) => [file, countWords(bodyOf(file, sources, packages))]));
  const usedBy = new Map();
  for (const counts of words.values()) for (const word of counts.keys()) usedBy.set(word, (usedBy.get(word) ?? 0) + 1);
  const rarity = (word) => Math.log((tests.length + 1) / (usedBy.get(word) ?? 1)) + 0.01;

  const placed = new Map();
  for (const file of tests) placed.set(file, place(file));
  return placed;

  function place(file) {
    const base = posix.basename(file);
    const chosen = overrides[file] ?? {};
    if (chosen.to) return {to: chosen.to, why: "override"};
    if (Object.values(overrides).some(({to}) => to === file)) return {to: file, why: "override"};
    const folder = testFolderOf(file);
    const relative = file.slice(folder.length);
    const root = folder === "test/";
    if (ownSuites.test(relative) || (root && rootSuites.test(relative))) return {to: file, why: "a suite of its own"};
    const check = root && !rootChecks.test(relative) ? `test/architecture/${base}` : file;

    // A capture test may import only its fixtures; they say what it is about.
    let uris = importsOf(file, sources, packages, false);
    let imported = packagesIn(uris);
    if (imported.size === 0) {
      uris = importsOf(file, sources, packages, true);
      imported = packagesIn(uris);
    }
    // Support files that import an app hold the tests that use them in the app:
    // no package may import one.
    const all = importsOf(file, sources, packages, true);
    const app = [...packagesIn(all)].find((name) => isApp(byName.get(name)));
    const held = app != null && !imported.has(app);
    if (held) {
      uris = all;
      imported = packagesIn(all);
    }
    if ([...imported].some((name) => toolPackages.has(name))) imported = new Set();
    if (imported.size === 0) {
      return {to: check, why: root ? "a repo-wide check" : "a check of its whole package"};
    }
    let ends = [...imported].filter((name) => ![...imported].some((other) => other !== name && closures.get(other).has(name)));
    if (ends.length >= wideCheck) return {to: check, why: `a check across ${ends.length} packages`};
    // A kit test may be held above the kit by its theme, copy or helpers.
    const only = ends.length === 1 ? ends[0] : null;
    const aboveKitOnly = only === "catch_ui" && !fitsKit(file);
    const throughPlatform = only === aboveKit && imported.has("catch_ui");
    if (aboveKitOnly || throughPlatform) ends = ["catch_ui", aboveKit];

    const reached = new Set();
    const direct = new Set();
    for (const uri of uris) {
      const target = resolveUri(file, uri, packages);
      const owner = target == null ? null : libPackageOf(target, packages);
      if (owner == null || !ends.includes(owner.name)) continue;
      if (sources.has(target)) direct.add(target);
      reach(target, reached);
    }
    const candidates = [...reached].filter((library) => declared.has(library) && ends.includes(libPackageOf(library, packages).name));
    const counts = words.get(file);
    const uses = new Map(candidates.map((library) => {
      let score = 0;
      for (const name of declared.get(library)) if (counts.has(name)) score += Math.min(counts.get(name), 5) * rarity(name);
      return [library, score];
    }));
    const stem = base.replace(/_test\.dart$/u, "");
    const named = candidates
      .filter((library) => nameMatches(stem, posix.basename(library, ".dart")) && (uses.get(library) > 0 || direct.has(library)))
      .sort((a, b) => posix.basename(b).length - posix.basename(a).length || uses.get(b) - uses.get(a) || (a < b ? -1 : 1))[0];
    const at = (library, why) => {
      const owner = libPackageOf(library, packages);
      const name = chosen.name ?? base;
      const lifted = (aboveKitOnly || throughPlatform) && owner.name === "catch_ui";
      const top = lifted ? posix.join(byName.get(aboveKit).dir, "test", kitFolder) : posix.join(owner.dir, "test");
      return {to: posix.join(top, mirrorOf(library, packages), name), why, subject: library};
    };
    if (named) return at(named, "named after");

    const home = byName.get(aboveKitOnly ? aboveKit : only ?? "");
    if (home != null && folder === `${home.dir}test/`) {
      // It already mirrors a folder of code it uses.
      const own = posix.dirname(relative);
      const kitOwn = own.startsWith(`${kitFolder}/`) ? own.slice(kitFolder.length + 1) : null;
      if (kitOwn != null && foldersOf.get("catch_ui").has(kitOwn)) return {to: file, why: "already beside code it uses"};
      const inside = candidates.filter((library) => uses.get(library) > 0 &&
        libPackageOf(library, packages) === home && `${mirrorOf(library, packages)}/`.startsWith(`${own}/`));
      if (own !== "." && foldersOf.get(home.name).has(own) && inside.length > 0) {
        return {to: posix.join(posix.dirname(file), chosen.name ?? base), why: "already beside code it uses"};
      }
    }
    const best = candidates.filter((library) => uses.get(library) > 0)
      .sort((a, b) => uses.get(b) - uses.get(a) || (a < b ? -1 : 1))[0];
    if (best) return at(best, held ? "held by its support files, mostly uses" : "mostly uses");
    if (held) {
      // The test names nothing of the app; its support files do.
      const text = countWords(supportOf(file, sources, packages).map((name) => sources.get(name).replace(directivePattern, "")).join("\n"));
      const score = (library) => [...declared.get(library)].filter((name) => text.has(name)).reduce((sum, name) => sum + rarity(name), 0);
      const through = candidates.map((library) => [library, score(library)]).filter(([, value]) => value > 0)
        .sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1))[0];
      if (through) return at(through[0], "held by its support files, which use");
    }
    if (direct.size > 0) return at([...direct].sort()[0], "imports only");
    // Generated libraries declare nothing here, but their folder is known.
    const generated = uris.map((uri) => resolveUri(file, uri, packages))
      .find((target) => target != null && ends.includes(libPackageOf(target, packages)?.name));
    if (generated) return at(generated, "imports only");
    return {to: file, why: "no subject found"};
  }

  /** Whether a test needs nothing the kit package does not have. */
  function fitsKit(file) {
    return importsOf(file, sources, packages, true).every((uri) => {
      const name = /^package:([^/]+)\//u.exec(uri)?.[1];
      if (!byName.has(name) || name === "catch_ui" || name === "catch_tokens") return true;
      const helper = kitHelpers.get(uri);
      return helper != null && sources.has(helper.to) && namesFrom(uri, words.get(file), {sources, packages})
        .every((word) => Object.hasOwn(helper.names, word));
    });
  }

  function packagesIn(uris) {
    const names = uris.map((uri) => /^package:([^/]+)\//u.exec(uri)?.[1]).filter((name) => byName.has(name));
    const telling = names.filter((name) => !neutralPackages.has(name));
    return new Set(telling.length > 0 ? telling : names.filter((name) => ["catch_l10n", "catch_tokens"].includes(name)));
  }
}

/** The names of a library that a text uses. */
function namesFrom(uri, counts, {sources, packages}) {
  const library = resolveUri("", uri, packages);
  return [...declaredNames(sources.get(library) ?? "")].filter((name) => counts.has(name));
}

const isApp = (entry) => entry.dir.startsWith("apps/");

const nameMatches = (stem, name) => stem === name || (name.length > 5 && stem.startsWith(`${name}_`));

/** A library's folder as its package's test/ mirrors it: without src/ and the generated/ leaf. */
export function mirrorOf(library, packages) {
  const owner = libPackageOf(library, packages);
  const folder = posix.dirname(library.slice(owner.lib.length));
  return posix.normalize(folder.replace(/^src(?=\/|$)/u, ".").replace(/(?:^|\/)generated$/u, "") || ".");
}

/** The package URIs a test imports, with its parts and, if asked, the test-side files it reaches. */
function importsOf(file, sources, packages, follow, seen = new Set()) {
  if (seen.has(file) || !sources.has(file)) return [];
  seen.add(file);
  return directives(sources.get(file)).flatMap(({keyword, uri}) => {
    if (keyword.startsWith("part")) return [];
    if (uri.includes(":")) return uri.startsWith("package:") ? [uri] : [];
    const target = resolveUri(file, uri, packages);
    return follow && !isTest(target) && testFolderOf(target) === testFolderOf(file)
      ? importsOf(target, sources, packages, follow, seen) : [];
  });
}

/** The test-side files a test reaches through relative imports. */
function supportOf(file, sources, packages, seen = new Set()) {
  for (const {uri} of directives(sources.get(file))) {
    const target = uri.includes(":") ? null : resolveUri(file, uri, packages);
    if (target == null || seen.has(target) || !sources.has(target) || isTest(target) || testFolderOf(target) !== testFolderOf(file)) continue;
    seen.add(target);
    supportOf(target, sources, packages, seen);
  }
  return [...seen];
}

/** A test's text with its parts, without directives; a test that is only a shell reads as its fixtures. */
function bodyOf(file, sources, packages) {
  const strip = (source) => source.replace(directivePattern, "");
  const own = directives(sources.get(file));
  const near = own.filter(({uri}) => !uri.includes(":"))
    .map(({uri}) => resolveUri(file, uri, packages)).filter((target) => sources.has(target));
  const parts = near.filter((target) => /^part of\b/mu.test(sources.get(target)));
  const shell = !own.some(({uri}) => /^package:catch_(?!test_support|l10n|tokens)/u.test(uri));
  return [file, ...(shell ? near : parts)].map((name) => strip(sources.get(name))).join("\n");
}

function countWords(text) {
  const counts = new Map();
  for (const [word] of text.matchAll(/\w+/gu)) counts.set(word, (counts.get(word) ?? 0) + 1);
  return counts;
}

// ---------------------------------------------------------------- support files

const supportFolders = /^(?:fixtures|support|fakes)$/u;

/**
 * Where the files tests share go: parts with their library, a file one
 * package's tests use beside them, a file several packages use into the
 * test-support package. Files whose users all stay, stay.
 */
export function placeSupport({files, sources, packages, placed, readText}) {
  const moves = new Map([...placed].map(([file, {to}]) => [file, to]));
  for (const [file, {to}] of Object.entries(overrides)) {
    if (to == null) continue;
    if (files.includes(file)) moves.set(file, to);
    else if (files.includes(to) && !moves.has(to)) moves.set(to, to);
  }
  const support = files.filter((file) => testFolderOf(file) != null && !moves.has(file) &&
    !Object.hasOwn(overrides, file) && !ownSuites.test(file.slice(testFolderOf(file).length)) && !/^test\/(?:tool|tooling|architecture)\//u.test(file) &&
    posix.basename(file) !== "flutter_test_config.dart" && /\.(?:dart|json)$/u.test(file) &&
    !(testFolderOf(file) === "test/" && /^test\/routing\//u.test(file)));

  // Parts move with their library.
  const libraryOf = new Map();
  for (const [file, source] of sources) {
    for (const {keyword, uri} of directives(source)) {
      if (keyword === "part") libraryOf.set(resolveUri(file, uri, packages), file);
    }
  }
  const users = new Map(support.map((file) => [file, new Set()]));
  for (const [file, source] of sources) {
    for (const {keyword, uri} of directives(source)) {
      const target = keyword.startsWith("part") ? null : resolveUri(file, uri, packages);
      if (users.has(target)) users.get(target).add(file);
    }
  }
  // A data file's users name its path. A folder of data files moves whole.
  const data = support.filter((file) => file.endsWith(".json"));
  if (data.length > 0) {
    const find = new RegExp(data.map((file) => file.replace(/[.*+?^${}()|[\]\\]/gu, "\\$&")).join("|"), "gu");
    for (const file of files) {
      if (!/\.(?:dart|ts|cjs|mjs)$/u.test(file) || /\.test\.mjs$/u.test(file)) continue;
      const text = sources.get(file) ?? readText(file);
      if (!text.includes(".json")) continue;
      for (const [hit] of text.matchAll(find)) users.get(hit).add(file);
    }
    for (const file of data) {
      const together = new Set(data.filter((other) => posix.dirname(other) === posix.dirname(file)).flatMap((other) => [...users.get(other)]));
      users.set(file, together);
    }
  }

  const pending = new Set(support);
  const unused = [];
  const settle = (file) => {
    if (moves.has(file)) return moves.get(file);
    if (!pending.has(file)) return file;
    pending.delete(file);
    const library = libraryOf.get(file);
    if (library != null) {
      const to = settle(library);
      const inside = posix.relative(posix.dirname(library), file);
      moves.set(file, posix.join(posix.dirname(to), inside.startsWith("..") ? posix.basename(file) : inside));
      return moves.get(file);
    }
    // Backend and web tests read some fixtures too; the Dart readers place them.
    let own = [...users.get(file)].filter((user) => user !== file);
    if (own.some((user) => user.endsWith(".dart"))) own = own.filter((user) => user.endsWith(".dart"));
    if (own.length === 0) {
      unused.push(file);
      moves.set(file, file);
      return file;
    }
    const at = own.map(settle);
    moves.set(file, supportHome(file, at, own.every((user, index) => at[index] === user)));
    return moves.get(file);
  };
  for (const file of support) settle(file);
  return {moves, unused};
}

/** One support file's place, given where its users end up. */
export function supportHome(file, users, usersStay = false) {
  const base = posix.basename(file);
  const inside = file.slice(testFolderOf(file).length);
  const owners = new Set(users.map((user) => testFolderOf(user) ?? "elsewhere"));
  // Drop the folder names that only say "test support" and the old context roots.
  const area = posix.dirname(inside).split("/").filter((part) => part !== "." &&
    !/^(?:contexts|core|support|fakes|hosts|widgets)$/u.test(part) && !(part === "fixtures" && base.endsWith(".dart")));
  if (owners.size === 1 && !owners.has("elsewhere")) {
    const [folder] = owners;
    if (usersStay && file.startsWith(folder)) return file;
    const parent = posix.basename(posix.dirname(file));
    const common = commonFolder(users.map((user) => posix.dirname(user)));
    if (`${common}/` === folder) return posix.join(common, "support", ...area, base);
    return posix.join(common, supportFolders.test(parent) && !supportFolders.test(posix.basename(common)) ? parent : "", base);
  }
  return posix.join(testSupport, "lib", ...area, base);
}

function commonFolder(folders) {
  const split = folders.map((folder) => folder.split("/"));
  const shared = [];
  for (let index = 0; split.every((parts) => parts[index] != null && parts[index] === split[0][index]); index += 1) shared.push(split[0][index]);
  return shared.join("/");
}

// ---------------------------------------------------------------- plan

export function planMoves(tree) {
  const placed = placeTests(tree);
  const {moves: every, unused} = placeSupport({...tree, placed, readText: tree.read});
  const moves = new Map([...every].filter(([from, to]) => from !== to));
  const taken = new Map();
  const present = new Set(tree.files);
  const clashes = [];
  for (const [from, to] of [...every].sort()) {
    if (taken.has(to)) clashes.push([taken.get(to), from, to]);
    else if (moves.has(from) && present.has(to) && !moves.has(to)) clashes.push([to, from, to]);
    taken.set(to, from);
  }
  return {placed, moves, unused, clashes, misplaced: importsAnApp(tree, every)};
}

/** Moved files that would import an app from outside it. */
function importsAnApp({sources, packages}, every) {
  const apps = packages.filter(isApp);
  return [...every].flatMap(([from, to]) => directives(sources.get(from) ?? "").flatMap(({uri}) => {
    const app = apps.find((entry) => uri.startsWith(`package:${entry.name}/`));
    return app != null && to.startsWith("packages/") ? [`${from} -> ${to} imports ${uri}`] : [];
  }));
}

// ---------------------------------------------------------------- rewriting

const testPath = /(?<![\w.-])(?<lead>(?:\.\.\/)+|\.\/|\/)?(?<name>(?:(?:apps|packages)\/[\w-]+\/)?test\/[\w./*-]*[\w*/])/gu;

/**
 * Rewrites the test paths a text file names. A path counts from the
 * repository root, or from the package the file is in; a path that climbs
 * (`../test/x`) keeps its climb. Folders that moved whole move too.
 */
export function rewriteMentions(source, {file, moves, folders = new Map(), packages}) {
  const own = packageOfPath(file, packages)?.dir ?? "";
  let count = 0;
  const lookup = (name) => {
    if (moves.has(name)) return moves.get(name);
    const [, stem, tail] = /^(.*?)(\/(?:\*\*|\*(?:\.\w+)?|\*\*\/\*(?:\.\w+)?)?)?$/u.exec(name);
    return folders.has(stem) ? `${folders.get(stem)}${tail ?? ""}` : null;
  };
  const text = source.replace(testPath, (whole, lead = "", name, ...rest) => {
    const offset = rest.at(-3);
    // The tail of a longer path (functions/test/x) names something else.
    if (lead === "/" && /[\w})*]/u.test(source[offset - 1] ?? "")) return whole;
    if (lead === "" && source[offset - 1] === "/") return whole;
    let next = lookup(name);
    if (next == null && own !== "" && name.startsWith("test/")) {
      next = lookup(`${own}${name}`);
      if (next != null && !lead.startsWith("..") && next.startsWith(own)) next = next.slice(own.length);
    }
    if (next == null) return whole;
    count += 1;
    return `${lead}${next}`;
  });
  return {text, count};
}

/** Folders whose every file moved to the same new folder. */
export function movedFolders(files, moves) {
  const inside = new Map();
  for (const file of files) {
    if (testFolderOf(file) == null) continue;
    for (let folder = posix.dirname(file); folder !== "." && testFolderOf(`${folder}/`) != null; folder = posix.dirname(folder)) {
      const to = moves.get(file);
      const tail = file.slice(folder.length);
      const next = to?.endsWith(tail) ? to.slice(0, -tail.length) : null;
      if (!inside.has(folder)) inside.set(folder, new Set());
      inside.get(folder).add(next);
    }
  }
  return new Map([...inside].flatMap(([folder, to]) => to.size === 1 && !to.has(null) ? [[folder, [...to][0]]] : []));
}

const ioNames = /\b(?:Directory|File|FileMode|FileSystemEntity|FileSystemException|GZipCodec|HttpClient|HttpException|HttpHeaders|HttpOverrides|HttpServer|HttpStatus|InternetAddress|IOException|Link|Platform|Process|ProcessResult|ProcessSignal|RandomAccessFile|SocketException|exitCode|gzip|pid|sleep|stderr|stdin|stdout|zlib)\b/u;

/**
 * Reads that name a file from the old working directory become repoFile() and
 * repoDirectory() reads, which name it from the repository root.
 */
export function rewriteReads(source, {from, to, packages, exists}) {
  const before = packageOfPath(from, packages).dir;
  if (before === packageOfPath(to, packages).dir) return source;
  let changed = false;
  const names = [];
  let out = source.replace(/\b(?:const |new )?(File|Directory)\(\s*((['"])([^'"\n]*)\3(?:\s*\r?\n?\s*(['"])[^'"\n]*\5)*)(\s*,?\s*)\)/gu,
    (whole, type, literal, quote, first, _quote, tail) => {
      const joined = posix.normalize(posix.join(before || ".", first));
      const fixed = joined.split("$")[0];
      if (first === "" || first.startsWith("/") || first.startsWith("$") || joined.startsWith("..") || !exists(fixed)) return whole;
      changed = true;
      names.push(type);
      const text = literal.replace(`${quote}${first}${quote}`, `${quote}${joined}${first.endsWith("/") && !joined.endsWith("/") ? "/" : ""}${quote}`);
      return `${type === "File" ? "repoFile" : "repoDirectory"}(${text}${tail})`;
    });
  if (!changed) return source;
  if (!out.includes(repoFileUri)) out = out.replace(/^import /mu, `import '${repoFileUri}';\nimport `);
  if (!ioNames.test(out.replace(directivePattern, "").replace(/^\s*\/\/.*$/gmu, ""))) out = out.replace(/^import 'dart:io';\n/mu, "");
  return out;
}

/** Orders a file's directives as directives_ordering asks. Leaves a header with comments inside it alone. */
export function sortDirectives(source) {
  const statements = [...source.matchAll(directivePattern)].filter(([, keyword]) => !keyword.startsWith("part"));
  if (statements.length < 2) return source;
  const start = statements[0].index;
  const last = statements.at(-1);
  const end = last.index + last[0].length;
  const header = source.slice(start, end);
  if (header.replace(directivePattern, "").trim() !== "") return source;
  const uriOf = (statement) => /['"]([^'"]+)['"]/u.exec(statement)[1];
  const group = (uri) => uri.startsWith("dart:") ? 0 : uri.startsWith("package:") ? 1 : 2;
  const block = (keyword) => {
    const own = statements.filter((statement) => statement[1] === keyword).map(([text]) => text)
      .sort((a, b) => group(uriOf(a)) - group(uriOf(b)) || (uriOf(a) < uriOf(b) ? -1 : 1));
    return own.map((text, index) => (index > 0 && group(uriOf(text)) !== group(uriOf(own[index - 1])) ? "\n" : "") + text).join("\n");
  };
  return source.slice(0, start) + [block("import"), block("export")].filter(Boolean).join("\n\n") + source.slice(end);
}

export function rewriteDartFile(source, {file, moves, folders, packages, exists}) {
  const to = moves.get(file) ?? file;
  let out = rewriteDartDirectives({file, source, moves, packages}).source;
  if (to !== file && to.startsWith(`${kit}test/`)) out = useKitHelpers(out, to);
  if (to !== file) out = rewriteReads(out, {from: file, to, packages, exists});
  // Directive URIs are done; every other path is a mention.
  const kept = [];
  out = out.replace(directivePattern, (statement) => `\u0000${kept.push(statement) - 1}\u0000`);
  out = rewriteMentions(out, {file, moves, folders, packages}).text;
  // eslint-disable-next-line no-control-regex -- the marker is a NUL on purpose
  out = out.replace(/\u0000(\d+)\u0000/gu, (_, index) => kept[Number(index)]);
  return directiveText(out) === directiveText(source) ? out : sortDirectives(dedupeImports(out));
}

/** Points a test that moved into the kit at the kit's own copies of its helpers. */
export function useKitHelpers(source, to) {
  let out = source;
  for (const [uri, helper] of kitHelpers) {
    if (!out.includes(`'${uri}'`)) continue;
    out = out.replace(`'${uri}'`, `'${posix.relative(posix.dirname(to), helper.to)}'`);
    for (const [from, name] of Object.entries(helper.names)) out = out.replace(new RegExp(`\\b${from}\\b`, "gu"), name);
  }
  return out;
}

/** The line length the backend's lint allows, and whether a string may pass it. */
export function lineRule(config) {
  const rule = /["']max-len["']:\s*\[[^\]]*\]/u.exec(config)?.[0] ?? "";
  return {limit: Number(/\bcode:\s*(\d+)/u.exec(rule)?.[1] ?? 80), strings: /\bignoreStrings:\s*true/u.test(rule)};
}

/**
 * Keeps the backend inside its lint's line length. A comment that a longer
 * path pushed past it wraps; a string keeps its path whole, under the usual
 * exemption where the lint counts strings.
 */
export function fitBackendLines(source, before, {limit, strings} = lineRule("")) {
  const old = new Set(before.split("\n"));
  return source.split("\n").flatMap((line, index, all) => {
    if (line.length <= limit || old.has(line)) return [line];
    const comment = /^\s*\/\/ /u.exec(line)?.[0];
    const at = comment == null ? -1 : line.lastIndexOf(" ", limit);
    if (at > comment?.length) return [line.slice(0, at), `${comment}${line.slice(at + 1)}`];
    if (comment == null && strings) return [line];
    const exemption = `${/^\s*/u.exec(line)[0]}// eslint-disable-next-line max-len`;
    return all[index - 1] === exemption ? [line] : [exemption, line];
  }).join("\n");
}

const directiveText = (source) => [...source.matchAll(directivePattern)].map(([text]) => text).join("\n");

const textFile = /\.(?:arb|cjs|css|dart|js|json|jsonc|md|mjs|py|rb|sh|swift|template|toml|ts|tsx|txt|yaml|yml)$/u;
const leftAlone = [
  /(?:^|\/)node_modules\//u,
  /\.(?:g|freezed)\.dart$/u,
  /^design\/source_packs\//u,
  // Records of finished moves, and this script's own test.
  /^tool\/architecture\/(?:screen_moves|context_promotions)\//u,
  /^tool\/architecture\/move_tests(?:\.test)?\.mjs$/u,
  // Made-up trees; tests that name a real file are fixed by hand.
  /\.test\.mjs$/u,
];
export const mentionsAllowed = (file) => textFile.test(file) && !leftAlone.some((pattern) => pattern.test(file));

// ---------------------------------------------------------------- pubspecs

/**
 * Adds the packages a package's tests import and its pubspec does not declare
 * to dev_dependencies, or to `dependencies` for the test-support package,
 * whose support files sit in lib/.
 */
export function addDependencies(source, names, specs, section) {
  if (names.length === 0) return source;
  const lines = source.split("\n");
  let start = lines.findIndex((line) => line.startsWith(`${section}:`));
  if (start < 0) {
    const flutter = lines.findIndex((line) => line.startsWith("flutter:"));
    start = flutter < 0 ? lines.length - 1 : flutter;
    lines.splice(start, 0, `${section}:`, ...(flutter < 0 ? [] : [""]));
  }
  for (const name of [...names].sort()) {
    let end = start + 1;
    while (end < lines.length && !/^[^\s#]/u.test(lines[end])) end += 1;
    let at = null;
    let last = start;
    for (let index = start + 1; index < end; index += 1) {
      const entry = /^ {2}([A-Za-z_]\w*):/u.exec(lines[index])?.[1];
      if (entry && at == null && entry > name) {
        at = index;
        while (/^ {2}#/u.test(lines[at - 1])) at -= 1;
      }
      if (/^ {2,}[^\s#]/u.test(lines[index])) last = index;
    }
    lines.splice(at ?? last + 1, 0, ...specs.get(name));
  }
  return lines.join("\n");
}

function neededDependencies(tree, moves) {
  const byName = new Map(tree.packages.map((entry) => [entry.name, entry]));
  const known = new Map();
  // The root, then the apps, then the packages: the first one to name an
  // external package decides its version.
  for (const entry of [...tree.packages].reverse()) {
    const source = tree.read(`${entry.dir}pubspec.yaml`);
    for (const section of ["dependencies", "dev_dependencies"]) {
      for (const [name, lines] of pubspecSection(source, section)) if (!known.has(name) && !byName.has(name)) known.set(name, lines.map((line) => line.replace(/\s+#.*$/u, "")));
    }
  }
  const missing = new Map();
  for (const [file, source] of tree.sources) {
    const to = moves.get(file) ?? file;
    const owner = packageOfPath(to, tree.packages);
    const support = to.startsWith(`${testSupport}/lib/`);
    if (owner == null || owner.dir === "" || !(testFolderOf(to) || support) || (!moves.has(file) && !directives(source).some(({uri}) => moves.has(resolveUri(file, uri, tree.packages))))) continue;
    const next = rewriteDartFile(source, {file, moves, folders: new Map(), packages: tree.packages, exists: tree.exists});
    const pubspec = tree.read(`${owner.dir}pubspec.yaml`);
    const declared = new Set([owner.name, ...pubspecSection(pubspec, "dependencies").keys(), ...(support ? [] : pubspecSection(pubspec, "dev_dependencies").keys())]);
    for (const {uri} of directives(next)) {
      const name = /^package:([^/]+)\//u.exec(uri)?.[1];
      if (name == null || declared.has(name)) continue;
      if (!missing.has(owner.dir)) missing.set(owner.dir, new Map());
      const target = byName.get(name);
      const spec = target
        ? [`  ${name}:`, `    path: ${posix.relative(owner.dir, target.dir || ".") || "."}`]
        : known.get(name);
      if (spec == null) throw new Error(`${file} imports package:${name}, which no pubspec declares.`);
      missing.get(owner.dir).set(name, spec);
    }
  }
  return missing;
}

// ---------------------------------------------------------------- apply

/** Folders and file names of the tree, for deciding whether a read names a real path. */
function pathIndex(files) {
  const known = new Set();
  for (const file of files) {
    known.add(file);
    for (let folder = posix.dirname(file); folder !== "."; folder = posix.dirname(folder)) known.add(folder).add(`${folder}/`);
  }
  // `dir/name_` before an interpolation counts when its folder is real.
  return (name) => known.has(name) || (name.includes("/") && known.has(name.slice(0, name.lastIndexOf("/"))));
}

export function computeEdits(tree, plan) {
  const {moves} = plan;
  const folders = movedFolders(tree.files, moves);
  tree.exists ??= pathIndex(tree.files);
  const edits = new Map();
  const eslint = "functions/eslint.config.cjs";
  const backendLines = lineRule(tree.files.includes(eslint) ? tree.read(eslint) : "");
  for (const file of tree.files) {
    if (!mentionsAllowed(file)) continue;
    const source = tree.sources.get(file) ?? tree.read(file);
    const options = {file, moves, folders, packages: tree.packages, exists: tree.exists};
    let next = file.endsWith(".dart") ? rewriteDartFile(source, options) : rewriteMentions(source, options).text;
    if (/^functions\/.*\.ts$/u.test(file)) next = fitBackendLines(next, source, backendLines);
    if (next !== source) edits.set(file, next);
  }
  for (const [dir, specs] of neededDependencies(tree, moves)) {
    const file = `${dir}pubspec.yaml`;
    const section = dir === `${testSupport}/` ? "dependencies" : "dev_dependencies";
    edits.set(file, addDependencies(edits.get(file) ?? tree.read(file), [...specs.keys()], specs, section));
  }
  return {edits, folders};
}

/** The asset keys and folders a pubspec bundles. */
export const pubspecAssets = (source) => [...source.matchAll(/^\s+- (assets\/\S+)\s*$/gmu)].map(([, key]) => key);

/** What a person should look at: mentions and reads the script cannot settle. */
export function notices(tree, plan, edits) {
  const {moves} = plan;
  const out = [];
  const after = new Set(tree.files.map((file) => moves.get(file) ?? file));
  const exists = pathIndex(after);
  for (const file of tree.files) {
    const text = edits.get(file) ?? tree.sources.get(file) ?? (textFile.test(file) && !leftAlone.slice(0, 5).some((pattern) => pattern.test(file)) ? tree.read(file) : "");
    if (!text.includes("test/")) continue;
    const own = packageOfPath(file, tree.packages)?.dir ?? "";
    for (const [index, line] of text.split("\n").entries()) {
      for (const {groups} of line.matchAll(testPath)) {
        const {name} = groups;
        const gone = [name, `${own}${name}`].find((entry) => (moves.has(entry) && !after.has(entry)) ||
          (tree.exists(entry.replace(/\/?\*.*$/u, "")) && !exists(entry.replace(/\/?\*.*$/u, ""))));
        if (gone) out.push(`${moves.get(file) ?? file}:${index + 1} names ${name}, which moved`);
      }
      const command = /\bflutter test\b.*\s((?:apps|packages)\/[\w-]+\/test\/\S+)/u.exec(line);
      if (command) out.push(`${file}:${index + 1} runs ${command[1]} from the repository root; use tool/test/run_flutter_tests.mjs`);
    }
  }
  for (const [from, to] of moves) {
    if (!from.endsWith(".dart") || packageOfPath(from, tree.packages) === packageOfPath(to, tree.packages)) continue;
    const text = edits.get(from) ?? tree.sources.get(from);
    for (const [read, , first] of text.matchAll(/(?<!repo)\b(File|Directory)\(\s*(['"][^'"\n]*|\w+)/gu)) {
      if (!/^['"](?:\/|\$)/u.test(first)) out.push(`${to} reads ${read.replace(/\s+/gu, " ")}…) from its working directory`);
    }
    // A picture under assets/ loads only where the pubspec that bundles it is under test.
    const bundled = pubspecAssets(tree.read(`${packageOfPath(to, tree.packages).dir}pubspec.yaml`));
    for (const [, , key] of text.matchAll(/(['"])(assets\/[^'"$\s]+\.\w+)\1/gu)) {
      if (tree.files.includes(key) && !bundled.some((entry) => key === entry || (entry.endsWith("/") && key.startsWith(entry)))) {
        out.push(`${to} loads ${key}, which its package does not bundle`);
      }
    }
    if (/\b(?:Directory\.current|Platform\.script|Process\.(?:run|start))\b/u.test(text)) out.push(`${to} uses its working directory or a process`);
  }
  return [...new Set(out)];
}

export function applyPlan(tree, plan, {edits} = computeEdits(tree, plan)) {
  const {root} = tree;
  const moves = [...plan.moves];
  // Two steps, so a file may take the place another one leaves.
  const waiting = (index) => `test/.moving/${index}`;
  const taken = new Set(plan.moves.keys());
  const steps = moves.map(([from, to], index) => taken.has(to) ? [[from, waiting(index)], [waiting(index), to]] : [[from, to]]);
  const run = (list) => {
    // One call per target folder: hundreds of calls would each rewrite the index.
    const together = new Map();
    for (const [from, to] of list) {
      const folder = posix.dirname(to);
      fs.mkdirSync(path.join(root, folder), {recursive: true});
      if (posix.basename(from) !== posix.basename(to)) gitWhenFree(["mv", from, to], root);
      else together.set(folder, [...(together.get(folder) ?? []), from]);
    }
    for (const [folder, sources] of together) gitWhenFree(["mv", ...sources, `${folder}/`], root);
  };
  run(steps.filter((step) => step.length === 2).map(([first]) => first));
  run(steps.map((step) => step.at(-1)));
  for (const [file, text] of edits) fs.writeFileSync(path.join(root, plan.moves.get(file) ?? file), text);
  removeEmptyFolders(root, moves.map(([from]) => posix.dirname(from)));
  if (edits.size > 0) gitWhenFree(["add", "--", ...[...edits.keys()].map((file) => plan.moves.get(file) ?? file)], root);
  return edits;
}

/** Runs git, waiting out another program (an editor's status check) that holds the index for a moment. */
function gitWhenFree(args, root) {
  for (let attempt = 1; ; attempt += 1) {
    try {
      return git(args, root);
    } catch (error) {
      if (attempt === 20 || !/index\.lock/u.test(String(error.stderr))) {
        throw new Error(`The move stopped partway: ${String(error.stderr).trim()}\nUndo it with \`git reset --hard\` and \`git clean -fd\` on the test folders, then run it again.`, {cause: error});
      }
      Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 500);
    }
  }
}

function removeEmptyFolders(root, folders) {
  for (let folder of new Set([...folders, "test/.moving"])) {
    for (; folder !== "." && folder !== ""; folder = posix.dirname(folder)) {
      const absolute = path.join(root, folder);
      if (!fs.existsSync(absolute)) continue;
      if (fs.readdirSync(absolute).length > 0) break;
      fs.rmdirSync(absolute);
    }
  }
}

export function dirtyFiles(root) {
  return git(["status", "--porcelain", "--untracked-files=all"], root).split("\n").filter(Boolean);
}

// ---------------------------------------------------------------- command line

function summary(tree, plan) {
  const lines = [];
  const homes = new Map();
  let moved = 0;
  let left = 0;
  for (const [from, {to}] of plan.placed) {
    if (from === to) left += 1;
    else moved += 1;
    const home = testFolderOf(to);
    const row = homes.get(home) ?? {total: 0, arrive: 0, within: 0};
    row.total += 1;
    if (from !== to) row[testFolderOf(from) === home ? "within" : "arrive"] += 1;
    homes.set(home, row);
  }
  const supportMoves = plan.moves.size - moved;
  lines.push(`${plan.placed.size} tests: ${moved} move, ${left} stay. ${supportMoves} support files move.`);
  for (const [home, row] of [...homes].sort()) lines.push(`  ${home.padEnd(34)} ${String(row.total).padStart(4)} tests, ${row.arrive} arrive, ${row.within} move inside`);
  return lines.join("\n");
}

function runCli(argv) {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
  const known = new Set(["--apply", "--check", "--json", "--list"]);
  const jsonAt = argv.indexOf("--json");
  const unknown = argv.filter((arg, index) => !known.has(arg) && (jsonAt < 0 || index !== jsonAt + 1));
  if (unknown.length > 0 || (jsonAt >= 0 && argv[jsonAt + 1] == null)) {
    console.error("Usage: node tool/architecture/move_tests.mjs [--list] [--json <file>] [--check | --apply]");
    return 64;
  }
  const dirty = argv.includes("--apply") ? dirtyFiles(root) : [];
  if (dirty.length > 0) {
    console.error(`Refusing to move tests in a tree with ${dirty.length} uncommitted change(s):\n${dirty.slice(0, 10).join("\n")}`);
    return 1;
  }
  const tree = readTree(root);
  const plan = planMoves(tree);
  console.log(summary(tree, plan));
  if (argv.includes("--list")) {
    for (const [from, to] of [...plan.moves].sort()) {
      const {why, subject} = plan.placed.get(from) ?? {why: "support"};
      console.log(`${from} -> ${to} (${why}${subject ? ` ${subject}` : ""})`);
    }
    for (const [file, {to, why}] of plan.placed) if (file === to) console.log(`${file} stays (${why})`);
  }
  if (jsonAt >= 0) {
    fs.writeFileSync(argv[jsonAt + 1], `${JSON.stringify({
      tests: Object.fromEntries(plan.placed), moves: Object.fromEntries(plan.moves), unusedSupport: plan.unused, clashes: plan.clashes,
    }, null, 1)}\n`);
  }
  for (const file of plan.unused) console.log(`No test uses ${file}; it stays.`);
  if (plan.clashes.length > 0) {
    console.error(`Two files would land on one path; name one of them in \`overrides\`:`);
    for (const [a, b, to] of plan.clashes) console.error(`- ${a} and ${b} -> ${to}`);
    return 1;
  }
  if (plan.misplaced.length > 0) {
    console.error(`A package may not import an app:\n${plan.misplaced.map((line) => `- ${line}`).join("\n")}`);
    return 1;
  }
  if (argv.includes("--check")) {
    if (plan.moves.size === 0) return 0;
    console.error("Run `node tool/architecture/move_tests.mjs --apply` to place these tests beside their code.");
    return 1;
  }
  if (!argv.includes("--apply")) return 0;
  const work = computeEdits(tree, plan);
  const {edits} = work;
  const left = notices(tree, plan, edits);
  applyPlan(tree, plan, work);
  console.log(`Moved ${plan.moves.size} files and rewrote ${edits.size}.`);
  if (left.length > 0) console.log(`Check by hand (${left.length}):\n${left.map((line) => `- ${line}`).join("\n")}`);
  const dart = [...edits.keys()].filter((file) => file.endsWith(".dart")).length;
  if (plan.moves.size > 0) console.log(`Next: flutter pub get, then dart format the ${dart} Dart files changed (git diff --cached --name-only).`);
  return 0;
}

if (process.argv[1] != null && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.exitCode = runCli(process.argv.slice(2));
}
