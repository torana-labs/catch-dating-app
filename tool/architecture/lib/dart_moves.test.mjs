// The shared move mechanics that move_tests.mjs and
// promote_context_package.mjs build on. These cases came over from the retired
// move_to_contexts.mjs test (docs/app_architecture.md, Adding a context), with
// every context placed in its package.
import assert from "node:assert/strict";
import test from "node:test";
import {loadContextMap} from "../check_context_map.mjs";
import {
  pruneLegacyEntries,
  rewriteDartDirectives,
  sortPackages,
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
