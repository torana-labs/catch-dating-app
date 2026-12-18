import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {
  PROFILE_COMMON_SCHEMA,
  inlineProfileOptionEnumCopies,
  personFieldOptionErrors,
  profileOptionValueLists,
} from "./lib/profile_option_enums.mjs";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)),
  "../..");
const ref = (name) =>
  ({$ref: `../shared/profile_common.schema.json#/definitions/${name}`});

const profileCommon = {
  definitions: {
    timestamp: {type: "object"},
    gender: {type: "string", enum: ["man", "woman", "nonBinary", "other"]},
    drinkingHabit: {
      type: ["string", "null"],
      enum: ["never", "socially", "often", null],
    },
  },
};

test("value lists cover profile_common enums without null", () => {
  assert.deepEqual(profileOptionValueLists(profileCommon), {
    gender: ["man", "woman", "nonBinary", "other"],
    drinkingHabit: ["never", "socially", "often"],
  });
});

test("inline copies of a profile_common enum are reported, with or without null", () => {
  const schema = {
    properties: {
      gender: {type: ["string", "null"],
        enum: ["other", "man", "woman", "nonBinary", null]},
      interestedInGenders: {type: "array",
        items: {type: "string", enum: ["man", "woman", "nonBinary", "other"]}},
      drinking: {type: "string", enum: ["never", "socially", "often"]},
    },
  };
  assert.deepEqual(
    inlineProfileOptionEnumCopies([["callables/x.schema.json", schema]],
      profileCommon),
    [
      {file: "callables/x.schema.json", pointer: "/properties/gender",
        definition: "gender"},
      {file: "callables/x.schema.json",
        pointer: "/properties/interestedInGenders/items",
        definition: "gender"},
      {file: "callables/x.schema.json", pointer: "/properties/drinking",
        definition: "drinkingHabit"},
    ]
  );
});

test("refs, subsets and the profile_common definitions themselves pass", () => {
  const schema = {
    properties: {
      gender: {anyOf: [ref("gender"), {type: "null"}]},
      interestedInGenders: {type: "array", items: ref("gender")},
      cohort: {type: "string", enum: ["man", "woman"]},
    },
  };
  assert.deepEqual(inlineProfileOptionEnumCopies([
    ["callables/x.schema.json", schema],
    [PROFILE_COMMON_SCHEMA, profileCommon],
  ], profileCommon), []);
});

test("a second copy inside profile_common is still reported", () => {
  const withCopy = structuredClone(profileCommon);
  withCopy.definitions.legacyGender = {
    type: "string", enum: ["man", "woman", "nonBinary", "other"],
  };
  assert.deepEqual(
    inlineProfileOptionEnumCopies([[PROFILE_COMMON_SCHEMA, withCopy]],
      profileCommon).map((copy) => copy.pointer),
    ["/definitions/legacyGender"]
  );
});

const users = {
  properties: {
    gender: ref("gender"),
    interestedInGenders: {type: "array", items: ref("gender")},
    drinking: ref("drinkingHabit"),
    city: {type: "string"},
  },
};
const field = (id, questionKind, options, privateProfilePath = id) =>
  ({id, questionKind, options, privateProfilePath});

test("person fields name the options their profile path already uses", () => {
  assert.deepEqual(personFieldOptionErrors({fields: [
    field("gender", "singleChoice", "gender"),
    field("interestedInGenders", "multiChoice", "gender"),
    field("drinking", "singleChoice", "drinkingHabit"),
    field("city", "shortText", null),
    field("age", "number", null, null),
  ]}, profileCommon, users), []);
});

test("person field options must exist, suit the question and match the profile", () => {
  const errors = personFieldOptionErrors({fields: [
    {id: "missing", questionKind: "shortText", privateProfilePath: null},
    field("gender", "singleChoice", null),
    field("drinking", "singleChoice", "drinkingFrequency"),
    field("city", "shortText", "gender", null),
    field("interestedInGenders", "multiChoice", "drinkingHabit"),
  ]}, profileCommon, users);
  assert.equal(errors.length, 5);
  assert.match(errors[0], /missing: options must be/);
  assert.match(errors[1], /gender: singleChoice fields must name/);
  assert.match(errors[2], /drinkingFrequency is not a profile_common enum/);
  assert.match(errors[3], /city: only singleChoice or multiChoice/);
  assert.match(errors[4],
    /interestedInGenders: options drinkingHabit must match .* \(gender\)/);
});

test("the repository's contracts pass schema validation", () => {
  const result = spawnSync(process.execPath,
    [path.join(repoRoot, "tool/contracts/validate_schema_contracts.mjs")],
    {cwd: repoRoot, encoding: "utf8"});
  assert.equal(result.status, 0, result.stderr);
});
