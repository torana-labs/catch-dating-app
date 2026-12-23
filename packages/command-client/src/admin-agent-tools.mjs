import fs from "node:fs";
import path from "node:path";

// What a staff member's agent can do in Admin, worked out from the admin
// action catalog. Each action says which permission covers it and which rule
// applies (contracts/admin/agent_permissions.json). An action whose payload
// carries several operations says so for each one, because reading a bill and
// writing it off are not the same permission. The Admin build, Functions and
// the catalog checker all read the list this builds.

export const AGENT_RULES = ["look", "do", "ask", "people"];
/** Safety's own settings: numbers and switches, nothing about a person. */
const SAFETY_FREE = ["safety.settings.get"];

/** Every operation of the catalog, one entry each. */
export function adminAgentOperations(catalog) {
  return catalog.actions.flatMap((action) => {
    const {agent = {}} = action;
    if (!agent.operations) return [{action, operation: null, by: null, agent}];
    return Object.entries(agent.operations).map(([operation, entry]) =>
      ({action, operation, by: agent.by ?? "action", agent: entry}));
  });
}

export const operationId = ({action, operation}) =>
  operation ? `${action.actionId}:${operation}` : action.actionId;

/** The longest title that fits a connector's permission list. */
export const MAX_TITLE = 60;

