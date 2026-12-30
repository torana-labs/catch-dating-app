import assert from "node:assert/strict";
import {execFileSync, spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";
import test from "node:test";
import {
  addDependencies, declaredNames, fitBackendLines, lineRule, mirrorOf, movedFolders, placeTests, planMoves, pubspecSection, readTree,
  rewriteDartFile, rewriteMentions, rewriteReads, sortDirectives, supportHome, useKitHelpers,
} from "./move_tests.mjs";

const here = path.dirname(fileURLToPath(import.meta.url));

const pubspec = (name, dependencies = [], depth = "../..") => [`name: ${name}`, "", "dependencies:", "  flutter:", "    sdk: flutter",
  ...dependencies.flatMap((entry) => [`  ${entry[0]}:`, `    path: ${depth === "." ? "" : "../"}${entry[1]}`]),
  "", "dev_dependencies:", "  flutter_test:", "    sdk: flutter", ""].join("\n");

/** A small workspace: kernel <- events <- pages <- the host app, the kit, and the test-support package. */
const workspace = {
  "pubspec.yaml": pubspec("catch_dating_app", [["catch_events", "packages/catch_events"], ["catch_host_app", "apps/host"]], "."),
  "packages/kernel/pubspec.yaml": pubspec("catch_kernel"),
  "packages/kernel/lib/clock.dart": "class FixedClock {}\n",
  "packages/platform/pubspec.yaml": pubspec("catch_platform", [["catch_ui", "catch_ui"], ["catch_kernel", "kernel"]]),
  "packages/platform/lib/theme/app_theme.dart": "class AppTheme {}\n",
  "packages/catch_ui/pubspec.yaml": pubspec("catch_ui"),
  "packages/catch_ui/lib/catch_ui.dart": "export 'src/generated/catch_ui_exports.dart';\n",
  "packages/catch_ui/lib/src/components/catch_badge.dart": "class CatchBadge {}\n",
  "packages/catch_events/pubspec.yaml": pubspec("catch_events", [["catch_kernel", "kernel"], ["catch_platform", "platform"]]),
  "packages/catch_events/lib/catch_events.dart": "export 'src/data/event_repository.dart';\nexport 'src/domain/event.dart';\n",
  "packages/catch_events/lib/src/data/event_repository.dart": "class EventRepository {}\n",
  "packages/catch_events/lib/src/domain/event.dart": "class Event {}\nenum EventState { open }\n",
  "packages/catch_test_support/pubspec.yaml": pubspec("catch_test_support", [["catch_events", "catch_events"]]),
  "packages/catch_test_support/lib/repo_file.dart": "Object repoFile(String path) => path;\n",
  "apps/host/pubspec.yaml": pubspec("catch_host_app", [["catch_events", "../packages/catch_events"]]),
  "apps/host/lib/today/today_screen.dart": "class TodayScreen {}\n",
};

function build(files) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-move-tests-"));
  for (const [file, text] of Object.entries({...workspace, ...files})) {
    fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
    fs.writeFileSync(path.join(root, file), text);
  }
  return {root, names: Object.keys({...workspace, ...files})};
}

