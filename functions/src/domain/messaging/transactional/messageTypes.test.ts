import assert from "node:assert/strict";
import test from "node:test";
import {messageRules, usesChannel} from
  "../../../platform/messaging/messageTypes";
import {messageTypes} from "./messageTypes";
import type {MessageType} from "./model";

const kinds = Object.keys(messageTypes) as MessageType[];

test("every message we write out here has its row in the one list", () => {
  for (const kind of kinds) {
    assert.equal(messageTypes[kind].type, kind);
    assert.ok(messageRules[kind], `${kind} has no row`);
    const listed = messageRules[kind].legs.flat();
    for (const lane of messageTypes[kind].lanes) {
      assert.ok(listed.includes(lane), `${kind} does not list ${lane}`);
    }
  }
});

test("every channel that is on has its wording here", () => {
  for (const kind of kinds) {
    for (const channel of messageRules[kind].legs.flat()) {
      // A notification's words go with the call that sends it (sendMessage).
      if (channel === "app" || !usesChannel(kind, channel)) continue;
      assert.ok((messageTypes[kind].lanes as readonly string[])
        .includes(channel), `${kind} can't say anything by ${channel}`);
    }
  }
});

test("our WhatsApp receipts, requests and reminders stay switched off", () => {
  for (const kind of kinds) assert.equal(usesChannel(kind, "whatsapp"), false);
});
