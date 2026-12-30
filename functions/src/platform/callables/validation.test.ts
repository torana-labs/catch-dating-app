import assert from "node:assert/strict";
import test from "node:test";
import Ajv from "ajv";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {docIfAny, requireDoc, validateCallableWithAjv} from "./validation";

test("validateCallableWithAjv names root additional properties", () => {
  const validator = new Ajv({allErrors: true}).compile({
    type: "object",
    additionalProperties: false,
    required: ["organizerId"],
    properties: {
      organizerId: {type: "string"},
    },
  });

  assert.throws(
    () => validateCallableWithAjv(
      {data: {organizerId: "club-1", eventSuccessDefaults: {enabled: true}}} as
        CallableRequest<unknown>,
      validator
    ),
    (error) => {
      assert(error instanceof HttpsError);
      assert.equal(error.code, "invalid-argument");
      assert.match(error.message, /eventSuccessDefaults/);
      assert.doesNotMatch(error.message, /^:/);
      return true;
    }
  );
});

test("a missing record is an answer in plain words, not a fault", () => {
  const snap = {data: () => undefined, ref: {path: "events/gone"}} as unknown as
    FirebaseFirestore.DocumentSnapshot;
  assert.throws(() => requireDoc(snap, "EventDocument"), (error) => {
    assert(error instanceof HttpsError);
    assert.equal(error.code, "not-found");
    assert.doesNotMatch(error.message, /EventDocument|events\//u);
    return true;
  });
});

test("docIfAny answers undefined for a record that isn't there", () => {
  const event = {organizerId: "organizer-1"};
  assert.equal(docIfAny({data: () => event}), event);
  assert.equal(docIfAny({data: () => undefined}), undefined);
  assert.equal(docIfAny(null), undefined);
  assert.equal(docIfAny(undefined), undefined);
});
