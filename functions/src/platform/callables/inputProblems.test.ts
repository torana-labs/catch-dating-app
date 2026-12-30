import assert from "node:assert/strict";
import {test} from "node:test";
import Ajv from "ajv";
import {inputProblems} from "./inputProblems";

const problems = (schema: object, input: unknown): string => {
  const validate = new Ajv({allErrors: true, strict: false}).compile(schema);
  validate(input);
  return inputProblems(validate.errors);
};

test("an input's problems name fields, not schema paths", () => {
  const schema = {type: "object", additionalProperties: false,
    required: ["month"], properties: {month: {type: "string"},
      task: {type: "object", required: ["title"], properties: {}}}};
  assert.equal(problems(schema, {task: {}, extra: 1}),
    "month is required; The input has no field extra; " +
    "task.title is required");
  assert.equal(problems(schema, []), "The input must be object");
});

test("a choice of shapes doesn't repeat itself or list its own machinery",
  () => {
    const shape = {type: "object", required: ["held"], properties: {}};
    assert.equal(problems({anyOf: [shape, shape]}, {}), "held is required");
  });

test("only the shape an input is closest to is described", () => {
  const strict = (required: string[], properties: object) => ({type: "object",
    additionalProperties: false, required, properties});
  const list = strict(["rows"],
    {rows: {type: "array"}, note: {type: "string"}});
  const file = strict(["scope", "names"], {scope: {type: "string"}, names: {}});
  assert.equal(problems({anyOf: [file, list]}, {rows: [], note: 1}),
    "note must be string");
  const person = strict(["name", "city"], {name: {}, city: {}});
  assert.equal(problems({anyOf: [{type: "null"}, person]}, {}),
    "name is required; city is required");
  assert.equal(problems({anyOf: [{type: "string"}, {type: "null"}]}, 1),
    "The input must be string");
});
