import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {documentIdLists, handWrittenTimes, scanDocumentIdLists} from "./check_document_id_lists.mjs";

test("a list by document id is found, on one line or several", () => {
  assert.deepEqual(documentIdLists("rows.where(FieldPath.documentId, whereIn: ids);"), [1]);
  assert.deepEqual(documentIdLists("rows\n    .where(\n      FieldPath.documentId,\n      whereIn: ids,\n    )"), [3]);
});

test("ordering by id, a list by another field and a comment are fine", () => {
  assert.deepEqual(documentIdLists([
    "rows.orderBy(FieldPath.documentId);",
    "rows.where('eventId', whereIn: ids);",
    "/// Never use (`FieldPath.documentId, whereIn:`).",
  ].join("\n")), []);
});

test("app code is read and generated code is not", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "document-id-lists-"));
  try {
    fs.mkdirSync(path.join(root, "apps/host/lib/people"), {recursive: true});
    fs.mkdirSync(path.join(root, "tool/architecture"), {recursive: true});
    fs.writeFileSync(path.join(root, "tool/architecture/context_map.json"),
      JSON.stringify({roots: {pages: "packages/catch_pages/lib/"}, contexts: []}));
    const line = "rows.where(FieldPath.documentId, whereIn: ids);\n";
    fs.writeFileSync(path.join(root, "apps/host/lib/people/reads.dart"), line);
    fs.writeFileSync(path.join(root, "apps/host/lib/people/reads.g.dart"), line);
    assert.deepEqual(scanDocumentIdLists(root), ["apps/host/lib/people/reads.dart:1"]);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});

test("a time spelled out by hand is found", () => {
  assert.deepEqual(handWrittenTimes("return {'_seconds': at ~/ 1000};\nfinal s = map['seconds'];"), [1, 2]);
  assert.deepEqual(handWrittenTimes("// {'_seconds': 1}\nDuration(seconds: 1);\nText('seconds');"), []);
});
