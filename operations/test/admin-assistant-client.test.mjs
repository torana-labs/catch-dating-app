import assert from "node:assert/strict";
import test from "node:test";
import {loadAdminActionCatalog} from "../src/admin/action-catalog.mjs";
import {
  assistantAction,
  isIndeterminateAssistantError,
} from "../src/admin/assistant-client.mjs";
import {runAction} from "../src/admin-cli/main.mjs";

const assistantFlags = {assistantClient: "agent-claude",
  assistantDelegation: "delegation-queue", assistantIdToken: "agent-id-token",
  project: "demo-catch",
  assistantBaseUrl: "https://gateway.example.test/salesAssistant/"};

function gateway(status = 200, result = {items: []}) {
  const calls = [];
  return {calls, fetchImpl: async (url, init) => {
    calls.push({url, headers: init.headers, body: JSON.parse(init.body)});
    return {ok: status < 400, status,
      json: async () => status < 400 ? {schemaVersion: 1, result} :
        {error: "Action is outside delegation."}};
  }};
}

test("assistant calls go to the gateway as the agent, under its delegation",
  async () => {
    const catalog = await loadAdminActionCatalog();
    const {calls, fetchImpl} = gateway(200, {items: [], held: []});
    const receipts = [];
    const result = await runAction({
      catalog,
      actionId: "sales.outreach.next",
      flags: {...assistantFlags, json: JSON.stringify({requestId:
        "req-next-0001", limit: 5}), apply: true,
      confirm: "sales.outreach.next"},
      repoRoot: process.cwd(),
      dependencies: {fetchImpl,
        receiptStore: {put: async (receipt) => {
          receipts.push(receipt); return "/fixture/receipt.json";
        }}},
    });
    assert.equal(calls.length, 1, "no Admin execution log call");
    assert.equal(calls[0].url,
      "https://gateway.example.test/salesAssistant/v1/actions/outreach.next");
    assert.equal(calls[0].headers.authorization, "Bearer agent-id-token");
    assert.equal(calls[0].headers["x-assistant-client-id"], "agent-claude");
    assert.equal(calls[0].headers["x-assistant-delegation-id"],
      "delegation-queue");
    assert.deepEqual(calls[0].body, {requestId: "req-next-0001", limit: 5});
    assert.deepEqual(result.response, {items: [], held: []});
    assert.equal(result.remotelyVisible, false);
    assert.equal(receipts.at(-1).status, "succeeded");
  });

test("assistant mode needs both names and a Sales action", async () => {
  const catalog = await loadAdminActionCatalog();
  await assert.rejects(runAction({catalog, actionId: "sales.outreach.status",
    flags: {assistantClient: "agent-claude"}, repoRoot: process.cwd()}),
  {code: "ADMIN_CLI_ASSISTANT_INCOMPLETE"});
  assert.throws(() => assistantAction("events.update"),
    {code: "ASSISTANT_ACTION_UNSUPPORTED"});
  const dryRun = await runAction({catalog, actionId: "sales.outreach.status",
    flags: {...assistantFlags, dryRun: true}, repoRoot: process.cwd()});
  assert.equal(dryRun.wouldInvoke, "salesAssistant /v1/actions/outreach.status");
});

test("a gateway refusal fails the call; an outage may have run it",
  async () => {
    const catalog = await loadAdminActionCatalog();
    const {fetchImpl} = gateway(403);
    await assert.rejects(runAction({catalog,
      actionId: "sales.outreach.status", flags: assistantFlags,
      repoRoot: process.cwd(), dependencies: {fetchImpl,
        receiptStore: {put: async () => "/fixture/receipt.json"}}}),
    (error) => {
      assert.equal(error.code, "ASSISTANT_GATEWAY_403");
      assert.equal(error.message, "Action is outside delegation.");
      assert.equal(error.details.actionCompleted, false);
      return true;
    });
    assert.equal(isIndeterminateAssistantError({code:
      "ASSISTANT_GATEWAY_503"}), true);
    assert.equal(isIndeterminateAssistantError({code:
      "ASSISTANT_GATEWAY_UNREACHABLE"}), true);
    assert.equal(isIndeterminateAssistantError({code:
      "ASSISTANT_GATEWAY_409"}), false);
  });
