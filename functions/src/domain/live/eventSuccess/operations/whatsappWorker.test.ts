import assert from "node:assert/strict";
import test from "node:test";
import {operationContentHash} from "../../../../platform/operations/durableActions";
import {whatsappTemplateSnapshot} from "./whatsappTemplate";
import {harness, worker} from "./whatsappTestHarness";

test("a template without quick-reply buttons is sent and accepted",
  async () => {
    const h = await harness();
    const template = {...(await h.read(h.templatePath)),
      buttonKinds: [], buttonLabels: [], buttonUrls: []};
    await h.write(h.templatePath, template);
    const policy = structuredClone(h.expected.policy);
    policy.templates[0].quickReplies = [];
    policy.templates[0].templateHash = operationContentHash(
      whatsappTemplateSnapshot(template));
    await h.write(h.policyPath, policy);
    const bodies: Array<{template: {components?: unknown[]}}> = [];
    const service = worker(h, async (_, init) => {
      bodies.push(JSON.parse(init!.body as string));
      return Response.json({messages: [{id: "wamid.plain"}]});
    });
    const result = await service.dispatch(h.messageId, h.link.linkId);
    assert.deepEqual(result, {kind: "submitted",
      outcome: {kind: "accepted", providerMessageId: "wamid.plain"}});
    assert.equal(bodies.length, 1);
    const components = bodies[0].template.components ?? [];
    assert.equal(components.some((c) =>
      (c as {type?: string}).type === "button"), false);
    assert.equal((await h.outbox.get(h.messageId))!.attempts[0].state.kind,
      "accepted");
  });

test("a stopped channel sends nothing and reserves no attempt", async () => {
  const h = await harness();
  await h.write("messagingStops/platform", {channels: ["whatsapp"]});
  let calls = 0;
  await worker(h, async () => {
    calls++;
    return Response.json({messages: [{id: "wamid.held"}]});
  }).dispatch(h.messageId, h.link.linkId);
  assert.equal(calls, 0);
  assert.equal((await h.outbox.get(h.messageId))!.attempts.some((attempt) =>
    ["accepted", "unknown"].includes(attempt.state.kind)), false);
});
