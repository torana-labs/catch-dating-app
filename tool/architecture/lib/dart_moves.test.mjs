// The shared move mechanics that move_screens.mjs, promote_context_package.mjs
// and the organizer renames build on. These cases came over from the retired
// move_to_contexts.mjs test (docs/app_architecture.md, Adding a context), with
// every context placed in its package.
import assert from "node:assert/strict";
import test from "node:test";
import {loadContextMap} from "../check_context_map.mjs";
import {
  barrelSource,
  pruneLegacyEntries,
  rewriteDartDirectives,
  rewritePathMentions,
  sortPackages,
  withBarrelExports,
} from "./dart_moves.mjs";

const map = loadContextMap(JSON.stringify({
  roots: {
    pages: "lib/pages/",
    kernel: "packages/kernel/lib/",
    platform: "packages/platform/lib/",
  },
  contexts: [
    {id: "events", owns: "Events.", package: "catch_events"},
    {id: "bookings", owns: "Bookings.", package: "catch_bookings"},
  ],
  legacy: [
    {path: "lib/events/", context: "events"},
    {path: "lib/events/domain/event_participation", context: "bookings"},
  ],
}));

const packages = sortPackages([
  {name: "catch_dating_app", dir: "", lib: "lib/"},
  {name: "catch_events", dir: "packages/catch_events/", lib: "packages/catch_events/lib/"},
  {name: "catch_bookings", dir: "packages/catch_bookings/", lib: "packages/catch_bookings/lib/"},
]);

test("rewriteDartDirectives routes cross-context imports through the context's barrel", () => {
  const moves = new Map([
    ["lib/events/domain/event.dart", "packages/catch_events/lib/domain/event.dart"],
    ["lib/events/domain/event_participation.dart", "packages/catch_bookings/lib/domain/event_participation.dart"],
    ["lib/events/domain/event_participation.g.dart", "packages/catch_bookings/lib/domain/event_participation.g.dart"],
  ]);
  const barrelExports = new Map();
  const result = rewriteDartDirectives({
    file: "lib/events/domain/event_participation.dart",
    source: [
      "import 'package:catch_dating_app/events/domain/event.dart';",
      "import 'package:freezed_annotation/freezed_annotation.dart';",
      "",
      "part 'event_participation.g.dart';",
      "",
    ].join("\n"),
    moves,
    map,
    barrelExports,
    packages,
  });
  assert.equal(result.changed, true);
  assert.match(result.source, /^import 'package:catch_events\/events\.dart';$/mu);
  assert.match(result.source, /part 'event_participation\.g\.dart';/u);
  assert.deepEqual([...barrelExports.get("events")], ["packages/catch_events/lib/domain/event.dart"]);
});

test("rewriteDartDirectives keeps one import when two files share a barrel", () => {
  const moves = new Map([
    ["lib/events/domain/a.dart", "packages/catch_events/lib/domain/a.dart"],
    ["lib/events/domain/b.dart", "packages/catch_events/lib/domain/b.dart"],
    ["lib/events/domain/event_participation.dart", "packages/catch_bookings/lib/domain/event_participation.dart"],
  ]);
  const result = rewriteDartDirectives({
    file: "lib/events/domain/event_participation.dart",
    source: [
      "import 'package:catch_dating_app/events/domain/a.dart';",
      "import 'package:catch_dating_app/events/domain/b.dart';",
      "",
    ].join("\n"),
    moves,
    map,
    packages,
  });
  assert.equal(result.source.match(/package:catch_events\/events\.dart/gu).length, 1);
});

test("rewriteDartDirectives points files outside a context at the moved file", () => {
  const moves = new Map([["lib/events/domain/event.dart", "packages/catch_events/lib/domain/event.dart"]]);
  const spec = rewriteDartDirectives({
    file: "test/events/event_test.dart",
    source: "import 'package:catch_dating_app/events/domain/event.dart';\nimport 'events_test_helpers.dart';\n",
    moves,
    map,
    packages,
  });
  assert.equal(
    spec.source,
    "import 'package:catch_events/domain/event.dart';\nimport 'events_test_helpers.dart';\n",
  );
});

test("barrelSource lists the files other contexts import, relative and sorted", () => {
  const source = barrelSource("events", new Set([
    "packages/catch_events/lib/domain/event.dart",
    "packages/catch_events/lib/data/event_repository.dart",
  ]), map);
  assert.match(source, /export 'data\/event_repository\.dart';\nexport 'domain\/event\.dart';/u);
  assert.match(source, /Written by tool\/architecture\/move_screens\.mjs/u);
});

test("withBarrelExports adds only missing exports to an existing barrel", () => {
  const source = "// Public API.\nexport 'domain/event.dart';\n";
  const merged = withBarrelExports(source, "events", new Set([
    "packages/catch_events/lib/domain/event.dart",
    "packages/catch_events/lib/parts/event_card.dart",
  ]), map);
  assert.equal(merged, "// Public API.\nexport 'domain/event.dart';\nexport 'parts/event_card.dart';\n");
  assert.equal(withBarrelExports(source, "events", new Set(["packages/catch_events/lib/domain/event.dart"]), map), source);
});

