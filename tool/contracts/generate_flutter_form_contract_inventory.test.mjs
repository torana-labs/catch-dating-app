import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {
  buildFormContractInventory,
  scanCatchFieldCalls,
  scanFormLimits,
  unreferencedFieldBindings,
} from "./generate_flutter_form_contract_inventory.mjs";

test("known-bad missing binding is detected", () => {
  const results = scanCatchFieldCalls({
    source: `
      CatchTextField(
        label: 'Name',
        value: name,
      );
    `,
  });

  assert.equal(results.length, 1);
  assert.equal(results[0].field, undefined);
});

test("what holds no wrong value names no contract", () => {
  const results = scanCatchFieldCalls({source: `
    CatchSettingRow(title: 'Reminders', value: on, onChanged: save);
    CatchChoiceRow(title: 'Everyone', selected: on, onTap: save);
    CatchChoiceTile(title: 'Dinner', selected: on, onTap: save);
    CatchChip.selectable(label: 'Rock', selected: on, onChanged: save);
    CatchSearchField(value: query, onChanged: search);
  `});
  assert.deepEqual(results, []);
});

test("records the name a field gives itself, not one of a field inside it", () => {
  const results = scanCatchFieldCalls({
    source: `
      CatchStepperField(
        title: 'Places',
        field: CreateField.places,
        onChanged: (_) => show(CatchStepperField(
          title: 'Nested',
          field: CreateField.nested,
        )),
      );
    `,
  });

  assert.deepEqual(results.map((entry) => entry.field), ["CreateField.places"]);
});

test("inventory includes bound and unbound product callsites", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-form-contracts-"));
  write(
    root,
    "lib/feature/form.dart",
    `
      final limits = {
        PlanField.places: CatchContractConstraints.places.limits,
        PlanField.ages: CatchContractConstraints.minAge
            .upTo(CatchContractConstraints.maxAge),
      };
      final bound = CatchNumberField(label: 'Places', field: PlanField.places);
      final unbound = CatchTextField(label: 'Name');
      final range = CatchRangeInput(field: PlanField.ages, values: values);
      final missingRange = CatchRangeInput(field: PlanField.hours, values: values);
    `,
  );
  write(
    root,
    "packages/catch_ui/lib/src/components/catch_text_field.dart",
    "final ignored = CatchTextField(label: 'Definition');",
  );

  const inventory = buildFormContractInventory({repoRoot: root});

  assert.equal(inventory.summary.editableCallsites, 4);
  assert.equal(inventory.summary.boundCallsites, 2);
  assert.equal(inventory.summary.unboundCallsites, 2);
});

test("an app-package form field cannot escape the missing-contract inventory", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-form-contracts-apps-"));
  try {
    write(root, "apps/host/lib/today/today_form.dart", "final field = CatchTextField(label: 'Name', value: name);");
    write(root, "apps/consumer/lib/explore/explore_form.dart", "final limits = {F.places: CatchContractConstraints.places.limits}; final field = CatchStepperField(title: 'Places', value: places, field: F.places);");

    const inventory = buildFormContractInventory({repoRoot: root});

    assert.equal(inventory.summary.editableCallsites, 2);
    assert.equal(inventory.summary.boundCallsites, 1);
    assert.equal(inventory.summary.unboundCallsites, 1);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});

function write(root, relative, source) {
  const file = path.join(root, relative);
  fs.mkdirSync(path.dirname(file), {recursive: true});
  fs.writeFileSync(file, source);
}

test("declared field bindings must stay referenced by Dart source", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-field-bindings-"));
  try {
    write(root, "contracts/forms/field_constraint_bindings.json", JSON.stringify({
      lookupPrefixes: ["formProfile.profile."],
      fields: {eventDocument: ["title", "capacity"], formProfile: ["profile.city"]},
    }));
    write(root, "packages/platform/lib/schema_contracts/generated/field_constraints.g.dart", `
      static const eventDocumentTitle = CatchContractFieldConstraints(
        path: 'eventDocument.title',
      );
      static const eventDocumentCapacity = CatchContractFieldConstraints(
        path: 'eventDocument.capacity',
      );
      static const formProfileProfileCity = CatchContractFieldConstraints(
        path: 'formProfile.profile.city',
      );
    `);
    write(root, "lib/feature/title.dart",
      "final contract = CatchContractConstraints\n    .eventDocumentTitle;");
    assert.deepEqual(unreferencedFieldBindings({repoRoot: root}), [
      "eventDocument.capacity",
      "formProfile.profile.city",
    ]);
    write(root, "widgetbook/lib/capacity.dart",
      "CatchContractConstraints.eventDocumentCapacity;");
    assert.deepEqual(unreferencedFieldBindings({repoRoot: root}),
      ["formProfile.profile.city"]);
    write(root, "apps/host/test/profile/city_field_test.dart",
      "CatchContractConstraints.formProfileProfileCity;");
    assert.deepEqual(unreferencedFieldBindings({repoRoot: root}), [],
      "a test in an app package counts as a reference");
    fs.rmSync(path.join(root, "apps/host/test"), {recursive: true});
    assert.deepEqual(unreferencedFieldBindings({repoRoot: root}),
      ["formProfile.profile.city"]);
    write(root, "apps/host/lib/profile/city_field.dart",
      "CatchContractConstraints.formProfileProfileCity;");
    assert.deepEqual(unreferencedFieldBindings({repoRoot: root}), []);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});

test("a field that names itself is bound by its form's limits", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "form-limits-"));
  try {
    const lib = path.join(root, "apps/host/lib");
    fs.mkdirSync(lib, {recursive: true});
    fs.writeFileSync(path.join(lib, "limits.dart"), `
      final limits = {
        CreateField.name: CatchContractConstraints
            .createPayloadName
            .limits,
        CreateField.guess: const CatchFieldLimits(maxLength: 3),
      };
    `);
    fs.writeFileSync(path.join(lib, "form.dart"), `
      CatchTextField(field: CreateField.name, label: 'Name');
      CatchTextField.paragraph(field: CreateField.guess, label: 'Guess');
      CatchMoneyField(label: 'Price');
      CatchNumberField(
        // No contract: a filter over the loaded list, never saved.
        label: 'Distance',
      );
      CatchStepperField(title: 'Places');
    `);
    const {callsites, summary} = buildFormContractInventory({repoRoot: root});
    assert.deepEqual(callsites.map(({symbol, field, limited, contractExemption}) =>
      [symbol, field ?? null, limited ?? null, contractExemption]), [
      ["textField", "CreateField.name", true, null],
      ["textField", "CreateField.guess", false, null],
      ["moneyField", null, null, null],
      ["numberField", null, null, "a filter over the loaded list, never saved."],
      ["stepperField", null, null, null],
    ]);
    assert.deepEqual([summary.boundCallsites, summary.exemptCallsites, summary.unboundCallsites], [1, 1, 3]);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});

test("a form's limits are read from the contract, not from a number", () => {
  assert.deepEqual(scanFormLimits(`
    CreateField.name: CatchContractConstraints.name.limits,
    CreateField.guess: const CatchFieldLimits(maxLength: 3),
  `), ["CreateField.name"]);
});
