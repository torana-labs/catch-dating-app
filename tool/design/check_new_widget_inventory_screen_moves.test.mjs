// A Phase 4 screen move or Phase 6 context promotion relocates legacy widgets
// unchanged; the new-widget gate treats the widgets a recorded move carried as
// moved legacy UI, not new UI.
import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {writeComponentRegistry} from "./lib/component_registry.mjs";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");

test("widgets a recorded screen move or context promotion carried leave the gate; an unrecorded move does not", (t) => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-new-widget-screen-move-"));
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  for (const file of [
    "tool/lib/repo_paths.mjs",
    "tool/design/check_new_widget_inventory.mjs",
    "tool/design/lib/component_registry.mjs",
    "tool/lib/split_registry.mjs",
    "tool/design/component_concepts.mjs",
    "tool/design/lib/component_naming.mjs",
    "design/components/catch.components.schema.json",
    "tool/design/lib/new_widget_inventory_declarations.mjs",
    "tool/design/lib/owned_composition_renderers.mjs",
    "tool/design/lib/production_widget_roots.mjs",
    "tool/lib/catch_source_roots.mjs",
    "tool/design/lib/widgetbook_use_cases.mjs",
  ]) {
    fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
    fs.copyFileSync(path.join(repoRoot, file), path.join(root, file));
  }
  const write = (file, text) => {
    fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
    fs.writeFileSync(path.join(root, file), text);
  };
  const git = (...args) => {
    const result = spawnSync("git", args, {cwd: root, encoding: "utf8"});
    assert.equal(result.status, 0, result.stderr);
  };
  const legacy = "lib/rooms/presentation/room_map.dart";
  const moved = "lib/pages/live_room/room_map.dart";
  const source = [
    "class RoomMap extends StatelessWidget {",
    "  Widget build(BuildContext context) => _Legend();",
    "  Widget legend() => _Legend();",
    "}",
    "class _Legend extends StatelessWidget {}",
    "",
  ].join("\n");
  write(legacy, source);
  writeComponentRegistry(root, {components: []});
  git("init", "--quiet");
  git("add", "-A");
  git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
    "-c", "commit.gpgsign=false", "commit", "--quiet", "-m", "Fixture base");
  fs.rmSync(path.join(root, legacy));
  write(moved, source);
  const run = () => spawnSync(process.execPath,
    ["tool/design/check_new_widget_inventory.mjs", "--base", "HEAD", "--check", "--json", "--no-write"],
    {cwd: root, encoding: "utf8"});

  // Without a record the private class, the helper and the uncovered public
  // widget are blocked, as for any other move.
  const unrecorded = run();
  assert.equal(unrecorded.status, 1);
  assert.ok(JSON.parse(unrecorded.stdout).summary.unresolved > 0);

  write("tool/architecture/screen_moves/page-live-room.json", JSON.stringify({
    version: 1, group: "page-live-room", sequence: 1, entries: [], moves: {[legacy]: moved}, folders: {},
  }));
  const recorded = run();
  assert.equal(recorded.status, 0, recorded.stdout + recorded.stderr);
  const report = JSON.parse(recorded.stdout);
  assert.equal(report.summary.unresolved, 0);
  assert.equal(report.summary.screenMovedWidgetClasses, 2);
  assert.equal(report.summary.screenMovedWidgetReturningHelpers, 1);
  assert.deepEqual(report.screenMovedWidgets.map(({name, from}) => [name, from]),
    [["RoomMap", legacy], ["_Legend", legacy]].sort());

  // A context promotion record carries the same way.
  fs.rmSync(path.join(root, "tool/architecture/screen_moves"), {recursive: true});
  const promoted = "packages/catch_rooms/lib/parts/room_map.dart";
  fs.rmSync(path.join(root, moved));
  write(promoted, source);
  write("tool/architecture/context_map.json", JSON.stringify({
    roots: {contexts: "lib/contexts/"}, contexts: [{id: "rooms", package: "catch_rooms"}],
  }));
  write("tool/architecture/context_promotions/rooms.json", JSON.stringify({
    context: "rooms", package: "catch_rooms", moves: {[legacy]: promoted},
  }));
  const viaPromotion = run();
  assert.equal(viaPromotion.status, 0, viaPromotion.stdout + viaPromotion.stderr);
  assert.equal(JSON.parse(viaPromotion.stdout).summary.screenMovedWidgetClasses, 2);
  fs.rmSync(path.join(root, "tool/architecture/context_promotions"), {recursive: true});
  fs.rmSync(path.join(root, "tool/architecture/context_map.json"));
  fs.rmSync(path.join(root, "packages"), {recursive: true});
  write(moved, source);
  write("tool/architecture/screen_moves/page-live-room.json", JSON.stringify({
    version: 1, group: "page-live-room", sequence: 1, entries: [], moves: {[legacy]: moved}, folders: {},
  }));

  // A widget added beside the moved ones is still new.
  write(moved, `${source}class _Badge extends StatelessWidget {}\n`);
  const added = run();
  assert.equal(added.status, 1);
  assert.deepEqual(JSON.parse(added.stdout).addedWidgets.map(({name}) => name), ["_Badge"]);

  // A mechanical rename carries the same declarations under new names once
  // the record lists them; an unlisted rename is new UI.
  const renamedSource = source.replaceAll("RoomMap", "RoomPlan").replaceAll("_Legend", "_Key")
    .replace("legend()", "key()");
  write(moved, renamedSource);
  const unlisted = run();
  assert.equal(unlisted.status, 1);
  write("tool/architecture/screen_moves/page-live-room.json", JSON.stringify({
    version: 1, group: "page-live-room", sequence: 1, entries: [], moves: {[legacy]: moved}, folders: {},
    renames: {RoomMap: "RoomPlan", _Legend: "_Key", legend: "key"},
  }));
  const renamed = run();
  assert.equal(renamed.status, 0, renamed.stdout + renamed.stderr);
  const renamedReport = JSON.parse(renamed.stdout);
  assert.equal(renamedReport.summary.screenMovedWidgetClasses, 2);
  assert.equal(renamedReport.summary.screenMovedWidgetReturningHelpers, 1);
});
