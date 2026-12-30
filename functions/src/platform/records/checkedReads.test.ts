import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import type {ValidateFunction} from "ajv";
import {lazyValidator} from "../generated/schemaValidationRuntime";
import {readBefore, readCopy, readListed, readRecord, readRecordIfAny, readRecordParts,
  readRecords, readUncheckedRecord, unlessBroken} from "./checkedReads";

interface Bill {amount: number; status: "due" | "paid"; lines?: object[]}
const validateBill = () => lazyValidator<Bill>({
  type: "object", additionalProperties: false,
  required: ["amount", "status"],
  properties: {
    amount: {type: "integer"}, status: {enum: ["due", "paid"]},
    lines: {type: "array", items: {oneOf: [
      {type: "object", additionalProperties: false, required: ["fee"],
        properties: {fee: {type: "integer"}}},
      {type: "object", additionalProperties: false, required: ["credit"],
        properties: {credit: {type: "integer"}}},
    ]}},
  },
});
const snap = (data?: unknown) => ({ref: {path: "bills/one"},
  data: () => data}) as unknown as FirebaseFirestore.DocumentSnapshot;
const good = {amount: 5, status: "due"};

/** What the run logged; the logger writes warnings and errors to stderr. */
function logged(run: () => void): string {
  const lines: string[] = [];
  const write = process.stderr.write;
  process.stderr.write = (line: unknown) => lines.push(String(line)) > 0;
  try {
    run();
  } finally {
    process.stderr.write = write;
  }
  return lines.join("");
}

test("a record that fits its contract is read as it is stored", () => {
  assert.equal(readRecord(snap(good), validateBill()), good);
});

test("a missing record is not found, or undefined where it may be", () => {
  assert.throws(() => readRecord(snap(), validateBill()), {code: "not-found"});
  assert.equal(readRecordIfAny(snap(), validateBill()), undefined);
  assert.equal(readRecordIfAny(undefined, validateBill()), undefined);
});

test("a broken record is refused, and never reads as missing", () => {
  for (const bad of [{amount: 5}, {...good, amount: "5"},
    {...good, status: "lost"}, {}]) {
    for (const read of [readRecord, readRecordIfAny]) {
      assert.throws(() => read(snap(bad), validateBill()),
        {code: "failed-precondition"});
    }
  }
});

test("the log names the record and its fields, not what they hold", () => {
  const log = logged(() => assert.throws(() => readRecord(
    snap({amount: "secret-value"}), validateBill())));
  assert.match(log, /bills\/one/u);
  assert.match(log, /amount: type/u);
  assert.match(log, /status: required/u);
  assert.doesNotMatch(log, /secret-value/u);
});

test("a field a newer release added is allowed, at any depth", () => {
  const newer = {...good, note: "new", lines: [{fee: 1, tax: 2},
    {credit: 1, fee: 2}]};
  assert.equal(readRecord(snap(newer), validateBill()), newer);
  assert.throws(() => readRecord(snap({...newer, lines: [{tax: 2}]}),
    validateBill()), {code: "failed-precondition"});
});

test("a list leaves out a broken record and keeps the rest", () => {
  const log = logged(() => {
    const read = readRecords([snap(good), snap({}), snap(good)],
      validateBill());
    assert.deepEqual(read.map(({data}) => data), [good, good]);
  });
  assert.match(log, /bills\/one/u);
});

test("a broken copy reads as absent, so it is written anew", () => {
  logged(() => assert.equal(readCopy(snap({}), validateBill()), null));
  assert.equal(readCopy(null, validateBill()), null);
  assert.equal(readCopy(snap(good), validateBill()), good);
});

test("a broken record in a list is null for its own line only", () => {
  const log = logged(() =>
    assert.equal(readListed(snap({amount: 1}), validateBill()), null));
  assert.match(log, /status: required/u);
  assert.equal(readListed(snap(good), validateBill()), good);
  assert.equal(readListed(snap(), validateBill()), null);
});

test("a job goes on past a broken record, and past nothing else",
  async () => {
    const write = process.stderr.write;
    process.stderr.write = () => true;
    try {
      assert.equal(await unlessBroken(async () =>
        readRecord(snap({}), validateBill())), null);
    } finally {
      process.stderr.write = write;
    }
    assert.equal(await unlessBroken(async () => 7), 7);
    await assert.rejects(unlessBroken(async () => {
      throw new Error("offline");
    }), /offline/u);
  });

test("chosen fields are checked without the ones left out", () => {
  const validate = lazyValidator<Bill>({
    type: "object", additionalProperties: false,
    required: ["amount", "status"], minProperties: 2,
    properties: {
      amount: {type: "integer"}, status: {enum: ["due", "paid"]},
      // A field that is called what a schema keyword is called.
      required: {type: "boolean"},
      lines: {type: "array", items: {type: "object", required: ["fee"],
        properties: {fee: {type: "integer"}}}},
    },
    if: {properties: {status: {const: "due"}}}, then: {required: ["lines"]},
  });
  const rows = [snap({status: "due"}), snap({lines: [{}]}), snap({}),
    snap({status: "lost"}), snap({lines: [{fee: "1"}]}),
    snap({required: "yes"})];
  logged(() => assert.deepEqual(
    readRecordParts(rows, validate).map(({data}) => data),
    [{status: "due"}, {lines: [{}]}, {}]));
});

test("what a record was is handed over broken, so a repair is no new one",
  () => {
    const log = logged(() => assert.deepEqual(
      readBefore(snap({status: "due"}), validateBill()), {status: "due"}));
    assert.match(log, /amount: required/u);
    assert.equal(readBefore(snap(), validateBill()), undefined);
    assert.equal(readBefore(undefined, validateBill()), undefined);
  });

test("the unchecked read still hands over a broken record", () => {
  assert.deepEqual(readUncheckedRecord<Bill>(snap({amount: 5})), {amount: 5});
  assert.equal(readUncheckedRecord<Bill>(snap()), undefined);
});

test("every generated record validator can allow unknown fields", async () => {
  const dir = path.join(__dirname, "../generated/validators");
  const files = fs.readdirSync(dir)
    .filter((file) => file.endsWith("Document.js"));
  assert.ok(files.length > 100);
  for (const file of files) {
    const [validate] = Object.values(await import(path.join(dir, file)))
      .filter((value) => typeof value === "function") as ValidateFunction[];
    logged(() => assert.throws(() => readRecord(snap({}), validate),
      {code: "failed-precondition"}, file));
  }
});
