import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";
import {adminAgentFindings, adminAgentTools} from
  "../../packages/command-client/src/admin-agent-tools.mjs";
import {loadAdminActionCatalog} from "../src/admin/action-catalog.mjs";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)),
  "../..");
const permissions = JSON.parse(fs.readFileSync(path.join(repoRoot,
  "contracts/admin/agent_permissions.json"), "utf8"));
const catalog = await loadAdminActionCatalog({repoRoot});
const contexts = new Set(catalog.actions.map((action) => action.context));

/** The findings after one action's agent rule is changed. */
function findingsWith(actionId, agent) {
  const changed = {...catalog, actions: catalog.actions.map((action) =>
    action.actionId === actionId ? {...action, agent} : action)};
  return adminAgentFindings({catalog: changed, permissions, repoRoot, contexts})
    .filter((finding) => finding.actionId?.startsWith(actionId))
    .map((finding) => finding.id);
}

test("every Admin action says what an agent may do with it", () => {
  assert.deepEqual(adminAgentFindings({catalog, permissions, repoRoot,
    contexts}), []);
});

test("an action without a rule, a reason or a known permission is reported",
  () => {
    assert.deepEqual(findingsWith("organizers.get", undefined),
      ["agent-rule-missing"]);
    assert.deepEqual(findingsWith("safety.decide", {rule: "people"}),
      ["agent-why-missing"]);
    assert.deepEqual(findingsWith("organizers.get",
      {rule: "look", permission: "records.everything"}),
    ["agent-permission-unknown"]);
  });

test("a change can't pass as a look, or a read as anything else", () => {
  assert.deepEqual(findingsWith("organizers.update",
    {rule: "look", permission: "records.read"}), ["agent-look-changes"]);
  assert.deepEqual(findingsWith("organizers.get",
    {rule: "do", permission: "records.read"}), ["agent-read-rule"]);
});

test("an ask says how a changed record is noticed", () => {
  const agent = catalog.actions.find((action) =>
    action.actionId === "organizers.update").agent;
  assert.deepEqual(findingsWith("organizers.update",
    {...agent, before: undefined}), ["agent-before-missing"]);
  assert.deepEqual(findingsWith("organizers.update",
    {...agent, before: "revision"}), ["agent-before-revision-missing"]);
  assert.deepEqual(findingsWith("organizers.update",
    {...agent, before: {action: "organizers.set-index-status"}}),
  ["agent-before-unknown"]);
});

test("a bundled action needs a rule for each of its operations", () => {
  const action = catalog.actions.find((entry) => entry.agent?.operations);
  const [first, ...rest] = Object.entries(action.agent.operations);
  assert.ok(first);
  assert.ok(findingsWith(action.actionId, {...action.agent,
    operations: Object.fromEntries(rest)})
    .includes("agent-operations-drift"));
});

test("tool names are unique, short and safe for every client", () => {
  const names = adminAgentTools({catalog, permissions, repoRoot})
    .map((tool) => tool.name);
  assert.equal(new Set(names).size, names.length);
  for (const name of names) assert.match(name, /^[a-z][a-z0-9_]{2,63}$/u);
});

test("a field an agent needs takes a value, never null or blank", () => {
  const tools = adminAgentTools({catalog, permissions, repoRoot});
  const byName = new Map(tools.map((tool) => [tool.name, tool.inputSchema]));
  for (const name of ["events_update", "organizers_update"]) {
    const {properties, required} = byName.get(name);
    assert.ok(required.includes("reviewNote"), name);
    assert.deepEqual([properties.reviewNote.type, properties.reviewNote.minLength],
      ["string", 1], name);
  }
  const note = byName.get("finance_payment_issues_record_refund").properties.note;
  assert.equal(note.type, "string");
  // What it may leave out still takes null.
  assert.deepEqual(byName.get("finance_organizer_bills_send").properties.note.type,
    ["string", "null"]);
});
