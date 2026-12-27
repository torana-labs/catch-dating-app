import assert from "node:assert/strict";
import test from "node:test";
import {conversationPushTokens} from "./conversationPushTargets";

const installations = [
  {appRole: "consumer", token: "consumer-a"},
  {appRole: "consumer", token: "consumer-b"},
  {appRole: "consumer", token: "consumer-a"},
  {appRole: "host", token: "host-a"},
  {appRole: "host", token: ""},
  {appRole: "unknown", token: "invalid"},
];

test("Consumer uses unique Consumer installations only", () => {
  assert.deepEqual(conversationPushTokens(installations, "consumer"),
    ["consumer-a", "consumer-b"]);
  assert.deepEqual(conversationPushTokens([], "consumer"), []);
});

test("Host uses Host installations only", () => {
  assert.deepEqual(conversationPushTokens(installations, "host"), ["host-a"]);
  assert.deepEqual(conversationPushTokens([], "host"), []);
});
