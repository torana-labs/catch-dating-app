import {createHash} from "node:crypto";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import type {ApprovalSummary} from "../../../platform/agentAccess/approvals";
import {canonical} from "../../../platform/agentAccess/canonical";
import {GatewayError} from "../../../domain/sales/salesAssistant/failures";
import type {AdminAgentTool} from "../../../platform/generated/adminActionCatalog";
import {runTool, type Callables, type Data} from "./run";
import {TOOLS_BY_ID} from "./staff";

// What a person sees before they approve, and how a change since then is
// noticed (README.md, Asking). The hash covers the action, its whole input
// and the record it changes, as the action's own lookup shows it. Approving
// reads the record again: another hash means it changed, so nothing runs.
// Where the input also carries a revision, the action's own callable checks
// that too. The facts an action names in "show" (an amount, whose bill it is)
// come first, because an id alone tells a person nothing.

export interface AdminPreview {
  previewHash: string;
  summary: ApprovalSummary;
}

/** Fields that say when an answer was made, not what the record holds. */
const MADE_AT = new Set(["generatedAt", "asOf", "loadedAt", "canApprove"]);

export interface PreviewDeps {
  callables: Callables;
  db: FirebaseFirestore.Firestore;
}

const isRecord = (value: unknown): value is Data =>
  value !== null && typeof value === "object" && !Array.isArray(value) &&
  !(value instanceof Timestamp);

function settled(value: unknown): unknown {
  if (value instanceof Timestamp) return value.toMillis();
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
    if (found === undefined) continue;
    const values = field?.[2] && Array.isArray(found) ? found : [found];
    inputs = inputs.flatMap((input) =>
      values.map((entry) => ({...input, [key]: entry})));
  }
  return inputs;
}

const gone = (remedy: string) => new GatewayError(404,
  "That record isn't there any more.", "record_gone", remedy);

/** The stored record an action changes, where no lookup shows it alone. */
async function storedRecord(db: FirebaseFirestore.Firestore,
  before: {record: string; id: string}, payload: Data): Promise<Data[]> {
  const fixed = !before.id.startsWith("$");
  const id = String(fixed ? before.id : payload[before.id.slice(1)] ?? "");
  const data = id && !id.includes("/") ?
    (await db.collection(before.record).doc(id).get()).data() : undefined;
  if (data) return [data];
  // What nobody has saved yet has no record, and the action checks that.
  if (fixed || payload.expectedRevision === 0) return [];
  throw gone("Check the id: search for the record again.");
}

async function recordsBefore({callables, db}: PreviewDeps,
  tool: AdminAgentTool, request: CallableRequest<unknown>, payload: Data):
  Promise<Data[]> {
  const {before} = tool;
  if (!before || before === "revision" || "none" in before) return [];
  if ("record" in before) return storedRecord(db, before, payload);
  const lookup = TOOLS_BY_ID.get(before.action);
  if (!lookup) throw new Error(`${tool.id} names no lookup.`);
  const id = before.find ? payload[before.find.slice(1)] : undefined;
  // Something new has no record yet.
  if (before.find && (id === null || id === undefined)) return [];
  const answers: Data[] = [];
  // One at a time: a batch shares the callable's own rate limit.
  for (const input of lookupInputs(before.input, payload)) {
    answers.push(await runTool(callables, lookup, request,
      {...Object.fromEntries(lookup.nulls.map((key) => [key, null])),
        ...input, ...lookup.fill}));
  }
  if (!before.find) return answers;
  const found = answers.flatMap((answer) => naming(answer, id));
  if (!found.length) throw gone(`Look it up again with ${lookup.name}.`);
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
  const text = key.replace(/Millis$|Minor$|Uid$|Id$/u, "")
    .replace(/([a-z0-9])([A-Z])/gu, "$1 $2").replace(/[_-]+/gu, " ")
    .toLowerCase().trim() || key;
  return text[0].toUpperCase() + text.slice(1);
};

