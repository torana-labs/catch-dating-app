import assert from "node:assert/strict";
import test from "node:test";
import {
  contextPackageRootsOf,
  contextPackageUriRootsOf,
  contextRootOf,
  isContextModelLayerIn,
  placeContextPathIn,
} from "./catch_source_roots.mjs";

const map = {
  roots: {contexts: "lib/contexts/"},
  contexts: [{id: "account", owns: "a"}, {id: "formats", owns: "f", package: "catch_formats"}],
};

test("an unpromoted context stays under roots.contexts and adds no package root", () => {
  const unpromoted = {...map, contexts: [{id: "account", owns: "a"}]};
  assert.deepEqual(contextPackageRootsOf(unpromoted), []);
  assert.equal(contextRootOf(unpromoted, "account"), "lib/contexts/account/");
  assert.deepEqual(placeContextPathIn(unpromoted, "lib/contexts/account/domain/user.dart"),
    {context: "account", layer: "domain", rest: "domain/user.dart"});
  assert.deepEqual(placeContextPathIn(unpromoted, "lib/contexts/account/account.dart"),
    {context: "account", layer: null, rest: "account.dart"});
  assert.equal(placeContextPathIn(unpromoted, "lib/pages/frame/a.dart"), null);
});

test("a promoted context is placed by its package root", () => {
  assert.deepEqual(contextPackageRootsOf(map), ["packages/catch_formats/lib"]);
  assert.equal(contextRootOf(map, "formats"), "packages/catch_formats/lib/");
  assert.deepEqual(placeContextPathIn(map, "packages/catch_formats/lib/domain/plan.dart"),
    {context: "formats", layer: "domain", rest: "domain/plan.dart"});
  assert.equal(isContextModelLayerIn(map, "packages/catch_formats/lib/data/repo.dart"), true);
  assert.equal(isContextModelLayerIn(map, "packages/catch_formats/lib/parts/tile.dart"), false);
  assert.equal(placeContextPathIn(map, "packages/catch_ui/lib/src/a.dart"), null);
  assert.deepEqual(contextPackageUriRootsOf(map),
    [{uri: "package:catch_formats/", root: "packages/catch_formats/lib/"}]);
});

test("every manual source-root reader exists", async () => {
  const {manualSourceRootReaders} = await import("./catch_source_roots.mjs");
  const fs = await import("node:fs");
  const {fromRepo} = await import("./repo_paths.mjs");
  for (const reader of manualSourceRootReaders) {
    assert.equal(fs.existsSync(fromRepo(reader.path)), true, reader.path);
  }
});