function withTree(files, run) {
  const {root, names} = build(files);
  try {
    return run(readTree(root, names));
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
}

const importing = (...uris) => (body = "") => `${uris.map((uri) => `import '${uri}';`).join("\n")}\n\nvoid main() { ${body} }\n`;
const events = "package:catch_events/catch_events.dart";

const placements = (files) => withTree(files, (tree) =>
  Object.fromEntries([...placeTests(tree)].map(([file, {to}]) => [file, to])));

test("a test goes beside the library it is named after, in the most downstream package it imports", () => {
  assert.deepEqual(placements({
    "test/events/event_repository_test.dart": importing(events, "package:catch_kernel/clock.dart")("EventRepository(); FixedClock();"),
    "apps/host/test/hosts/today/today_screen_test.dart":
      importing("package:catch_host_app/today/today_screen.dart", events)("TodayScreen(); Event();"),
  }), {
    "test/events/event_repository_test.dart": "packages/catch_events/test/data/event_repository_test.dart",
    "apps/host/test/hosts/today/today_screen_test.dart": "apps/host/test/today/today_screen_test.dart",
  });
});

test("a test named after nothing goes beside the library it uses most", () => {
  assert.deepEqual(placements({"test/events/lifecycle_test.dart": importing(events)("Event(); EventState.open; Event(); EventRepository();")}),
    {"test/events/lifecycle_test.dart": "packages/catch_events/test/domain/lifecycle_test.dart"});
});

test("a test already beside code it uses stays", () => {
  const file = "packages/catch_events/test/domain/lifecycle_test.dart";
  assert.deepEqual(placements({[file]: importing(events)("Event(); EventRepository(); EventRepository();")}), {[file]: file});
});

test("goldens, integration tests, repo-wide checks and tests of no package stay in the root", () => {
  assert.deepEqual(placements({
    "test/goldens/event_test.dart": importing(events)("Event();"),
    "test/architecture/no_cycles_test.dart": importing("dart:io")(),
    "test/lint_contracts/rules_test.dart": importing("dart:io")(),
    "test/domain/schema_test.dart": importing("dart:io")(),
  }), {
    "test/goldens/event_test.dart": "test/goldens/event_test.dart",
    "test/architecture/no_cycles_test.dart": "test/architecture/no_cycles_test.dart",
    "test/lint_contracts/rules_test.dart": "test/lint_contracts/rules_test.dart",
    "test/domain/schema_test.dart": "test/architecture/schema_test.dart",
  });
});

test("a kit test moves into the kit without the generated export list on disk, or above it when it needs more than the kit has", () => {
  const badge = "package:catch_ui/catch_ui.dart";
  assert.deepEqual(placements({
    "test/core/catch_badge_test.dart": importing(badge)("CatchBadge();"),
    "test/core/themed/catch_badge_test.dart": importing(badge, "package:catch_platform/theme/app_theme.dart")("CatchBadge(); AppTheme();"),
  }), {
    "test/core/catch_badge_test.dart": "packages/catch_ui/test/components/catch_badge_test.dart",
    "test/core/themed/catch_badge_test.dart": "packages/platform/test/catch_ui/components/catch_badge_test.dart",
  });
});

test("a test whose support files import an app stays in that app", () => {
  assert.deepEqual(placements({
    "apps/host/test/events/event_repository_test.dart": importing(events, "support/app.dart")("EventRepository(); pump();"),
    "apps/host/test/events/support/app.dart": "import 'package:catch_host_app/today/today_screen.dart';\nvoid pump() => TodayScreen();\n",
  }), {"apps/host/test/events/event_repository_test.dart": "apps/host/test/today/event_repository_test.dart"});
});

test("support files follow their users: beside one package's tests, or into the shared package", () => {
  withTree({
    "test/events/event_repository_test.dart": importing(events, "support/fake_store.dart", "../fakes/clock.dart")("EventRepository();"),
    "test/events/support/fake_store.dart": "class FakeStore {}\n",
    "test/fakes/clock.dart": "class FakeClock {}\n",
    "apps/host/test/today/today_screen_test.dart":
      importing("package:catch_host_app/today/today_screen.dart", "../../../../test/fakes/clock.dart")("TodayScreen();"),
    "test/events/unused.dart": "class Unused {}\n",
  }, (tree) => {
    const {moves, unused, clashes, misplaced} = planMoves(tree);
    assert.deepEqual(Object.fromEntries(moves), {
      "test/events/event_repository_test.dart": "packages/catch_events/test/data/event_repository_test.dart",
      "test/events/support/fake_store.dart": "packages/catch_events/test/data/support/fake_store.dart",
      "test/fakes/clock.dart": "packages/catch_test_support/lib/clock.dart",
    });
    assert.deepEqual([unused, clashes, misplaced], [["test/events/unused.dart"], [], []]);
  });
});

test("a support file several folders share sits in their package's support folder", () => {
  assert.equal(supportHome("test/fakes/clock.dart", ["packages/p/test/a/x_test.dart", "packages/p/test/b/y_test.dart"]),
    "packages/p/test/support/clock.dart");
  assert.equal(supportHome("packages/p/test/clock.dart", ["packages/p/test/a/x_test.dart"], true), "packages/p/test/clock.dart");
});

test("two tests bound for one path are reported", () => {
  withTree({
    "test/one/event_repository_test.dart": importing(events)("EventRepository();"),
    "test/two/event_repository_test.dart": importing(events)("EventRepository();"),
  }, (tree) => assert.deepEqual(planMoves(tree).clashes, [["test/one/event_repository_test.dart", "test/two/event_repository_test.dart",
    "packages/catch_events/test/data/event_repository_test.dart"]]));
});

test("a library's test folder drops src/ and generated/", () => {
  const packages = [{dir: "packages/p/", lib: "packages/p/lib/", name: "p"}];
  assert.equal(mirrorOf("packages/p/lib/src/data/a.dart", packages), "data");
  assert.equal(mirrorOf("packages/p/lib/domain/generated/a.dart", packages), "domain");
  assert.equal(mirrorOf("packages/p/lib/a.dart", packages), ".");
});

test("declared names include generated providers", () => {
  assert.deepEqual([...declaredNames("@riverpod\nFuture<int> eventCount(Ref ref) async => 1;\nconst eventLimit = 3;\n  int hidden() => 1;\n")],
    ["eventCount", "eventCountProvider", "eventLimit"]);
});

const packages = [{dir: "packages/p/", lib: "packages/p/lib/", name: "p"}, {dir: "", lib: "lib/", name: "app"}];
const moves = new Map([["test/a/x_test.dart", "packages/p/test/a/x_test.dart"], ["test/a/y.dart", "packages/p/test/a/y.dart"]]);

test("path mentions follow files, whole folders and package-relative names, and nothing else", () => {
  const folders = movedFolders(["test/a/x_test.dart", "test/a/y.dart", "test/b/z_test.dart"], moves);
  assert.deepEqual(Object.fromEntries(folders), {"test/a": "packages/p/test/a"});
  const rewrite = (source, file = "docs/a.md") => rewriteMentions(source, {file, moves, folders, packages}).text;
  assert.equal(rewrite("run `flutter test test/a/x_test.dart` or test/a/, test/a/**"),
    "run `flutter test packages/p/test/a/x_test.dart` or packages/p/test/a/, packages/p/test/a/**");
  assert.equal(rewrite("test/b/z_test.dart latest/a/x_test.dart functions/test/a/x_test.dart"),
    "test/b/z_test.dart latest/a/x_test.dart functions/test/a/x_test.dart");
  assert.equal(rewrite('"../../test/a/y.dart"', "functions/test/deep.ts"), '"../../packages/p/test/a/y.dart"');
});

test("relative imports, parts and mentions in a moved test are rewritten", () => {
  const source = "import 'package:flutter_test/flutter_test.dart';\n\nimport '../b/z.dart';\nimport 'y.dart';\n\n// See test/a/y.dart.\nvoid main() {}\n";
  const all = new Map([...moves, ["test/b/z.dart", "packages/catch_test_support/lib/b/z.dart"]]);
  const next = rewriteDartFile(source, {file: "test/a/x_test.dart", moves: all, folders: new Map(), exists: () => false,
    packages: [{dir: "packages/catch_test_support/", lib: "packages/catch_test_support/lib/", name: "catch_test_support"}, ...packages]});
  assert.equal(next, "import 'package:catch_test_support/b/z.dart';\nimport 'package:flutter_test/flutter_test.dart';\n\nimport 'y.dart';\n\n" +
    "// See packages/p/test/a/y.dart.\nvoid main() {}\n");
});

test("reads from the old working directory name the repository path; computed and absolute ones are left", () => {
  const exists = (name) => ["docs/a.md", "docs"].includes(name);
  const at = {from: "test/a/x_test.dart", to: "packages/p/test/a/x_test.dart", packages, exists};
  assert.equal(rewriteReads("import 'dart:io';\n\nfinal a = File('docs/a.md').readAsStringSync();\n", at),
    "import 'package:catch_test_support/repo_file.dart';\n\nfinal a = repoFile('docs/a.md').readAsStringSync();\n");
  const kept = "import 'dart:io';\n\nfinal a = File('/tmp/x'); final b = File(name); final c = File('$dir/x');\n";
  assert.equal(rewriteReads(kept, at), kept);
  // A move inside one package keeps its working directory.
  const inside = "import 'dart:io';\nfinal a = File('docs/a.md');\n";
  assert.equal(rewriteReads(inside, {...at, to: "test/architecture/x_test.dart"}), inside);
});

test("directives are ordered, and a header that holds a comment is left alone", () => {
  assert.equal(sortDirectives("import 'b.dart';\nimport 'package:x/x.dart';\nimport 'dart:io';\nvoid main() {}\n"),
    "import 'dart:io';\n\nimport 'package:x/x.dart';\n\nimport 'b.dart';\nvoid main() {}\n");
  const noted = "import 'b.dart';\n// Why.\nimport 'a.dart';\n";
  assert.equal(sortDirectives(noted), noted);
});

test("a test that moves into the kit uses the kit's own helpers", () => {
  assert.equal(useKitHelpers("import 'package:catch_test_support/test_pump_helpers.dart';\nawait pumpFeatureUi(tester);",
    "packages/catch_ui/test/components/catch_badge_test.dart"), "import '../support/pump_helpers.dart';\nawait pumpUi(tester);");
});

test("a backend line that a longer path pushed past 80 wraps or is exempted, once", () => {
  const long = `  const path = "../packages/${"x".repeat(70)}.json";`;
  const next = fitBackendLines(`${long}\n  // ${"a".repeat(70)} pins these.\n`, "");
  assert.equal(next, `  // eslint-disable-next-line max-len\n${long}\n  // ${"a".repeat(70)} pins\n  // these.\n`);
  assert.equal(fitBackendLines(next, ""), next);
  assert.equal(fitBackendLines(long, long), long, "a line that was long already is not touched");
  const relaxed = lineRule('"max-len": ["error", {code: 120, ignoreStrings: true}],');
  assert.deepEqual([lineRule("rules: {}"), relaxed], [{limit: 80, strings: false}, {limit: 120, strings: true}]);
  assert.equal(fitBackendLines(`${long.replace("json", "x".repeat(60))}`, "", relaxed), long.replace("json", "x".repeat(60)));
});

test("missing dev dependencies go in by name, once, and a missing section is created", () => {
  const specs = new Map([["catch_test_support", ["  catch_test_support:", "    path: ../catch_test_support"]]]);
  const source = pubspec("p");
  const next = addDependencies(source, ["catch_test_support"], specs, "dev_dependencies");
  assert.deepEqual([...pubspecSection(next, "dev_dependencies").keys()], ["catch_test_support", "flutter_test"]);
  assert.equal(addDependencies(next, [], specs, "dev_dependencies"), next);
  const bare = addDependencies("name: p\n\nflutter:\n  uses-material-design: true\n", ["catch_test_support"], specs, "dev_dependencies");
  assert.equal(bare, "name: p\n\ndev_dependencies:\n  catch_test_support:\n    path: ../catch_test_support\n\nflutter:\n  uses-material-design: true\n");
});

/** A committed workspace that holds this script, as the command line needs. */
function withRepository(files, run) {
  const copied = {};
  for (const name of ["architecture/move_tests.mjs", "architecture/lib/dart_moves.mjs", "design/generate_catch_ui_barrel.mjs",
    "lib/catch_source_roots.mjs", "lib/repo_paths.mjs"]) {
    copied[`tool/${name}`] = fs.readFileSync(path.join(here, "..", name), "utf8");
  }
  const {root} = build({...files, ...copied});
  const git = (...args) => execFileSync("git", ["-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "core.hooksPath=/dev/null", ...args],
    {cwd: root, encoding: "utf8"});
  const move = (...args) => spawnSync(process.execPath, ["tool/architecture/move_tests.mjs", ...args], {cwd: root, encoding: "utf8"});
  try {
    git("init", "-q");
    git("add", "-A");
    git("commit", "-qm", "start");
    return run({root, git, move});
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
}

const file = "test/events/event_repository_test.dart";
const moved = "packages/catch_events/test/data/event_repository_test.dart";

test("--apply moves with git, rewrites references, and a second run changes nothing", () => {
  withRepository({
    [file]: importing(events, "package:catch_kernel/clock.dart", "package:catch_test_support/repo_file.dart")("EventRepository('assets/icon.png');"),
    "docs/a.md": `See ${file}.\n`,
    "assets/icon.png": "",
  }, ({root, git, move}) => {
    assert.equal(move("--check").status, 1);
    assert.equal(git("status", "--porcelain"), "", "--check writes nothing");
    const first = move("--apply");
    assert.equal(first.status, 0, first.stderr);
    assert.match(first.stdout, /event_repository_test\.dart loads assets\/icon\.png, which its package does not bundle/u);
    assert.ok(fs.existsSync(path.join(root, moved)) && !fs.existsSync(path.join(root, "test")));
    assert.match(git("diff", "--cached", "--name-status"), /^R\d+\ttest\/events\/event_repository_test\.dart\tpackages/mu);
    assert.equal(fs.readFileSync(path.join(root, "docs/a.md"), "utf8"), `See ${moved}.\n`);
    assert.ok(pubspecSection(fs.readFileSync(path.join(root, "packages/catch_events/pubspec.yaml"), "utf8"), "dev_dependencies").has("catch_test_support"));
    git("commit", "-qam", "moved");
    assert.equal(move("--apply").status, 0);
    assert.equal(git("status", "--porcelain"), "");
    assert.equal(move("--check").status, 0);
  });
});

test("--apply refuses a dirty tree and a clash, and unknown options are refused", () => {
  withRepository({[file]: importing(events)("EventRepository();")}, ({root, git, move}) => {
    fs.writeFileSync(path.join(root, "notes.txt"), "mine\n");
    const dirty = move("--apply");
    assert.equal(dirty.status, 1);
    assert.match(dirty.stderr, /uncommitted/u);
    assert.ok(fs.existsSync(path.join(root, file)));
    fs.mkdirSync(path.join(root, "test/more"));
    fs.copyFileSync(path.join(root, file), path.join(root, "test/more/event_repository_test.dart"));
    git("add", "-A");
    git("commit", "-qm", "clash");
    const clash = move("--apply");
    assert.equal(clash.status, 1);
    assert.match(clash.stderr, /land on one path/u);
    assert.equal(git("status", "--porcelain"), "");
    assert.equal(move("--aply").status, 64);
  });
});
