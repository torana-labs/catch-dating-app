import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {
  scanHostEventFieldContracts,
  scanHostEventFieldSource,
} from "./check_host_event_field_contracts.mjs";

test("flags initially open event create fields", () => {
  const findings = scanHostEventFieldSource({
    relativePath:
      "apps/host/lib/events/event_edit_body.dart",
    source: "CatchField<String>.control(disclosureMode: CatchFieldMode.localExpanded)",
  });

  assert.equal(findings.length, 1);
  assert.equal(findings[0].rule, "HOST-EVENT-FIELD-002");
});

test("typed disclosure modes distinguish an expanded seed from interaction-owned state", () => {
  const scan = (source) => scanHostEventFieldSource({
    relativePath: "apps/host/lib/events/event_edit_body.dart",
    source,
  });
  assert.equal(scan("CatchField.control(disclosureMode: CatchFieldMode.controlledExpanded)").length, 1);
  assert.equal(scan("CatchField.control(disclosureMode: CatchFieldMode.localCollapsed)").length, 0);
  assert.equal(scan("CatchField.control(disclosureMode: accordion.isExpanded(id) ? CatchFieldMode.controlledExpanded : CatchFieldMode.controlledCollapsed)").length, 0);
});

test("flags event accordions seeded with an expanded field", () => {
  const findings = scanHostEventFieldSource({
    relativePath: "apps/host/lib/create/edit_event_screen.dart",
    source: "final accordion = CatchAccordionController(initialExpanded: 'pace');",
  });

  assert.equal(findings.length, 1);
  assert.equal(findings[0].rule, "HOST-EVENT-FIELD-002");
});

test("repository scan covers the Host app", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-host-fields-"));
  const sourcePath = path.join(
    root,
    "apps/host/lib/events/event_edit_body.dart",
  );
  fs.mkdirSync(path.dirname(sourcePath), {recursive: true});
  fs.writeFileSync(
    sourcePath,
    "CatchField.control(disclosureMode: CatchFieldMode.localCollapsed)",
  );

  const result = scanHostEventFieldContracts({root});

  assert.equal(result.filesScanned, 1);
  assert.equal(result.findings.length, 0);
});
