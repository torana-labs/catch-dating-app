import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {buildDataMap, domainOf, renderReport, schemaEnums, vocabularyKey} from
  "./build_data_map.mjs";

function write(root, file, content) {
  const full = path.join(root, file);
  fs.mkdirSync(path.dirname(full), {recursive: true});
  fs.writeFileSync(full, typeof content === "string" ? content :
    JSON.stringify(content, null, 2));
}

function fixture() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "data-map-"));
  const status = ["pending", "paid", "refunded"];
  write(root, "contracts/shared/money_common.schema.json", {
    definitions: {paymentStatus: {type: "string", enum: status}}});
  write(root, "contracts/firestore/guest_payments.schema.json", {
    title: "GuestPaymentDocument",
    "x-firestore-collection": "guestPayments",
    "x-document-id-field": "paymentId",
    "x-internal-demo-fields": ["synthetic"],
    properties: {
      eventId: {type: "string"},
      status: {type: "string", enum: status},
      displayName: {type: "string"},
      synthetic: {type: "boolean"},
    }});
  write(root, "contracts/firestore/events.schema.json", {
    title: "EventDocument",
    "x-firestore-collection": "events",
    "x-document-id-field": "eventId",
    properties: {displayName: {type: "string"},
      paymentState: {type: "string", enum: ["pending", "paid", "refunded",
        "failed"]}}});
  write(root, "contracts/callable_responses/get_payment_response.schema.json",
    {properties: {status: {type: "string", enum: ["refunded", "paid",
      "pending", null]}}});
  write(root, "tool/contracts/firestore_contract/collections/guestPayments.json",
    {id: "guestPayments", writerContext: "payments",
      exportedFunctions: ["checkout"]});
  write(root, "functions/src/payments/status.ts",
    "export type S = \"pending\" | \"paid\" | \"refunded\";\n" +
    "const currency = \"INR\";\n");
  write(root, "functions/src/payments/status.test.ts",
    "type S = \"pending\" | \"paid\" | \"refunded\"; const c = \"INR\";\n");
  write(root, "lib/payments/payment_status.dart",
    "enum PaymentStatus { pending, paid('Paid'), refunded; final String? l; " +
    "const PaymentStatus([this.l]); }\n");
  write(root, "website/src/stories/fixtures/money.ts", "const c = \"₹\";\n");
  return root;
}

test("vocabulary keys ignore order, duplicates and null", () => {
  assert.equal(vocabularyKey(["b", "a", null, "a"]), "a|b");
  assert.equal(vocabularyKey(["only"]), null);
});

test("enums are found with their field and whether they are a definition",
  () => {
    const found = schemaEnums({definitions: {s: {enum: ["a", "b"]}},
      properties: {status: {enum: ["a", "b"]}}}, "x.json");
    assert.deepEqual(found.map((f) => [f.kind, f.field]),
      [["definition", "s"], ["inline", "status"]]);
  });

test("the area of a file comes from its own name, not its folder", () => {
  assert.equal(domainOf("contracts/callable_responses/" +
    "get_payment_response.schema.json"), "payments");
  assert.equal(domainOf("organizerContacts"), "organizers");
});

test("copies of one vocabulary are found in contracts and code", () => {
  const map = buildDataMap(fixture());
  const copy = map.findings.duplicateVocabularies
    .find((d) => d.values.join() === "paid,pending,refunded");
  assert.ok(copy, "inline copies of the shared status are reported");
  assert.equal(copy.inlineCopies, 2);
  assert.deepEqual(copy.code.map((c) => c.language).sort(),
    ["dart", "typescript"], "test files are skipped, Dart labels ignored");
  assert.equal(map.findings.overlaps.length, 1,
    "paymentState overlaps the status without being equal");
});

test("collections carry writers, references and no demo fields", () => {
  const map = buildDataMap(fixture());
  const payments = map.collections.find((c) => c.id === "guestPayments");
  assert.deepEqual(payments.writers, ["checkout"]);
  assert.deepEqual(payments.references, ["events"]);
  assert.equal(payments.fields.some((f) => f.name === "synthetic"), false);
  assert.equal(payments.domain, "payments");
});

test("currency literals outside tests and fixtures are listed", () => {
  const map = buildDataMap(fixture());
  assert.deepEqual(map.findings.currencyLiterals.map((c) => c.file),
    ["functions/src/payments/status.ts"]);
  assert.match(renderReport(map), /Currency literals in source \(1 files\)/u);
});
