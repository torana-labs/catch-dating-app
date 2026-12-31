import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import test from "node:test";
import Ajv from "ajv";
import {sampleApplication} from "./sampleApplicant";
import type {SetupPlan} from "./setupPlan";

const question = (label: string, kind = "shortText",
  options: string[] = []) => ({label, helpText: "", kind, required: true,
  options});
const imported = (questions: ReturnType<typeof question>[]): SetupPlan => ({
  mode: "imported", requirements: [], parserVersion: 1,
  materializerVersion: 1, form: {title: "Example sign-up", description: "",
    conditional: false, sections: [{title: "", questions}]}});

function valid(application: unknown): boolean {
  const schema = JSON.parse(readFileSync(resolve(__dirname,
    "../../../../../contracts/firestore/sales_demo_sessions.schema.json"),
  "utf8"));
  return new Ajv({strict: false}).compile(
    schema.properties.application)(application) === true;
}

test("the made-up applicant answers the host's own questions", () => {
  const application = sampleApplication(imported([
    question("Your name"),
    question("Phone", "phone"),
    question("Gender", "singleChoice", ["Woman", "Man"]),
    question("Your level", "singleChoice", ["New", "Regular"]),
    question("I accept the terms", "acknowledgement", ["Yes"]),
    question("Why do you want to join?", "longText"),
    question("Pick a table", "singleChoice", ["Window", "Bar"]),
    question("Pick a snack", "singleChoice", ["Peanuts", "Chips"]),
  ]));
  assert.equal(application.request, "Example sign-up");
  assert.deepEqual(application.answers?.map((item) => item.question),
    ["Your level", "Why do you want to join?", "Pick a table"]);
  assert.equal(application.answers?.[0].answer, "New");
  assert.ok(valid(application));
});

test("a form with too little to answer gets the standard questions", () => {
  const plain = sampleApplication(undefined);
  assert.equal(plain.answers?.length, 3);
  assert.ok(valid(plain));
  assert.deepEqual(sampleApplication(imported([question("Your name"),
    question("Your level", "singleChoice", ["New"])])), plain);
});
