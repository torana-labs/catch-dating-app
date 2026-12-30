#!/usr/bin/env node
import fs from "node:fs/promises";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {
  COMMAND_CATALOG_PATH,
  ENVELOPE_FIELDS,
  inputJsonSchema,
  loadCommandCatalog,
} from "../src/command-client/command-catalog.mjs";
import {EFFECT_CONFIRMATION_POLICY} from "../../packages/command-client/src/confirmation-policy.mjs";
import {isMainModule} from "../../packages/command-client/src/argv.mjs";

// Client-side parity for contracts/commands/catalog.json. Functions'
// catalog.test.ts keeps the catalog in step with the callables; this keeps it
// in step with the clients: every command must load, carry the shared
// envelope, have an input object a CLI or model can fill, an effect class
// every client knows how to confirm, and a scope the agent consent screen can
// show. An agent acts for one team member of one organizer, so only commands
// for organizer managers may open the agent surface: commands for
// phone_verified callers write into the caller's own try-it workspace.

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const defaultRepoRoot = path.resolve(scriptDirectory, "..", "..");
const ENVELOPE_REF = "../shared/command_envelope.schema.json#/definitions/";
const SCOPE_ID = /^[a-z][a-z.]*:(?:read|write)$/u;
const RESPONSE_REQUIRED = ["commandId", "status", "previewHash", "summary", "effects", "next",
  "receiptId"];

if (isMainModule(import.meta.url)) {
  const repoRoot = path.resolve(process.argv[2] ?? defaultRepoRoot);
  const result = await checkCommandCatalog({repoRoot});
  const stream = result.ok ? process.stdout : process.stderr;
  stream.write(`${JSON.stringify(result, null, result.ok ? 0 : 2)}\n`);
  if (!result.ok) process.exitCode = 1;
}

