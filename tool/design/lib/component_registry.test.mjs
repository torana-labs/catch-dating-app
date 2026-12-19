import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {
  hasComponentRegistry,
  loadComponentRecords,
  loadComponentRegistry,
  registryInputs,
  registryPath,
  writeComponentRegistry,
} from "./component_registry.mjs";

function tempRoot(t) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-component-registry-"));
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  return root;
}

test("the repository's registry assembles with its header and components", () => {
  const registry = loadComponentRegistry();
  for (const key of ["$schema", "version", "sourceOfTruth", "interactionContracts", "roleNounRedirects", "components"]) {
    assert.ok(key in registry, key);
  }
  assert.ok(registry.components.length > 0);
  assert.equal(new Set(registry.components.map((component) => component.id)).size, registry.components.length);
  assert.deepEqual(loadComponentRecords(), registry.components);
  assert.ok(registryInputs.includes(registryPath));
});

test("a written registry reads back unchanged", (t) => {
  const root = tempRoot(t);
  assert.equal(hasComponentRegistry(root), false);
  const registry = {version: 4, components: [{id: "catch.probe", name: "CatchProbe"}]};
  writeComponentRegistry(root, registry);
  assert.equal(hasComponentRegistry(root), true);
  assert.deepEqual(loadComponentRegistry(root), registry);
  assert.deepEqual(loadComponentRecords(root), registry.components);
  writeComponentRegistry(root, {version: 4});
  assert.deepEqual(loadComponentRecords(root), []);
});

test("a missing or malformed registry names the file", (t) => {
  const root = tempRoot(t);
  assert.throws(() => loadComponentRegistry(root), /catch\.components\.json cannot be read/u);
  fs.mkdirSync(path.join(root, path.dirname(registryPath)), {recursive: true});
  fs.writeFileSync(path.join(root, registryPath), "{");
  assert.throws(() => loadComponentRegistry(root), /catch\.components\.json is not valid JSON/u);
});
