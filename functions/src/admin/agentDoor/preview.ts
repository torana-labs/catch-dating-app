import {createHash} from "node:crypto";
import type {CallableRequest} from "firebase-functions/v2/https";
import type {ApprovalSummary} from "../../platform/agentAccess/approvals";
import {canonical} from "../../platform/agentAccess/canonical";
import {GatewayError} from "../../salesAssistant/failures";
import type {AdminAgentTool} from "../../shared/generated/adminActionCatalog";
import {runTool, type Callables, type Data} from "./run";
import {TOOLS_BY_ID} from "./staff";

// What a person sees before they approve, and how a change since then is
// noticed (README.md, Asking). The hash covers the action, its whole input
// and the record it changes, as the action's own lookup shows it. Approving
// reads the record again: another hash means it changed, so nothing runs.
// An action whose input carries a revision or a hash is checked by its own
// callable instead.

export interface AdminPreview {
  previewHash: string;
  summary: ApprovalSummary;
}

/** Fields that say when an answer was made, not what the record holds. */
const MADE_AT = new Set(["generatedAt", "asOf", "loadedAt", "canApprove"]);

const isRecord = (value: unknown): value is Data =>
  value !== null && typeof value === "object" && !Array.isArray(value);

function settled(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(settled);
  if (!isRecord(value)) return value;
  return Object.fromEntries(Object.entries(value)
    .filter(([key]) => !MADE_AT.has(key))
    .map(([key, entry]) => [key, settled(entry)]));
}

/** The records in an answer that name this id, outermost first. */
function naming(value: unknown, id: unknown): Data[] {
  if (Array.isArray(value)) return value.flatMap((entry) => naming(entry, id));
  if (!isRecord(value)) return [];
  if (Object.values(value).some((entry) => entry === id)) return [value];
  return Object.values(value).flatMap((entry) => naming(entry, id));
}

/** One lookup input per element for "$field[]", else one lookup. */
function lookupInputs(template: Readonly<Data>, payload: Data): Data[] {
  let inputs: Data[] = [{}];
  for (const [key, value] of Object.entries(template)) {
    const field = typeof value === "string" ?
      /^\$(\w+)(\[\])?$/u.exec(value) : null;
    const found = field ? payload[field[1]] : value;
    const values = field?.[2] && Array.isArray(found) ? found : [found];
    inputs = inputs.flatMap((input) =>
      values.map((entry) => ({...input, [key]: entry})));
  }
  return inputs;
}

async function recordsBefore(callables: Callables, tool: AdminAgentTool,
  request: CallableRequest<unknown>, payload: Data): Promise<Data[]> {
  const {before} = tool;
  if (!before || before === "revision" || "none" in before) return [];
  const lookup = TOOLS_BY_ID.get(before.action);
  if (!lookup) throw new Error(`${tool.id} names no lookup.`);
  const answers: Data[] = [];
  // One at a time: a batch shares the callable's own rate limit.
  for (const input of lookupInputs(before.input, payload)) {
    answers.push(await runTool(callables, lookup, request,
      {...Object.fromEntries(lookup.nulls.map((key) => [key, null])),
        ...input, ...lookup.fill}));
  }
  if (!before.find) return answers;
  const id = payload[before.find.slice(1)];
  const found = answers.flatMap((answer) => naming(answer, id));
  if (!found.length) {
    throw new GatewayError(404, "That record isn't there any more.",
      undefined, `Look it up again with ${lookup.name}.`);
  }
  return found;
}

const NAMES = ["name", "title", "displayName", "organizerName",
  "requesterName", "subtitle"];

/** What to call the record, for the headline. */
function nameIn(value: unknown, depth = 0): string | null {
  if (!isRecord(value) || depth > 3) return null;
  for (const key of NAMES) {
    const name = value[key];
    if (typeof name === "string" && name.trim()) return name.trim();
  }
  for (const entry of Object.values(value)) {
    const name = nameIn(entry, depth + 1);
    if (name) return name;
  }
  return null;
}