export async function checkCommandCatalog({repoRoot = defaultRepoRoot, catalogPath} = {}) {
  const findings = [];
  const raw = JSON.parse(await fs.readFile(catalogPath ??
    path.join(repoRoot, COMMAND_CATALOG_PATH), "utf8"));
  const envelope = JSON.parse(await fs.readFile(
    path.join(repoRoot, "contracts/shared/command_envelope.schema.json"), "utf8"));
  const surfaces = new Set(envelope.definitions.surface.enum);
  const declaredEffects = Object.keys(raw.effectClasses ?? {});
  for (const effect of declaredEffects) {
    if (!EFFECT_CONFIRMATION_POLICY[effect]) {
      findings.push({id: "effect-class-without-client-policy", effect,
        message: "Add this effect class to packages/command-client/src/confirmation-policy.mjs."});
    }
  }
  for (const effect of Object.keys(EFFECT_CONFIRMATION_POLICY)) {
    if (!declaredEffects.includes(effect)) {
      findings.push({id: "client-policy-without-effect-class", effect,
        message: "The confirmation policy names an effect class the catalog no longer declares."});
    }
  }
  const scopes = raw.scopes ?? {};
  const reads = raw.reads ?? [];
  const usedScopes = new Set([...(raw.commands ?? []), ...reads].map((entry) => entry.scope));
  for (const [scope, entry] of Object.entries(scopes)) {
    if (!SCOPE_ID.test(scope)) findings.push({id: "scope-id", scope});
    if (typeof entry?.title !== "string" || entry.title.length < 1 || entry.title.length > 60) {
      findings.push({id: "scope-title", scope, message: "A scope needs a title of 1 to 60 characters."});
    }
    if (typeof entry?.description !== "string" || entry.description.length < 1 ||
      entry.description.length > 240) {
      findings.push({id: "scope-description", scope,
        message: "A scope needs a consent-screen description of 1 to 240 characters."});
    }
    if (typeof entry?.sensitive !== "boolean") findings.push({id: "scope-sensitive", scope});
    if (entry && "ownerOnly" in entry) {
      findings.push({id: "scope-owner-only", scope,
        message: "Say what a scope needs in contracts/shared/organizer_permissions.schema.json."});
    }
    if (!usedScopes.has(scope)) findings.push({id: "scope-unused", scope});
  }
  const seen = new Set();
  for (const command of raw.commands ?? []) {
    const at = command.commandId ?? "(missing commandId)";
    if (seen.has(at)) findings.push({id: "duplicate-command", commandId: at});
    seen.add(at);
    if (!declaredEffects.includes(command.effect)) {
      findings.push({id: "unknown-effect", commandId: at, effect: command.effect});
    }
    for (const surface of command.surfaces ?? []) {
      if (!surfaces.has(surface)) findings.push({id: "unknown-surface", commandId: at, surface});
    }
    if (!Object.hasOwn(scopes, command.scope)) {
      findings.push({id: "unknown-scope", commandId: at, scope: command.scope ?? null});
    }
    if ((command.surfaces ?? []).includes("agent") && command.caller !== "organizer_manager") {
      findings.push({id: "agent-surface-caller", commandId: at, caller: command.caller,
        message: "Only organizer_manager commands may list the agent surface."});
    }
  }
  for (const entry of [...(raw.commands ?? []), ...reads]) {
    for (const scope of entry.alsoNeeds ?? []) {
      if (!Object.hasOwn(scopes, scope) || scope === entry.scope) {
        findings.push({id: "also-needs", commandId: entry.commandId ?? entry.readId, scope,
          message: "alsoNeeds names other declared scopes."});
      }
    }
  }
  for (const read of reads) {
    const at = read.readId ?? "(missing readId)";
    if (seen.has(at)) findings.push({id: "duplicate-command", commandId: at});
    seen.add(at);
    if (!Object.hasOwn(scopes, read.scope) || !String(read.scope).endsWith(":read")) {
      findings.push({id: "read-scope", commandId: at, scope: read.scope ?? null,
        message: "A read needs a declared scope that ends in :read."});
    }
    for (const surface of read.surfaces ?? []) {
      if (!surfaces.has(surface)) findings.push({id: "unknown-surface", commandId: at, surface});
    }
    if ((read.surfaces ?? []).includes("agent") && read.caller !== "organizer_manager") {
      findings.push({id: "agent-surface-caller", commandId: at, caller: read.caller,
        message: "Only organizer_manager reads may list the agent surface."});
    }
    for (const field of ["inputSchema", "outputSchema"]) {
      const schema = await fs.readFile(path.join(repoRoot, String(read[field])), "utf8")
        .then(JSON.parse, () => null);
      if (schema?.type !== "object" || schema.additionalProperties !== false) {
        findings.push({id: "read-schema", commandId: at, field,
          message: "A read's schemas must exist and be closed objects."});
      }
    }
  }
  let catalog = null;
  try {
    catalog = await loadCommandCatalog({repoRoot, catalogPath});
  } catch (error) {
    findings.push({id: "catalog-does-not-load", message: error.message});
  }
  for (const command of catalog?.commands ?? []) {
    const at = command.commandId;
    const payload = command.payloadJsonSchema;
    for (const field of ENVELOPE_FIELDS) {
      const ref = payload?.properties?.[field]?.$ref;
      if (ref !== `${ENVELOPE_REF}${field}`) {
        findings.push({id: "payload-envelope-field", commandId: at, field,
          message: `payload.properties.${field} must be {"$ref": "${ENVELOPE_REF}${field}"}.`});
      }
    }
    for (const field of ["mode", "idempotencyKey", "surface", "input"]) {
      if (!payload?.required?.includes(field)) {
        findings.push({id: "payload-required-field", commandId: at, field});
      }
    }
    if (payload?.additionalProperties !== false) {
      findings.push({id: "payload-not-closed", commandId: at});
    }
    try {
      const input = inputJsonSchema(catalog, command);
      if (input.type !== "object" || input.additionalProperties !== false) {
        findings.push({id: "input-not-closed-object", commandId: at,
          message: "input must be an object with additionalProperties false."});
      }
    } catch (error) {
      findings.push({id: "input-schema-unresolvable", commandId: at, message: error.message});
    }
    const response = command.responseJsonSchema;
    for (const field of RESPONSE_REQUIRED) {
      if (!response?.required?.includes(field)) {
        findings.push({id: "response-required-field", commandId: at, field});
      }
    }
    if (response?.properties?.commandId?.const !== at) {
      findings.push({id: "response-command-id", commandId: at,
        message: "response.properties.commandId must be {\"const\": <commandId>}."});
    }
  }
  return {ok: findings.length === 0, commands: catalog?.commands.length ?? 0, findings};
}
