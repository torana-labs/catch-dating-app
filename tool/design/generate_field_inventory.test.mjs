import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";

import {
  buildFieldFacadeInventory,
  buildFromRepo,
  extractCatchFieldFacades,
  extractCatchSectionContract,
  extractCatchSectionVariants,
  facadeUseWhen,
} from "./generate_field_inventory.mjs";
import {loadComponentRegistry} from "./lib/component_registry.mjs";

const source = fs.readFileSync("packages/catch_ui/lib/src/components/catch_field.dart", "utf8");
const sectionSource = fs.readFileSync(
  "packages/catch_ui/lib/src/components/catch_section.dart",
  "utf8",
);
const statusPath = "packages/catch_ui/lib/src/components/catch_field_status.dart";
const statusSource = fs.readFileSync(statusPath, "utf8");
const {interactionContracts} = loadComponentRegistry();

test("builds the live inventory from the package-owned status enum", () => {
  const inventory = buildFromRepo();
  assert.equal(inventory.summary.facadeCount, 13);
  assert.equal(inventory.summary.saveStateCount, 3);
  assert.equal(inventory.source.catchFieldStatus, statusPath);
  assert.match(inventory.source.catchFieldStatusApiSha256, /^[a-f0-9]{64}$/u);
});

test("rejects package status drift even when the former owner has a matching enum", () => {
  assert.throws(
    () => buildFieldFacadeInventory({
      fieldSource: `${source}\n${statusSource}`,
      sectionSource,
      statusSource: statusSource.replace(/\bsaved\b/u, "synced"),
      interactionContracts,
    }),
    /interactionContracts\.field_row\.saveStates drifted/u,
  );
});

test("does not fall back to a status enum in the former owner", () => {
  assert.throws(
    () => buildFieldFacadeInventory({
      fieldSource: `${source}\n${statusSource}`,
      sectionSource,
      statusSource: "",
      interactionContracts,
    }),
    /Unable to find enum CatchFieldStatus/u,
  );
});

test("extracts every current facade and semantic slot", () => {
  const facades = extractCatchFieldFacades(source);
  assert.deepEqual(
    facades.map((entry) => entry.mode),
    [
      "read",
      "content",
      "nav",
      "action",
      "toggle",
      "input",
      "control",
      "choices",
      "optionCards",
      "stepper",
      "inputActions",
      "add",
      "select",
    ],
  );
  assert.ok(facades.find((entry) => entry.mode === "input").slots.includes("error"));
  assert.ok(facades.find((entry) => entry.mode === "choices").slots.includes("control"));
  assert.ok(facades.find((entry) => entry.mode === "control").slots.includes("control"));
  assert.ok(facades.find((entry) => entry.mode === "select").slots.includes("error"));
  assert.ok(facades.find((entry) => entry.mode === "read").slots.includes("actions"));
  assert.ok(facades.find((entry) => entry.mode === "inputActions").slots.includes("feedback"));
  assert.deepEqual(extractCatchSectionVariants(sectionSource), ["section", "fieldRows"]);
  assert.deepEqual(extractCatchSectionContract(sectionSource).slots, [
    "title",
    "kicker",
    "note",
    "action",
    "empty",
    "children",
    "footer",
  ]);
});

test("known-bad deleted facade changes generated inventory", () => {
  const deleted = source.replace(
    "const CatchField.add(",
    "const CatchField._add(",
  );
  const modes = extractCatchFieldFacades(deleted).map((entry) => entry.mode);
  assert.ok(!modes.includes("add"));
  assert.equal(modes.length, 12);
});

test("known-bad added slot parameter changes generated inventory", () => {
  const changed = source.replace(
    "const CatchField.read({",
    "const CatchField.read({\n    Widget? trailing,",
  );
  const read = extractCatchFieldFacades(changed).find((entry) => entry.mode === "read");
  assert.ok(read.parameters.some((parameter) => parameter.name === "trailing"));
  assert.ok(read.slots.includes("suffix"));
});

test("rejects a facade without owner-reviewed use-when metadata", () => {
  const metadata = {...facadeUseWhen};
  delete metadata.optionCards;
  assert.throws(
    () => extractCatchFieldFacades(source, {useWhen: metadata}),
    /optionCards is missing owner-reviewed use-when metadata/u,
  );
});


test("private named initializing formals retain public parameter and slot names", () => {
  const facades = extractCatchFieldFacades(`
    const CatchField.inputActions({
      required String this.title,
      this._meta,
      this._actions,
      this._child,
    });
  `);
  assert.deepEqual(facades[0].parameters.map(({name}) => name), [
    "title", "meta", "actions", "child",
  ]);
  assert.deepEqual(facades[0].slots, ["title", "support", "feedback", "actions"]);
});

test("the section lists its one shape and any named constructor added beside it", () => {
  const contract = extractCatchSectionContract(`
    const CatchSection({this.title, this.footer, required this.children});
    const CatchSection.boxed({required Widget child});
    const CatchSection._rows({required Widget child});
  `);
  assert.deepEqual(contract.variants, ["section", "boxed"]);
  assert.deepEqual(contract.slots, ["title", "children", "footer"]);
});

test("canonical slots retain their recipe-specific placement without former aliases", () => {
  const facades = extractCatchFieldFacades(`
    const CatchField.input({this.leading, this.trailing, this.actions, this.onValidate});
    const CatchField.control({this.child});
    const CatchField.inputActions({this.meta, this.actions, this.child});
  `);
  assert.deepEqual(facades.map(({slots}) => slots), [
    ["prefix", "suffix", "error", "actions"],
    ["control"],
    ["support", "feedback", "actions"],
  ]);
});
