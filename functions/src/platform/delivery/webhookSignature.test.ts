import assert from "node:assert/strict";
import {createHmac} from "node:crypto";
import test from "node:test";
import {equalSecret, verifyCatchWebhookSignature} from "./webhookSignature";

const secret = "sample-app-secret";
const body = Buffer.from("{\"object\":\"page\"}");
const sign = (raw: Buffer, key: string) =>
  `sha256=${createHmac("sha256", key).update(raw).digest("hex")}`;

test("a secret matches only itself", () => {
  assert.equal(equalSecret("abcd", "abcd"), true);
  // The same length must not be enough.
  assert.equal(equalSecret("abce", "abcd"), false);
  assert.equal(equalSecret("abc", "abcd"), false);
  assert.equal(equalSecret(undefined, "abcd"), false);
  assert.equal(equalSecret("", ""), false);
});

test("a webhook is accepted only when signed for this body and app", () => {
  const check = (signature: string | undefined, raw = body) =>
    verifyCatchWebhookSignature(raw, signature, secret);
  assert.equal(check(sign(body, secret)), true);
  assert.equal(check(sign(body, "another-app-secret")), false);
  assert.equal(check(sign(body, secret), Buffer.from("{}")), false);
  assert.equal(check(undefined), false);
  assert.equal(check("sha256=short"), false);
  assert.equal(verifyCatchWebhookSignature(body, sign(body, ""), ""), false);
});
