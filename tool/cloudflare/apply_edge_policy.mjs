#!/usr/bin/env node
import {execFileSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath, pathToFileURL} from "node:url";
import {brand} from "@catch/brand";
import {parseCommonArgs} from "../lib/cli_args.mjs";

// Plans, and with --apply makes, each Cloudflare zone the website uses match
// edge_policy.json: proxied DNS, TLS settings, Bot Fight Mode and AI-crawler
// blocking, one custom firewall rule and one rate-limit rule. The zones are the
// brand domain and the policy's old domains. The default run only reads and
// prints the plan. Rules whose description lacks the managed prefix belong to
// someone else and are kept exactly as they are. The token comes from
// CLOUDFLARE_API_TOKEN or, when that is unset, the CLOUDFLARE_API_TOKEN secret
// in Secret Manager; it is never logged.

const API = "https://api.cloudflare.com/client/v4";
const POLICY_PATH = path.join(path.dirname(fileURLToPath(import.meta.url)), "edge_policy.json");
const RULE_FIELDS = ["description", "expression", "action", "action_parameters", "ratelimit", "enabled"];
const TOKEN_SECRET = ["CLOUDFLARE_API_TOKEN", "catch-dating-app-64e51"];

export function loadEdgePolicy(file = POLICY_PATH) {
  const policy = JSON.parse(fs.readFileSync(file, "utf8"));
  if (policy.version !== 2 || !Array.isArray(policy.oldZones) || typeof policy.managedPrefix !== "string") {
    throw new Error("edge_policy.json is not a version 2 policy.");
  }
  for (const label of policy.dns?.proxied ?? []) {
    if (label.includes(".")) throw new Error(`dns.proxied takes names relative to the zone (@, www), not ${label}.`);
  }
  // Declared settings record dashboard state; they must be on/off flags, and the plan never touches them.
  for (const [name, value] of Object.entries(policy.declared?.managedTransforms ?? {})) {
    if (typeof value !== "boolean") throw new Error(`declared.managedTransforms.${name} must be true or false.`);
  }
  for (const [phase, rules] of Object.entries(policy.rulesets ?? {})) {
    for (const rule of rules) {
      if (!rule.description?.startsWith(policy.managedPrefix)) {
        throw new Error(`Every ${phase} rule must start with the managed prefix.`);
      }
    }
  }
  return policy;
}

export function cloudflareApi({token, fetch = globalThis.fetch}) {
  if (!token) throw new Error("Set CLOUDFLARE_API_TOKEN to a zone-scoped token before running.");
  const call = async (method, route, body) => {
    const response = await fetch(`${API}${route}`, {method,
      headers: {"Authorization": `Bearer ${token}`, "Content-Type": "application/json"},
      ...(body === undefined ? {} : {body: JSON.stringify(body)})});
    const payload = await response.json().catch(() => null);
    if (response.status === 404 && method === "GET") return null;
    if (!response.ok || payload?.success !== true) {
      const errors = (payload?.errors ?? []).map((error) => `${error.code}: ${error.message}`).join("; ");
      throw new Error(`Cloudflare ${method} ${route} failed (${response.status})${errors ? `: ${errors}` : ""}.`);
    }
    return payload.result;
  };
  return {get: (route) => call("GET", route), patch: (route, body) => call("PATCH", route, body),
    put: (route, body) => call("PUT", route, body)};
}

/** The zones the policy covers: the brand domain first, then the old domains. */
export function edgeZones(policy, domain = brand.web.domain) {
  return [...new Set([domain, ...policy.oldZones])];
}

/** Reads one zone and lists what differs from the policy. Never writes. */
export async function planEdgePolicy({policy, zone, api}) {
  const zones = await api.get(`/zones?name=${encodeURIComponent(zone)}`);
  if (!Array.isArray(zones) || zones.length !== 1) throw new Error(`Zone ${zone} was not found for this token.`);
  const zoneId = zones[0].id;
  const changes = [];
  const blockers = [];

  for (const [setting, value] of Object.entries(policy.settings ?? {})) {
    const current = await api.get(`/zones/${zoneId}/settings/${setting}`);
    if (current?.value !== value) changes.push({kind: "setting", target: setting, from: current?.value ?? null, to: value});
  }

  if (policy.botManagement) {
    const current = (await api.get(`/zones/${zoneId}/bot_management`)) ?? {};
    const differing = Object.entries(policy.botManagement).filter(([key, value]) => current[key] !== value);
    if (differing.length > 0) {
      changes.push({kind: "bot_management", target: "bot_management",
        from: Object.fromEntries(differing.map(([key]) => [key, current[key] ?? null])),
        to: Object.fromEntries(differing)});
    }
  }

  for (const [phase, desired] of Object.entries(policy.rulesets ?? {})) {
    const entrypoint = await api.get(`/zones/${zoneId}/rulesets/phases/${phase}/entrypoint`);
    const existing = entrypoint?.rules ?? [];
    const managed = existing.filter((rule) => rule.description?.startsWith(policy.managedPrefix));
    if (!sameRules(managed, desired)) {
      const kept = existing.filter((rule) => !rule.description?.startsWith(policy.managedPrefix));
      changes.push({kind: "ruleset", target: phase, from: managed.map((rule) => rule.description),
        to: desired.map((rule) => rule.description), rules: [...kept.map(keepRule), ...desired]});
    }
  }

  // Proxying goes last in the plan: TLS must already be strict when traffic
  // starts flowing through Cloudflare.
  const records = (await api.get(`/zones/${zoneId}/dns_records?per_page=100`)) ?? [];
  for (const label of policy.dns?.proxied ?? []) {
    const name = label === "@" ? zone : `${label}.${zone}`;
    const matches = records.filter((record) => record.name === name && ["A", "AAAA", "CNAME"].includes(record.type));
    if (matches.length === 0) blockers.push(`No A, AAAA or CNAME record for ${name}.`);
    for (const record of matches) {
      if (record.proxiable === false) blockers.push(`${record.type} ${name} cannot be proxied.`);
      else if (record.proxied !== true) {
        changes.push({kind: "dns", target: `${record.type} ${name}`, recordId: record.id, from: false, to: true});
      }
    }
  }
  return {zone, zoneId, changes, blockers};
}

