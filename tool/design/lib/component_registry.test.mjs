import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {
  componentFile,
  componentsDir,
  hasComponentRegistry,
  listRegistryFiles,
  loadComponentRecords,
  loadComponentRegistry,
  memberFile,
  membersDir,
  registryFiles,
  registryInputs,
  registryPath,
  splitInlineComponents,
  writeComponentRegistry,
} from "./component_registry.mjs";

function tempRoot(t) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-component-registry-"));
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  return root;
}

const write = (root, relative, value) => {
  const file = path.join(root, relative);
  fs.mkdirSync(path.dirname(file), {recursive: true});
  fs.writeFileSync(file, typeof value === "string" ? value : `${JSON.stringify(value, null, 2)}\n`);
};

const probe = () => ({
  version: 4,
  components: [
    {id: "catch.alpha", name: "CatchAlpha", contract: {props: [], members: [], accessibility: ["label"]}},
    {
      id: "catch.beta",
      name: "CatchBeta",
      contract: {
        props: ["label"],
        members: [{id: "catch.beta.one", symbol: "CatchBetaOne"}, {id: "catch.beta.two", symbol: "CatchBetaTwo"}],
        accessibility: ["button"],
      },
    },
  ],
});

test("the repository's registry assembles with its header and components", () => {
  const registry = loadComponentRegistry();
  for (const key of ["$schema", "version", "sourceOfTruth", "interactionContracts", "roleNounRedirects", "components"]) {
    assert.ok(key in registry, key);
  }
  assert.ok(registry.components.length > 0);
  assert.equal(new Set(registry.components.map((component) => component.id)).size, registry.components.length);
  assert.deepEqual(loadComponentRecords(), registry.components);
  assert.deepEqual(registryInputs, [registryPath, componentsDir, membersDir]);
});

test("the repository's files are exactly what its registry writes", () => {
  const files = registryFiles(loadComponentRegistry());
  assert.deepEqual([...files.keys()].sort(), [...listRegistryFiles()].sort());
  for (const [relative, text] of files) {
    assert.equal(fs.readFileSync(relative, "utf8"), text, relative);
  }
});

test("a written registry reads back unchanged, members in their own place", (t) => {
  const root = tempRoot(t);
  assert.equal(hasComponentRegistry(root), false);
  const registry = probe();
  writeComponentRegistry(root, registry);
  assert.equal(hasComponentRegistry(root), true);
  assert.deepEqual(loadComponentRegistry(root), registry);
  assert.deepEqual(Object.keys(loadComponentRecords(root)[1].contract), ["props", "members", "accessibility"]);
  const stored = JSON.parse(fs.readFileSync(path.join(root, componentFile("catch.beta")), "utf8"));
  assert.deepEqual(stored.contract.members, []);
  assert.deepEqual(listRegistryFiles(root), [
    registryPath,
    componentFile("catch.alpha"),
    componentFile("catch.beta"),
    memberFile("catch.beta", "catch.beta.one"),
    memberFile("catch.beta", "catch.beta.two"),
  ]);
  writeComponentRegistry(root, {version: 4});
  assert.deepEqual(loadComponentRecords(root), []);
});

test("components and members assemble in file-name order", (t) => {
  const root = tempRoot(t);
  writeComponentRegistry(root, probe());
  write(root, componentFile("catch.aardvark"), {id: "catch.aardvark"});
  write(root, memberFile("catch.beta", "catch.beta.a_first"), {id: "catch.beta.a_first"});
  const registry = loadComponentRegistry(root);
  assert.deepEqual(registry.components.map((component) => component.id), ["catch.aardvark", "catch.alpha", "catch.beta"]);
  assert.deepEqual(registry.components[2].contract.members.map((member) => member.id),
    ["catch.beta.a_first", "catch.beta.one", "catch.beta.two"]);
});

