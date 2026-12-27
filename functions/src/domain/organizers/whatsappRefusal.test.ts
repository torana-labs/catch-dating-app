import assert from "node:assert/strict";
import test from "node:test";
import {HttpsError} from "firebase-functions/v2/https";
import {MetaProviderError} from
  "../../platform/delivery/organizerWhatsappProvider";
import {whatsappRefusal} from "./whatsappRefusal";

const told = (error: unknown) => {
  const answer = whatsappRefusal(error, "Connect again.") as HttpsError;
  return [answer.code, answer.message];
};

test("a refusal by WhatsApp is told in the caller's words", () => {
  assert.deepEqual(told(new MetaProviderError("Meta said no", 100, 400)),
    ["failed-precondition", "Connect again."]);
  assert.deepEqual(told(new MetaProviderError("Bad number", null, null,
    "requestNotSent")), ["failed-precondition", "Connect again."]);
});

test("no answer from WhatsApp asks to try again", () => {
  for (const status of [null, 503]) {
    assert.equal(told(new MetaProviderError("?", null, status))[0],
      "unavailable");
  }
});

test("a fault of ours stays a fault", () => {
  const fault = new TypeError("x is undefined");
  assert.equal(whatsappRefusal(fault, "Connect again."), fault);
});