test("rewritePathMentions swaps whole moved paths only", () => {
  const moves = new Map([["lib/events/domain/event.dart", "lib/pages/events/event.dart"]]);
  const {source, count} = rewritePathMentions(
    '"lib/events/domain/event.dart" lib/events/domain/event.dart:12 lib/events/domain/event.dart.bak x/lib/events/domain/event.dart',
    moves,
  );
  assert.equal(count, 3);
  assert.equal(
    source,
    '"lib/pages/events/event.dart" lib/pages/events/event.dart:12 lib/pages/events/event.dart.bak x/lib/events/domain/event.dart',
  );
});

test("rewritePathMentions also swaps package URIs that generators embed", () => {
  const moves = new Map([["lib/events/domain/event.dart", "lib/pages/events/event.dart"]]);
  const {source, count} = rewritePathMentions(
    `"import 'package:catch_dating_app/events/domain/event.dart';" 'package:catch_dating_app/events/domain/event_draft.dart'`,
    moves,
  );
  assert.equal(count, 1);
  assert.equal(
    source,
    `"import 'package:catch_dating_app/pages/events/event.dart';" 'package:catch_dating_app/events/domain/event_draft.dart'`,
  );
});

test("rewritePathMentions moves folder mentions and quoted leading-slash fragments", () => {
  const moves = new Map([["lib/core/fcm_service.dart", "lib/platform/push/fcm_service.dart"]]);
  const folders = [["lib/core/theme/", "lib/platform/theme/"]];
  const {source, count} = rewritePathMentions([
    "path.endsWith('/lib/core/fcm_service.dart')",
    "'/lib/core/theme/' lib/core/theme lib/core/theme/app_theme.dart",
    "'package:catch_dating_app/core/theme/app_theme.dart'",
    "lib/core/theme_extras.dart apps/host/lib/core/theme/x.dart x/lib/core/fcm_service.dart",
    "read('../../../../lib/core/fcm_service.dart')",
  ].join("\n"), moves, folders);
  assert.equal(count, 6);
  assert.equal(source, [
    "path.endsWith('/lib/platform/push/fcm_service.dart')",
    "'/lib/platform/theme/' lib/platform/theme lib/platform/theme/app_theme.dart",
    "'package:catch_dating_app/platform/theme/app_theme.dart'",
    "lib/core/theme_extras.dart apps/host/lib/core/theme/x.dart x/lib/core/fcm_service.dart",
    "read('../../../../lib/platform/push/fcm_service.dart')",
  ].join("\n"));
});

test("rewritePathMentions leaves a line that already names the destination", () => {
  // The Host cycle wave (#2841): lists that name the old and new roots side
  // by side came out naming the new root twice.
  const folders = [["lib/hosts/", "apps/host/lib/"]];
  const {source, count} = rewritePathMentions([
    'for (const hostFolder of ["lib/hosts", "apps/host/lib"]) {',
    "  return [`lib/hosts/${id}`, `apps/host/lib/${appDestinations.get(id) ?? id}`];",
    'const legacyRoot = "lib/hosts";',
  ].join("\n"), new Map(), folders);
  assert.equal(count, 1);
  assert.equal(source, [
    'for (const hostFolder of ["lib/hosts", "apps/host/lib"]) {',
    "  return [`lib/hosts/${id}`, `apps/host/lib/${appDestinations.get(id) ?? id}`];",
    'const legacyRoot = "apps/host/lib";',
  ].join("\n"));
});

test("rewritePathMentions gives only lib/ folders a package URI form", () => {
  const folders = [["test/clubs/", "test/organizers/"], ["widgetbook/lib/clubs/", "widgetbook/lib/organizers/"]];
  const {source, count} = rewritePathMentions([
    "test/clubs/club_test.dart widgetbook/lib/clubs/catalog",
    "'package:catch_dating_app/clubs/clubs.dart'",
  ].join("\n"), new Map(), folders);
  assert.equal(count, 2);
  assert.equal(source, [
    "test/organizers/club_test.dart widgetbook/lib/organizers/catalog",
    "'package:catch_dating_app/clubs/clubs.dart'",
  ].join("\n"));
});

test("pruneLegacyEntries drops entries that no longer place a file", () => {
  const {source, removed} = pruneLegacyEntries([
    "  \"legacy\": [",
    "    {\"path\": \"lib/events/\", \"context\": \"events\"},",
    "    {\"path\": \"lib/hosts/data/crm/\", \"context\": \"bookings\"}",
    "  ]",
  ].join("\n"), ["lib/events/presentation/event_screen.dart"]);
  assert.equal(removed, 1);
  assert.equal(source, [
    "  \"legacy\": [",
    "    {\"path\": \"lib/events/\", \"context\": \"events\"}",
    "  ]",
  ].join("\n"));
});