const words = (key: string) => {
  const text = key.replace(/Millis$|Uid$|Id$/u, "")
    .replace(/([a-z0-9])([A-Z])/gu, "$1 $2").replace(/[_-]+/gu, " ")
    .toLowerCase().trim() || key;
  return text[0].toUpperCase() + text.slice(1);
};

function shown(key: string, value: unknown): string {
  if (value === null || value === "") return "None";
  if (typeof value === "boolean") return value ? "Yes" : "No";
  if (typeof value === "number") {
    if (/Millis$/u.test(key)) return new Date(value).toISOString();
    if (/Minor$/u.test(key)) return (value / 100).toFixed(2);
  }
  return String(value);
}

export interface RequestRow {
  label: string;
  value: string;
}

/** Everything the action would be sent, as rows a person can read. */
export function rowsOf(input: unknown, path: string[] = []): RequestRow[] {
  const key = path.at(-1) ?? "";
  const label = path.filter((part) => part !== "fields" && part !== "patch")
    .map(words).join(" · ") || "Value";
  if (Array.isArray(input)) {
    if (input.every((entry) => !isRecord(entry) && !Array.isArray(entry))) {
      return [{label, value: input.map((entry) => shown(key, entry))
        .join(", ") || "None"}];
    }
    return input.flatMap((entry, index) =>
      rowsOf(entry, [...path, String(index + 1)]));
  }
  if (isRecord(input)) {
    return Object.entries(input).flatMap(([name, entry]) =>
      rowsOf(entry, [...path, name]));
  }
  return [{label, value: shown(key, input)}];
}

/** What the record says now, where the request would change it. */
function currentValues(payload: Data, records: Data[]): string[] {
  const now = new Map<string, unknown>();
  const collect = (value: unknown, depth: number) => {
    if (!isRecord(value) || depth > 2) return;
    for (const [key, entry] of Object.entries(value)) {
      if (!now.has(key) && !isRecord(entry)) now.set(key, entry);
      collect(entry, depth + 1);
    }
  };
  // Records of a batch would each give the same field another value.
  if (records.length === 1) collect(records[0], 0);
  const lines: string[] = [];
  const compare = (value: Data) => {
    for (const [key, entry] of Object.entries(value)) {
      if (isRecord(entry)) compare(entry);
      else if (now.has(key) && canonical(now.get(key)) !== canonical(entry)) {
        lines.push(`${words(key)} is now ${
          rowsOf(now.get(key), [key]).map((row) => row.value).join(", ")}`);
      }
    }
  };
  compare(payload);
  return lines.slice(0, 12).map((line) =>
    line.length > 300 ? `${line.slice(0, 299)}…` : line);
}

/** "Prepare sending one bill. Read it first." → "Sending one bill". */
function titleOf(tool: AdminAgentTool): string {
  const text = tool.summary.split(". ")[0].replace(/\.$/u, "")
    .replace(/^Prepare (?:an? )?/u, "");
  return text[0].toUpperCase() + text.slice(1);
}

export async function previewTool(callables: Callables, tool: AdminAgentTool,
  request: CallableRequest<unknown>, payload: Data,
  organizerName: (organizerId: string) => Promise<string | null>):
  Promise<AdminPreview> {
  const records = await recordsBefore(callables, tool, request, payload);
  const {organizerId} = payload;
  const name = (typeof organizerId === "string" ?
    await organizerName(organizerId) : null) ??
    (records.length === 1 ? nameIn(records[0]) : null);
  const headline = [titleOf(tool), ...(name ? [name] : [])].join(": ");
  const previewHash = createHash("sha256").update(canonical({id: tool.id,
    payload, records: settled(records)})).digest("hex");
  return {previewHash, summary: {headline: headline.slice(0, 200),
    lines: currentValues(payload, records)}};
}