/** Makes the planned changes, in plan order. */
export async function applyEdgePlan({plan, api}) {
  if (plan.blockers.length > 0) throw new Error(`Resolve blockers first: ${plan.blockers.join(" ")}`);
  const zone = `/zones/${plan.zoneId}`;
  for (const change of plan.changes) {
    if (change.kind === "setting") await api.patch(`${zone}/settings/${change.target}`, {value: change.to});
    else if (change.kind === "bot_management") await api.put(`${zone}/bot_management`, change.to);
    else if (change.kind === "ruleset") await api.put(`${zone}/rulesets/phases/${change.target}/entrypoint`, {rules: change.rules});
    else if (change.kind === "dns") await api.patch(`${zone}/dns_records/${change.recordId}`, {proxied: true});
  }
  return plan.changes.length;
}

function keepRule(rule) {
  return Object.fromEntries(["id", ...RULE_FIELDS].filter((key) => rule[key] !== undefined).map((key) => [key, rule[key]]));
}

// Cloudflare stores defaults the policy never sets (such as a rate limit's
// requests_to_origin), so a stored rule matches when every value the policy
// does set is equal.
function sameRules(current, desired) {
  return current.length === desired.length && current.every((rule, index) =>
    rule.enabled !== false && covers(rule, desired[index]));
}

function covers(actual, expected) {
  if (expected === null || typeof expected !== "object") return actual === expected;
  if (Array.isArray(expected)) {
    return Array.isArray(actual) && actual.length === expected.length &&
      expected.every((value, index) => covers(actual[index], value));
  }
  return actual !== null && typeof actual === "object" &&
    Object.entries(expected).every(([key, value]) => covers(actual[key], value));
}

async function main() {
  const args = parseCommonArgs(process.argv.slice(2), {allowPositionals: false});
  if (args.help) {
    console.log("Usage: node tool/cloudflare/apply_edge_policy.mjs [--apply] [--json]  (token: CLOUDFLARE_API_TOKEN, else Secret Manager)");
    return;
  }
  const policy = loadEdgePolicy();
  const api = cloudflareApi({token: accessToken()});
  const plans = [];
  for (const zone of edgeZones(policy)) plans.push(await planEdgePolicy({policy, zone, api}));
  const summaries = plans.map((plan) => ({zone: plan.zone, blockers: plan.blockers,
    changes: plan.changes.map(({kind, target, from, to}) => ({kind, target, from, to}))}));
  console.log(args.json ? JSON.stringify(summaries, null, 2) :
    summaries.map((summary) => formatPlan(summary, args.apply)).join("\n\n"));
  if (!args.apply) return;
  const blocked = plans.filter((plan) => plan.blockers.length > 0).map((plan) => plan.zone);
  if (blocked.length > 0) throw new Error(`Nothing was changed. Resolve blockers first in ${blocked.join(", ")}.`);
  let applied = 0;
  for (const plan of plans) applied += await applyEdgePlan({plan, api});
  console.log(`Applied ${applied} change(s). Run again without --apply to confirm nothing is left.`);
}

function accessToken() {
  if (process.env.CLOUDFLARE_API_TOKEN) return process.env.CLOUDFLARE_API_TOKEN;
  try {
    return execFileSync("gcloud", ["secrets", "versions", "access", "latest",
      `--secret=${TOKEN_SECRET[0]}`, `--project=${TOKEN_SECRET[1]}`],
    {encoding: "utf8", stdio: ["ignore", "pipe", "ignore"]}).trim();
  } catch {
    return "";
  }
}

function formatPlan({zone, blockers, changes}, applying) {
  const lines = [`Cloudflare edge plan for ${zone}: ${changes.length} change(s).`];
  for (const change of changes) lines.push(`- ${change.kind} ${change.target}: ${JSON.stringify(change.from)} -> ${JSON.stringify(change.to)}`);
  for (const blocker of blockers) lines.push(`! ${blocker}`);
  if (changes.length > 0 && !applying) lines.push("Nothing was changed. Re-run with --apply to make these changes.");
  return lines.join("\n");
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? "").href) {
  main().catch((error) => {
    console.error(error.message);
    process.exitCode = 1;
  });
}