/** What a person reads as the tool's name: its own, or its summary's start. */
export const agentToolTitle = ({action, agent}) => agent.title ??
  (agent.summary ?? action.summary).split(/[.;:,(]\s|[.;:,]?$| by | with | before /u)[0].trim();

/** The MCP tool's name, such as finance_organizer_bills_mark_paid. */
export function agentToolName({action, operation, agent}) {
  if (agent.tool) return agent.tool;
  return [action.actionId.replace(/^sales\./u, "").replace(/\bmanage-/u, ""), operation]
    .filter(Boolean).join("_")
    .replace(/Sales/gu, "").replace(/([a-z])([A-Z])/gu, "$1_$2")
    .replace(/[^A-Za-z0-9]+/gu, "_").toLowerCase();
}

/**
 * The tools of every operation an agent may call, with the input schema it
 * sees. An operation of several leaves out the field that selects it and lists
 * the fields it needs, each with a value, and may take. The door fills in the
 * rest, with null where the callable wants every field.
 */
export function adminAgentTools({catalog, permissions, repoRoot}) {
  const granted = new Map(permissions.areas.flatMap((area) =>
    area.permissions.map((permission) => [permission.id, permission])));
  return adminAgentOperations(catalog)
    .filter(({agent}) => agent.rule && agent.rule !== "people")
    .map((entry) => {
      const {action, operation, by, agent} = entry;
      const permission = granted.get(agent.permission);
      const schema = operationSchema(repoRoot, entry);
      const {needs = [], may, fill = {}} = agent;
      const shown = Object.entries(schema.properties).filter(([key]) =>
        !(key in fill) && (!may || needs.includes(key) || may.includes(key)));
      const nulls = schema.required.filter((key) => !needs.includes(key) &&
        !(key in fill) && admitsNull(schema.properties[key]));
      return {
        name: agentToolName(entry), id: operationId(entry), callable: action.callable,
        rule: agent.rule, permission: agent.permission,
        roles: action.roles.filter((role) => !permission?.roles || permission.roles.includes(role)),
        title: agentToolTitle(entry),
        summary: agent.summary ?? action.summary, guiPath: action.guiPath,
        fill: {...(operation ? {[by]: operation} : {}), ...fill}, nulls,
        before: agent.before ?? null,
        inputSchema: {type: "object", additionalProperties: false,
          properties: Object.fromEntries(shown.map(([key, value]) =>
            [key, needs.includes(key) ? given(value) : value])),
          required: shown.map(([key]) => key).filter((key) => needs.includes(key) ||
            (schema.required.includes(key) && !nulls.includes(key)))},
        // Without this an agent learns which fields go together only when the
        // person has approved and the callable refuses.
        ...(schema.choices ? {oneOf: schema.choices.map((fields) =>
          fields.filter((key) => !(key in fill)))} : {}),
      };
    });
}

const admitsNull = (schema) => schema === undefined ? false :
  schema.type === "null" || (Array.isArray(schema.type) && schema.type.includes("null")) ||
  (schema.enum ?? []).includes(null) ||
  (schema.anyOf ?? schema.oneOf ?? []).some(admitsNull);

/**
 * A field an agent must fill in: no null and no empty text. Callables often
 * allow both so one shape can serve several operations, and then refuse them,
 * which a person would see only after approving.
 */
function given(schema) {
  const {anyOf, oneOf, ...rest} = schema;
  const some = (anyOf ?? oneOf)?.filter((branch) => branch.type !== "null").map(given);
  if (some?.length === 1) return {...rest, ...some[0]};
  if (some) return {...rest, [anyOf ? "anyOf" : "oneOf"]: some};
  const types = [schema.type].flat().filter((type) => type !== "null");
  const free = types.includes("string") && !["enum", "const", "pattern", "format", "minLength"]
    .some((key) => key in schema);
  return {...schema, ...(schema.type ? {type: types.length === 1 ? types[0] : types} : {}),
    ...(schema.enum ? {enum: schema.enum.filter((value) => value !== null)} : {}),
    // Text of spaces only is empty too.
    ...(free ? {minLength: 1, pattern: "\\S"} : {})};
}

/** One operation's object schema, with every reference resolved. */
function operationSchema(repoRoot, {action, operation, by, agent}) {
  const file = path.resolve(repoRoot, action.requestSchema);
  const root = inline({$ref: `${file}${agent.input ?? action.agent.input ?? ""}`}, file);
  let branches = root.anyOf ?? root.oneOf ?? [root];
  if (operation) {
    branches = branches.filter((branch) => {
      const field = branch.properties?.[by];
      return field?.const === operation || field?.enum?.includes(operation);
    });
  }
  if (branches.length === 0 || branches.some((branch) => branch.type !== "object")) {
    throw new Error(`${action.actionId}: no object input for ${operation ?? "this action"}.`);
  }
  // Models take one object schema, so branches are merged: a field only some
  // branches need becomes optional, and the callable still checks the whole.
  const properties = {};
  for (const branch of branches) {
    for (const [key, value] of Object.entries(branch.properties ?? {})) {
      const seen = properties[key];
      if (!seen) properties[key] = value;
      else if (JSON.stringify(seen) !== JSON.stringify(value)) {
        properties[key] = {anyOf: [...(seen.anyOf ?? [seen]), value]};
      }
    }
  }
  if (operation) delete properties[by];
  const needed = branches.map((branch) => (branch.required ?? [])
    .filter((key) => !(operation && key === by)));
  const differ = new Set(needed.map((fields) => fields.toSorted().join())).size > 1;
  return {properties, choices: differ ? needed : null, required: Object.keys(properties).filter((key) =>
    branches.every((branch) => (branch.required ?? []).includes(key)))};
}

const files = new Map();
function readSchema(file) {
  if (!files.has(file)) files.set(file, JSON.parse(fs.readFileSync(file, "utf8")));
  return files.get(file);
}

function inline(value, file, depth = 0) {
  if (depth > 32) throw new Error(`Schema references nest too deeply in ${file}.`);
  if (Array.isArray(value)) return value.map((entry) => inline(entry, file, depth));
  if (!value || typeof value !== "object") return value;
  if (typeof value.$ref === "string") {
    const [relative, pointer = ""] = value.$ref.split("#");
    const target = relative ? path.resolve(path.dirname(file), relative) : file;
    let found = readSchema(target);
    for (const part of pointer.split("/").filter(Boolean)) found = found?.[part];
    if (found === undefined) throw new Error(`Unresolved reference ${value.$ref} in ${file}.`);
    const {$ref: _reference, ...beside} = value;
    return {...inline(found, target, depth + 1), ...inline(beside, file, depth)};
  }
  return Object.fromEntries(Object.entries(value)
    .filter(([key]) => !["$schema", "$id", "definitions"].includes(key) && !key.startsWith("x-"))
    .map(([key, entry]) => [key, inline(entry, file, depth)]));
}

/** What is wrong with the catalog's agent rules, as checker findings. */
export function adminAgentFindings({catalog, permissions, repoRoot, contexts}) {
  const findings = [];
  const find = (id, entry, message) => findings.push({id, actionId: operationId(entry), message});
  const areas = permissions.areas.flatMap((area) => area.permissions);
  const byId = new Map(areas.map((permission) => [permission.id, permission]));
  const operations = adminAgentOperations(catalog);
  const lookups = new Map(operations.map((entry) => [operationId(entry), entry]));
  const used = new Set();
  for (const action of catalog.actions) {
    if (!contexts.has(action.context)) {
      find("agent-context-unknown", {action}, "Name the context that owns this action (functions_context_map.json).");
    }
    const {operations: split, by = "action"} = action.agent ?? {};
    if (!split) continue;
    const root = inline({$ref: path.resolve(repoRoot, action.requestSchema)}, action.requestSchema);
    const values = (root.anyOf ?? root.oneOf ?? [root]).flatMap((branch) =>
      branch.properties?.[by]?.enum ?? [branch.properties?.[by]?.const]);
    if (JSON.stringify([...values].sort()) !== JSON.stringify(Object.keys(split).sort())) {
      find("agent-operations-drift", {action}, `Give each ${by} its own agent rule: ${values.join(", ")}.`);
    }
  }
  for (const entry of operations) {
    const {action, agent} = entry;
    if (agent.salesTool) continue;
    if (agent.needs || agent.may) {
      const known = operationSchema(repoRoot, entry);
      const shown = [...agent.needs ?? [], ...agent.may ?? []];
      const unknown = shown.filter((key) => !known.properties[key]);
      const left = known.required.filter((key) => !shown.includes(key) &&
        !(key in (agent.fill ?? {})) && !admitsNull(known.properties[key]));
      if (unknown.length || left.length) {
        find("agent-fields-drift", entry, `Fix needs and may: ${[...unknown, ...left].join(", ")}.`);
      }
    }
    if (!AGENT_RULES.includes(agent.rule)) {
      find("agent-rule-missing", entry, "Say what an agent may do with this: look, do, ask or people.");
      continue;
    }
    if (agent.rule !== "people" && agentToolTitle(entry).length > MAX_TITLE) {
      find("agent-title-long", entry, `Give it a title of ${MAX_TITLE} letters or fewer.`);
    }
    if (agent.rule === "people") {
      if (!agent.why) find("agent-why-missing", entry, "Say why only a person does this.");
      continue;
    }
    used.add(agent.permission);
    if (!byId.has(agent.permission)) {
      find("agent-permission-unknown", entry, "Name a permission from contracts/admin/agent_permissions.json.");
    }
    if (agent.rule === "look" && action.kind !== "read" && !entry.operation) {
      find("agent-look-changes", entry, "A look action must be a read.");
    }
    if (agent.rule !== "look" && action.kind === "read") {
      find("agent-read-rule", entry, "A read is a look action.");
    }
    // A screen that shows safety work belongs to the safety permission.
    if (agent.rule === "look" && action.workflowIds.includes("safety") &&
        !byId.get(agent.permission)?.sensitive && !SAFETY_FREE.includes(action.actionId)) {
      find("agent-safety-leak", entry, "This reads safety work. Give it a sensitive permission or leave it to people.");
    }
    if (agent.rule === "ask") findBefore(entry);
  }
  for (const id of byId.keys()) {
    if (!used.has(id)) findings.push({id: "agent-permission-unused", permission: id});
  }
  return findings;

  // A person approves what an agent saw, so something must refuse a record
  // that changed since: the revision the input carries, or a lookup.
  function findBefore(entry) {
    const {agent, action} = entry;
    const {before} = agent;
    if (before === "revision") {
      const fields = JSON.stringify(operationSchema(repoRoot, entry).properties);
      if (!/"(?:expected[A-Z]\w*|\w*[rR]evision|\w*Hash)":/u.test(fields)) {
        find("agent-before-revision-missing", entry, "The input carries no expected revision or hash.");
      }
    } else if (before?.record) {
      const {properties} = operationSchema(repoRoot, entry);
      if (!before.show?.length || (before.id.startsWith("$") && !properties[before.id.slice(1)])) {
        find("agent-before-record", entry, "Name an input field that holds the record's id, and the facts to show.");
      }
    } else if (before?.action) {
      const lookup = lookups.get(before.action);
      if (lookup?.agent.rule !== "look") {
        find("agent-before-unknown", entry, `${before.action} isn't a look action.`);
      } else if (!action.roles.every((role) => lookup.action.roles.includes(role))) {
        find("agent-before-roles", entry, `Some roles may ask for this but can't read ${before.action}.`);
      }
    } else if (!before?.none) {
      find("agent-before-missing", entry, "Name the revision or lookup that shows this changed, or say why neither applies.");
    }
  }
}