test("a first member needs no edit to its component's file", (t) => {
  const root = tempRoot(t);
  writeComponentRegistry(root, {version: 4, components: [{id: "catch.gamma", contract: {props: []}}]});
  write(root, memberFile("catch.gamma", "catch.gamma.one"), {id: "catch.gamma.one"});
  assert.deepEqual(loadComponentRecords(root)[0].contract, {props: [], members: [{id: "catch.gamma.one"}]});
});

test("a file that does not match its record names the file and the fix", (t) => {
  const root = tempRoot(t);
  const fails = (pattern) => assert.throws(() => loadComponentRegistry(root), pattern);
  assert.throws(() => loadComponentRegistry(root), /catch\.components\.json: /u);
  write(root, registryPath, "{");
  fails(/catch\.components\.json: /u);

  writeComponentRegistry(root, probe());
  write(root, componentFile("catch.misnamed"), {id: "catch.other"});
  fails(/catch\/catch\.misnamed\.json: name the file catch\.other\.json/u);
  fs.rmSync(path.join(root, componentFile("catch.misnamed")));

  write(root, memberFile("catch.beta", "catch.beta.three"), {id: "catch.beta.four"});
  fails(/catch\.beta\.three\.json: name the file after the member's id, catch\.beta\.four\.json/u);
  fs.rmSync(path.join(root, memberFile("catch.beta", "catch.beta.three")));

  write(root, memberFile("catch.beta", "catch.alpha.stray"), {id: "catch.alpha.stray"});
  fails(/the member catch\.alpha\.stray belongs under catch\.beta/u);
  fs.rmSync(path.join(root, memberFile("catch.beta", "catch.alpha.stray")));
  fs.writeFileSync(path.join(root, membersDir, "notes.json"), "{}\n");
  fails(/design\/components\/members\/notes\.json is a file; design\/components\/members\/ holds one folder per component/u);
  fs.rmSync(path.join(root, membersDir, "notes.json"));

  write(root, memberFile("catch.gone", "catch.gone.one"), {id: "catch.gone.one"});
  fails(/members\/catch\.gone\/ holds members of catch\.gone, which has no design\/components\/catch\/catch\.gone\.json/u);
  fs.rmSync(path.join(root, membersDir, "catch.gone"), {recursive: true});

  write(root, componentFile("catch.alpha"), {id: "catch.alpha", contract: {members: [{id: "catch.alpha.inline"}]}});
  fails(/catch\.alpha\.json: contract\.members stays \[\]/u);
  writeComponentRegistry(root, probe());

  write(root, registryPath, {version: 4, components: []});
  fails(/components lives in design\/components\/catch\/, one file per entry/u);
});

test("--split moves inline records out, keeps identical files and refuses different ones", (t) => {
  const root = tempRoot(t);
  const registry = probe();
  write(root, registryPath, registry);
  assert.deepEqual(splitInlineComponents(root), [
    componentFile("catch.alpha"),
    componentFile("catch.beta"),
    memberFile("catch.beta", "catch.beta.one"),
    memberFile("catch.beta", "catch.beta.two"),
  ]);
  assert.deepEqual(loadComponentRegistry(root), registry);
  assert.deepEqual(splitInlineComponents(root), []);

  // A merge brings an inline copy back: the same record is absorbed, a changed
  // one is refused and nothing is written.
  write(root, registryPath, {version: 4, components: [registry.components[0]]});
  assert.deepEqual(splitInlineComponents(root), []);
  assert.deepEqual(loadComponentRegistry(root), registry);
  const changed = {...registry.components[0], name: "CatchAlphaRenamed"};
  write(root, registryPath, {version: 4, components: [changed]});
  assert.throws(() => splitInlineComponents(root), /merge each by hand:\n {2}design\/components\/catch\/catch\.alpha\.json/u);
  assert.equal(JSON.parse(fs.readFileSync(path.join(root, componentFile("catch.alpha")), "utf8")).name, "CatchAlpha");
});
