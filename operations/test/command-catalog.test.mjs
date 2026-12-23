import assert from "node:assert/strict";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {checkCommandCatalog} from "../scripts/check-command-catalog.mjs";
import {EFFECT_CONFIRMATION_POLICY} from "../../packages/command-client/src/confirmation-policy.mjs";

const repoRoot = path.resolve(import.meta.dirname, "..", "..");
const catalogFile = path.join(repoRoot, "contracts/commands/catalog.json");

async function variant(mutate) {
  const catalog = JSON.parse(await fs.readFile(catalogFile, "utf8"));
  mutate(catalog);
  const directory = await fs.mkdtemp(path.join(os.tmpdir(), "command-catalog-"));
  const target = path.join(directory, "catalog.json");
  await fs.writeFile(target, JSON.stringify(catalog));
  return target;
}

test("the command catalog passes client parity", async () => {
  const result = await checkCommandCatalog({repoRoot});
  assert.deepEqual(result.findings, []);
  assert.ok(result.commands >= 1);
});

test("every catalog effect class has a client confirmation policy", async () => {
  const catalog = JSON.parse(await fs.readFile(catalogFile, "utf8"));
  assert.deepEqual(Object.keys(catalog.effectClasses).sort(),
    Object.keys(EFFECT_CONFIRMATION_POLICY).sort());
});

test("parity fails for an effect class clients cannot confirm", async () => {
  const catalogPath = await variant((catalog) => {
    catalog.effectClasses["deletes-account"] = "Deletes the account.";
    catalog.commands[0].effect = "deletes-account";
  });
  const result = await checkCommandCatalog({repoRoot, catalogPath});
  assert.equal(result.ok, false);
  assert.ok(result.findings.some((finding) =>
    finding.id === "effect-class-without-client-policy"));
});

test("parity fails for an unknown surface or a duplicate command", async () => {
  const catalogPath = await variant((catalog) => {
    catalog.commands[0].surfaces = [...catalog.commands[0].surfaces, "fax"];
    catalog.commands.push({...catalog.commands[0]});
  });
  const result = await checkCommandCatalog({repoRoot, catalogPath});
  const ids = result.findings.map((finding) => finding.id);
  assert.ok(ids.includes("unknown-surface"));
  assert.ok(ids.includes("duplicate-command"));
});

test("parity fails for a missing or undescribed scope", async () => {
  const catalogPath = await variant((catalog) => {
    catalog.commands[0].scope = "guests:delete";
    catalog.scopes["people:read"] = {title: "", description: "Read people.", sensitive: "no"};
    catalog.scopes["guests:unused"] = {title: "Unused", description: "Nothing needs this.", sensitive: false};
  });
  const result = await checkCommandCatalog({repoRoot, catalogPath});
  const ids = result.findings.map((finding) => finding.id);
  assert.ok(ids.includes("unknown-scope"));
  assert.ok(ids.includes("scope-title"));
  assert.ok(ids.includes("scope-sensitive"));
  assert.deepEqual(result.findings.filter((finding) => finding.id === "scope-unused").map((finding) => finding.scope),
    ["guests:unused"]);
});

test("parity fails for an extra scope the catalog doesn't define", async () => {
  const catalogPath = await variant((catalog) => {
    catalog.reads.find((read) => read.alsoNeeds).alsoNeeds = ["people:missing"];
  });
  assert.equal((await checkCommandCatalog({repoRoot, catalogPath})).ok, false);
});

test("parity keeps try-it commands off the agent surface", async () => {
  const catalogPath = await variant((catalog) => {
    const tryIt = catalog.commands.find((command) => command.caller === "phone_verified");
    tryIt.surfaces = [...tryIt.surfaces, "agent"];
    const managed = catalog.commands.find((command) => command.caller === "organizer_manager");
    managed.surfaces = [...managed.surfaces, "agent"];
  });
  const result = await checkCommandCatalog({repoRoot, catalogPath});
  const offending = result.findings.filter((finding) => finding.id === "agent-surface-caller");
  assert.equal(offending.length, 1);
  assert.equal(offending[0].caller, "phone_verified");
});

test("parity holds a read to a read scope, closed schemas and organizer managers", async () => {
  const catalogPath = await variant((catalog) => {
    Object.assign(catalog.reads[0], {scope: "drafts:write", caller: "phone_verified",
      outputSchema: "contracts/agent_reads/missing.schema.json"});
  });
  const ids = (await checkCommandCatalog({repoRoot, catalogPath})).findings.map((finding) => finding.id);
  assert.ok(ids.includes("read-scope"));
  assert.ok(ids.includes("agent-surface-caller"));
  assert.ok(ids.includes("read-schema"));
});
