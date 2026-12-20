import assert from "node:assert/strict";
import test from "node:test";
import {
  contextPackageRootsOf,
  contextPackageUriRootsOf,
  contextRootOf,
  isContextModelLayerIn,
  placeContextPathIn,
  retiredContextsRoot,
} from "./catch_source_roots.mjs";

const map = {
  roots: {pages: "lib/pages/"},
  contexts: [{id: "account", owns: "a", package: "catch_account"}, {id: "formats", owns: "f", package: "catch_formats"}],
};

test("the retired contexts root places nothing", () => {
  assert.equal(retiredContextsRoot, "lib/contexts/");
  assert.equal(placeContextPathIn(map, "lib/contexts/account/domain/user.dart"), null);
  assert.equal(placeContextPathIn(map, "lib/pages/frame/a.dart"), null);
  assert.deepEqual(placeContextPathIn(map, "packages/catch_account/lib/account.dart"),
    {context: "account", layer: null, rest: "account.dart"});
  assert.throws(() => contextRootOf(map, "rooms"), /rooms is not a declared context with a package/u);
});

test("a promoted context is placed by its package root", () => {
  assert.deepEqual(contextPackageRootsOf(map), ["packages/catch_account/lib", "packages/catch_formats/lib"]);
  assert.equal(contextRootOf(map, "formats"), "packages/catch_formats/lib/");
  assert.deepEqual(placeContextPathIn(map, "packages/catch_formats/lib/domain/plan.dart"),
    {context: "formats", layer: "domain", rest: "domain/plan.dart"});
  assert.equal(isContextModelLayerIn(map, "packages/catch_formats/lib/data/repo.dart"), true);
  assert.equal(isContextModelLayerIn(map, "packages/catch_formats/lib/parts/tile.dart"), false);
  assert.equal(placeContextPathIn(map, "packages/catch_ui/lib/src/a.dart"), null);
  assert.deepEqual(contextPackageUriRootsOf(map), [
    {uri: "package:catch_account/", root: "packages/catch_account/lib/"},
    {uri: "package:catch_formats/", root: "packages/catch_formats/lib/"},
  ]);
});

test("every manual source-root reader exists", async () => {
  const {manualSourceRootReaders} = await import("./catch_source_roots.mjs");
  const fs = await import("node:fs");
  const {fromRepo} = await import("./repo_paths.mjs");
  for (const reader of manualSourceRootReaders) {
    assert.equal(fs.existsSync(fromRepo(reader.path)), true, reader.path);
  }
});
