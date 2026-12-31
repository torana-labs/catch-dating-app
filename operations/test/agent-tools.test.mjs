import assert from "node:assert/strict";
import test from "node:test";
import {loadCommandCatalog} from "../src/command-client/command-catalog.mjs";
import {agentToolsSource, permissionMapSource, writeAgentTools} from "../scripts/generate-agent-tools.mjs";

// The organizer agent door's tool list is generated from the catalog: only
// commands that list the agent surface. Each names an event, or leaves the
// organizer for the door to fill in.

function exported(source, name) {
  const match = source.match(new RegExp(`export const ${name}: [^=]+= (\\[[\\s\\S]*?\\n\\]);`, "u"));
  assert.ok(match, name);
  return JSON.parse(match[1]);
}

test("the agent tool list holds exactly the catalog's agent commands, and never asks for the organizer", async () => {
  const catalog = await loadCommandCatalog();
  const source = await agentToolsSource();
  const tools = exported(source, "AGENT_COMMAND_TOOLS");
  const agentCommands = catalog.commands.filter((command) => command.surfaces.includes("agent"));
  assert.deepEqual(tools.map((tool) => tool.commandId), agentCommands.map((command) => command.commandId));
  for (const tool of tools) {
    const command = catalog.commandsById.get(tool.commandId);
    assert.equal(tool.scope, command.scope);
    assert.equal(tool.effect, command.effect);
    assert.equal(tool.callable, command.callable);
    assert.equal(tool.inputSchema.properties.organizerId, undefined, tool.commandId);
    assert.ok(!tool.inputSchema.required.includes("organizerId"), tool.commandId);
    assert.equal(tool.inputSchema.required.includes("eventId"), tool.target === "event", tool.commandId);
    if (tool.target === "event") {
      assert.match(tool.inputSchema.properties.eventId.description, /organizer this agent is connected to/u);
    }
    assert.equal(tool.inputSchema.additionalProperties, false);
  }
  const plan = tools.find((tool) => tool.commandId === "event.plan");
  assert.equal(plan?.target, "organizer");
  assert.deepEqual(plan?.approval,
    {commandId: "event.approve-plan", callable: "approveEventPlan", effect: "publishes"});
  assert.deepEqual(exported(source, "AGENT_READ_TOOLS").map((tool) => [tool.readId, tool.scope]),
    catalog.reads.filter((read) => read.surfaces.includes("agent")).map((read) => [read.readId, read.scope]));
  assert.deepEqual(exported(source, "AGENT_SCOPES").map((scope) => scope.id), Object.keys(catalog.scopes));
});

test("every agent scope says what a member needs, from the one permissions document", async () => {
  const {scopes} = await loadCommandCatalog();
  const match = (await permissionMapSource()).match(/AGENT_SCOPE_NEEDS: [^=]+= (\{[\s\S]*?\n\});/u);
  assert.deepEqual(Object.keys(JSON.parse(match[1])).sort(), Object.keys(scopes).sort());
});

test("the committed tool list is current", async () => {
  assert.deepEqual(await writeAgentTools({check: true}),
    {ok: true, path: "functions/src/platform/generated/agentCommandTools.ts"});
});
