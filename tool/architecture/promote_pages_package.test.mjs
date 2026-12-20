import assert from "node:assert/strict";
import test from "node:test";

import {
  codegenOf,
  importedPackages,
  pageMoves,
  pagesProblems,
  parseArgs,
  renderPolicy,
  renderReadme,
  rewriteMentions,
  withForbiddenPackage,
  withoutDependency,
} from "./promote_pages_package.mjs";

test("the pages and the README move into the package, and the fonts link does not", () => {
  const moves = pageMoves([
    "lib/pages/event/event_screen.dart",
    "lib/pages/frame/routing/router.g.dart",
    "lib/assets/fonts",
    "lib/README.md",
    "apps/host/lib/main.dart",
  ]);
  assert.deepEqual(Object.fromEntries(moves), {
    "lib/pages/event/event_screen.dart": "packages/catch_pages/lib/event/event_screen.dart",
    "lib/pages/frame/routing/router.g.dart": "packages/catch_pages/lib/frame/routing/router.g.dart",
    "lib/README.md": "packages/catch_pages/lib/README.md",
  });
});

test("the root README's mentions move, and a context package's own README mention stays", () => {
  const moves = pageMoves(["lib/pages/event/event_screen.dart", "lib/README.md"]);
  const architecture = [
    "- `lib/README.md`: feature-first folder structure.",
    "     an empty public API (`lib/<id>.dart`) and `lib/README.md`;",
    "",
  ].join("\n");
  assert.deepEqual(rewriteMentions("docs/app_architecture.md", architecture, moves, []), {
    source: [
      "- `packages/catch_pages/lib/README.md`: feature-first folder structure.",
      "     an empty public API (`lib/<id>.dart`) and `lib/README.md`;",
      "",
    ].join("\n"),
    count: 1,
  });
  assert.throws(() => rewriteMentions("docs/app_architecture.md", "nothing\n", moves, []),
    /no longer says .*update packageReadmeMentions/u);
});

test("the code map carries over with a new Structure section and links two folders deeper", () => {
  const previous = [
    "---", "status: active", "---", "", "# Lib Code Map", "", "## Structure", "", "Old structure.", "",
    "Current ownership clarifications:", "", "- Kept.", "",
    "| `lib/hosts/{today,events,organizer}/README.md` | Host. |", "",
    "Read [Host Audience](../apps/host/lib/people/audience/README.md).", "",
  ].join("\n");
  const next = renderReadme(previous);
  assert.match(next, /^---\nstatus: active\n---\n\n# Shared Pages Code Map\n\n## Structure\n\n`catch_pages` holds/u);
  assert.doesNotMatch(next, /Old structure/u);
  assert.match(next, /Current ownership clarifications:\n\n- Kept\./u);
  assert.match(next, /\| `apps\/host\/lib\/\{today,events,organizer\}\/README\.md` \|/u);
  assert.match(next, /\]\(\.\.\/\.\.\/\.\.\/apps\/host\/lib\/people\/audience\/README\.md\)/u);
  assert.throws(() => renderReadme("# Other\n"), /no longer says/u);
});

test("imports name every package but the root and the pages themselves", () => {
  assert.deepEqual(importedPackages([
    "import 'package:catch_ui/catch_ui.dart';\nimport 'package:catch_dating_app/pages/x.dart';\n",
    "export 'package:catch_events/events.dart';\nimport 'package:catch_pages/y.dart';\nimport 'dart:async';\n",
  ]), ["catch_events", "catch_ui"]);
});

test("codegen is read from the generated files' generator marks", () => {
  const sources = {"a.g.dart": "// RiverpodGenerator\n", "b.freezed.dart": ""};
  assert.deepEqual(codegenOf(Object.keys(sources), (file) => sources[file]),
    {json: false, freezed: true, riverpod: true});
});

test("a dependency leaves with its body, and others stay", () => {
  const pubspec = "dependencies:\n  catch_dating_app:\n    path: ../..\n  catch_ui:\n    path: ../catch_ui\n  intl: any\n";
  assert.equal(withoutDependency(pubspec, "catch_dating_app"),
    "dependencies:\n  catch_ui:\n    path: ../catch_ui\n  intl: any\n");
  assert.equal(withoutDependency(pubspec, "missing"), pubspec);
});

test("an app policy forbids the root package, sorted and once", () => {
  const source = "export const p = {\n  host: {\n    projectRoot: \"apps/host\",\n    forbiddenPackages: [\"health\", \"shimmer\"],\n  },\n};";
  const once = withForbiddenPackage(source, "host", "catch_dating_app");
  assert.match(once, /forbiddenPackages: \["catch_dating_app", "health", "shimmer"\],/u);
  assert.equal(withForbiddenPackage(once, "host", "catch_dating_app"), once);
  assert.throws(() => withForbiddenPackage(source, "consumer", "x"), /no consumer policy/u);
});

test("the pages policy allows what the pages import and forbids the root package", () => {
  const policy = renderPolicy(["catch_ui", "catch_events", "flutter"]);
  assert.match(policy, /^ {2}catch_pages: \{$/mu);
  assert.match(policy, /allowedPackages: \["catch_events", "catch_ui", "flutter"\],/u);
  assert.match(policy, /forbiddenPackages: \["catch_dating_app", "health", "razorpay_flutter"\],/u);
});

test("--verify names files left in lib/, root imports and root dependencies", () => {
  const files = {
    "lib/pages/event/x.dart": "",
    "pubspec.yaml": "workspace:\n  - packages/catch_pages\n",
    "packages/catch_pages/pubspec.yaml": "name: catch_pages\n",
    "apps/host/pubspec.yaml": "dependencies:\n  catch_dating_app:\n    path: ../..\n",
    "apps/host/lib/main.dart": "import 'package:catch_dating_app/pages/x.dart';\n",
    "test/pages/x_test.dart": "import 'package:catch_dating_app/pages/x.dart';\n",
    "tool/architecture/context_map.json": "{\"pages\": \"packages/catch_pages/lib/\"}",
    "tool/platform/check_app_package_graph.mjs": "  catch_pages: {\n",
  };
  const problems = pagesProblems({files: Object.keys(files), read: (file) => files[file] ?? null});
  assert.deepEqual(problems, [
    "1 file(s) remain under lib/, e.g. lib/pages/event/x.dart.",
    "apps/host/pubspec.yaml still depends on catch_dating_app.",
    "apps/host/lib/main.dart still imports package:catch_dating_app/.",
  ]);
});

test("one mode at a time", () => {
  assert.equal(parseArgs(["--plan"]).mode, "plan");
  assert.equal(parseArgs(["--apply", "--no-bootstrap"]).bootstrap, false);
  assert.throws(() => parseArgs(["--plan", "--apply"]), /Choose one mode/u);
  assert.throws(() => parseArgs([]), /Choose a mode/u);
});
