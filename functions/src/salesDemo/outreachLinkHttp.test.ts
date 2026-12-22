/* eslint-disable max-len */
import {strict as assert} from "node:assert";
import {test} from "node:test";
import {RECORD_FAILED_MESSAGE, recordFailureLog} from "./outreachLinkHttp";

const token = "Ab3dEf6hIj9k";

test("a failed recording logs a fixed message and a listed code only", () => {
  const errors: unknown[] = [
    Object.assign(new Error(`write failed for /go/${token}`), {code: "UNAVAILABLE"}),
    Object.assign(new Error(`link ${"a".repeat(64)}`), {code: `x/${token}`}),
    {code: 14, message: token},
    new Error(token),
    `/go/${token}`,
    null,
  ];
  for (const error of errors) {
    const logged = recordFailureLog(error);
    assert.equal(logged.message, RECORD_FAILED_MESSAGE);
    assert.equal(JSON.stringify(logged).includes(token), false);
    assert.equal(JSON.stringify(logged).includes("aaaa"), false);
  }
  assert.deepEqual(recordFailureLog(errors[0]).code, "unavailable");
  assert.deepEqual(recordFailureLog(errors[1]).code, "unknown");
  assert.equal(recordFailureLog({code: 14}).code, "unavailable");
  assert.equal(recordFailureLog({code: 10}).code, "aborted");
  assert.equal(recordFailureLog({code: 4}).code, "deadline-exceeded");
  assert.equal(recordFailureLog({code: 99}).code, "unknown");
});