function shown(key: string, value: unknown): string {
  if (value === null || value === "") {
    // A change that names no organizer reaches all of them.
    return key === "organizerId" ? "All organizers" : "None";
  }
  if (value instanceof Timestamp) return value.toDate().toISOString();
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

/** The longest request a person can be asked to check. */
export const MAX_ROWS = 200;
const NAMED = /^(?:organizerId|\w*Uid|uid)$/u;

/** Who an id in a request stands for, when somebody does. */
export type NameOf = (key: string, id: string) => Promise<string | null>;

/**
 * The whole request as a person reads it: every field the action takes, the
 * ones left out too, and names beside the ids of organizers and people.
 */
export async function requestRows(tool: AdminAgentTool, payload: Data,
  nameOf: NameOf): Promise<RequestRow[]> {
  const fields = Object.keys((tool.inputSchema.properties ?? {}) as Data);
  const rows = fields.map(async (field) => {
    if (!(field in payload)) return [{label: words(field), value: "Not given"}];
    const value = payload[field];
    const name = NAMED.test(field) && typeof value === "string" ?
      await nameOf(field, value) : null;
    return name ? [{label: words(field), value: `${name} (${value})`}] :
      rowsOf(value, [field]);
  });
  return (await Promise.all(rows)).flat();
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

/** Every value in a record by where it sits. */
function valuesAt(value: unknown, path: string[] = [],
  found = new Map<string, unknown>()): Map<string, unknown> {
  if (isRecord(value) && path.length < 8) {
    for (const [key, entry] of Object.entries(value)) {
      valuesAt(entry, [...path, key], found);
    }
  } else {
    found.set(path.join("."), value);
  }
  return found;
}

/** Wrappers an input has and the record doesn't. */
const WRAPPERS = /^(?:fields|patch|terms|settings)\./u;

/**
 * What the record says now, where the request would change it. A value counts
 * only at the same place in the record, so one field's old value is never
 * shown as another's.
 */
function currentValues(payload: Data, records: Data[]): string[] {
  // Records of a batch would each give the same field another value.
  if (records.length !== 1) return [];
  const now = [...valuesAt(records[0])];
  return [...valuesAt(payload)].flatMap(([at, next]) => {
    const names = [at, at.replace(WRAPPERS, "")];
    const same = names.map((name) => now.filter(([path]) =>
      path === name || path.endsWith(`.${name}`)))
      .find((matches) => matches.length > 0) ?? [];
    const nearest = Math.min(...same.map(([path]) => path.split(".").length));
    const closest = same.filter(([path]) =>
      path.split(".").length === nearest);
    if (closest.length !== 1) return [];
    const [[, value]] = closest;
    if (canonical(settled(value)) === canonical(next)) return [];
    const key = at.split(".").at(-1) ?? at;
    return [`${words(key)} is now ${
      rowsOf(value, [key]).map((row) => row.value).join(", ")}`];
  });
}

/** The first value under a name, looking no deeper than an answer nests. */
function factIn(value: unknown, name: string, depth = 0): unknown {
  if (!isRecord(value) || depth > 3) return undefined;
  if (name in value) return value[name];
  for (const entry of Object.values(value)) {
    const found = factIn(entry, name, depth + 1);
    if (found !== undefined) return found;
  }
  return undefined;
}

/** The facts an action names: whose bill it is, and how much. */
const factsOf = (tool: AdminAgentTool, records: Data[]): string[] => {
  const {before} = tool;
  if (!before || before === "revision" || !("show" in before)) return [];
  return records.flatMap((record) => (before.show ?? []).flatMap((name) => {
    const fact = factIn(record, name);
    return fact === undefined || fact === null ? [] :
      rowsOf(fact, [name]).map((row) => `${row.label}: ${row.value}`);
  }));
};

const LINES = 12;
/** What fits a summary, saying so when there is more. */
function clipped(lines: string[]): string[] {
  const kept = lines.length > LINES ? [...lines.slice(0, LINES - 1),
    `${lines.length - LINES + 1} more values would change`] : lines;
  return kept.map((line) =>
    line.length > 300 ? `${line.slice(0, 299)}…` : line);
}

/** "Prepare sending one bill. Read it first." → "Sending one bill". */
function titleOf(tool: AdminAgentTool): string {
  const text = tool.summary.split(". ")[0].replace(/\.$/u, "")
    .replace(/^Prepare (?:an? )?/u, "");
  return text[0].toUpperCase() + text.slice(1);
}

/** What a change to a stored record is measured by. */
function measured(tool: AdminAgentTool, records: Data[]): unknown {
  const {before} = tool;
  if (!before || before === "revision" || !("record" in before)) {
    return settled(records);
  }
  // The record holds more than a person sees; its revision covers the rest.
  return settled(records.map((record) => Object.fromEntries(
    ["revision", ...before.show].map((key) => [key, record[key] ?? null]))));
}

export async function previewTool(deps: PreviewDeps, tool: AdminAgentTool,
  request: CallableRequest<unknown>, payload: Data, nameOf: NameOf):
  Promise<AdminPreview> {
  const records = await recordsBefore(deps, tool, request, payload);
  // Nulls the door fills in for other operations change nothing here.
  const fields = Object.keys((tool.inputSchema.properties ?? {}) as Data);
  const asked = Object.fromEntries(Object.entries(payload)
    .filter(([key]) => fields.includes(key)));
  const [only] = records.length === 1 ? records : [];
  const organizerId = payload.organizerId ?? only?.organizerId;
  const name = (typeof organizerId === "string" ?
    await nameOf("organizerId", organizerId) : null) ?? nameIn(only);
  const headline = [titleOf(tool), ...(name ? [name] : [])].join(": ");
  const previewHash = createHash("sha256").update(canonical({id: tool.id,
    payload, records: measured(tool, records)})).digest("hex");
  return {previewHash, summary: {headline: headline.slice(0, 200),
    lines: clipped([...factsOf(tool, records),
      ...currentValues(asked, records)])}};
}
