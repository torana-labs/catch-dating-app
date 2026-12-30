import type {ValidateFunction} from "ajv";
import {Timestamp} from "firebase-admin/firestore";
import {contractSchema, contractValidator, storedKinds} from
  "./contractTestValidators";

type Schema = Record<string, unknown>;
type Fields = Record<string, unknown>;

/**
 * A record of one kind as code would have stored it: the fields a test cares
 * about, plus a plain value for each other field the contract requires. It
 * fails when the given fields themselves break the contract, so a test can't
 * rest on a record that could never exist.
 * @param {string} kind The contract's name, such as "MatchDocument".
 * @param {object} fields What the test cares about.
 * @return {object} A record that fits its contract.
 */
export function storedRecord<T extends object>(kind: string, fields: T):
  T & Fields {
  const validate = contractValidator(kind);
  const record = complete(fields as Fields, contractSchema(kind), validate) as
    T & Fields;
  if (!validate(record)) {
    throw new Error(`This ${kind} can't be stored: ` + (validate.errors ?? [])
      .map(({instancePath, message, params}) =>
        `${instancePath || "/"} ${message} ${JSON.stringify(params)}`)
      .join("; "));
  }
  return record;
}

/**
 * What an in-memory Firestore starts from: each record as given, plus a plain
 * value for every field its contract requires and the test left out. A field
 * the test did set stays as it is, even a wrong one, so a test about a damaged
 * record sets a wrong value instead of leaving one out.
 * @param {string} path The record's path, which says its kind.
 * @param {object} data What the test cares about.
 * @return {object} The seeded record.
 */
export function seededRecord<T extends object>(path: string, data: T):
  T & Fields {
  const records = storedKinds(path).map((name) => {
    const schema = contractSchema(name);
    const validate = contractValidator(name);
    const idField = schema["x-document-id-field"];
    const known = typeof idField === "string" && !(idField in data) &&
      ((schema.required ?? []) as string[]).includes(idField) ?
      {...data, [idField]: path.split("/").at(-1)} : data;
    const record = complete(known as Fields, schema, validate);
    return {record, fits: validate(record)};
  });
  // Where several kinds share a collection, only a record that fits one of
  // them says which it is.
  const found = records.length === 1 ? records[0] :
    records.find(({fits}) => fits);
  return (found?.record ?? data) as T & Fields;
}

/** Completes every record of a test's own store, in place, before it is used. */
export function seededRecords<V>(records: Map<string, V>): Map<string, V>;
export function seededRecords<T extends object>(records: T): T;
export function seededRecords(records: object): object {
  if (records instanceof Map) {
    for (const [path, data] of records) {
      records.set(path, seededRecord(path, data));
    }
    return records;
  }
  const store = records as Record<string, object | undefined>;
  for (const [path, data] of Object.entries(store)) {
    if (data) store[path] = seededRecord(path, data);
  }
  return records;
}

/**
 * Adds what the contract requires and the caller left out, including fields
 * that only some records need, such as an end time once an event is published.
 * Only added fields are ever changed; given ones stay as they are.
 */
function complete(fields: Fields, schema: Schema,
  validate: ValidateFunction<unknown>): Fields {
  const added = new Set<string>();
  const record = fill(fields, schema, "", added) as Fields;
  for (let round = 0; round < 6 && !validate(record); round++) {
    const errors = validate.errors ?? [];
    let changed = false;
    for (const {keyword, instancePath, schemaPath, params} of errors) {
      if (/\/(anyOf|oneOf|not|if)\//.test(schemaPath)) continue;
      const rule = at(schema, schemaPath.split("/").slice(1, -1)) as Schema;
      const missing = keyword === "required" ?
        String(params.missingProperty) : null;
      const target = missing ? `${instancePath}/${missing}` : instancePath;
      const keys = target.split("/").slice(1);
      const parent = at(record, keys.slice(0, -1));
      const key = keys.at(-1);
      if (!key || !isPlain(parent) ||
        (missing ? key in parent : !added.has(target))) continue;
      const narrower = missing ?
        ((rule.properties ?? {}) as Record<string, Schema>)[missing] : rule;
      const plain = keys.reduce<Schema>((from, name) =>
        ((from.properties ?? {}) as Record<string, Schema>)[name] ?? {}, schema);
      parent[key] = sample({...plain, ...narrower}, target, added);
      added.add(target);
      changed = true;
    }
    if (!changed) break;
  }
  return record;
}

/** Adds the required fields that are missing, at every depth given. */
function fill(value: unknown, schema: Schema, path: string,
  added: Set<string>): unknown {
  if (isTime(schema)) return time(value);
  if (Array.isArray(value) && isPlain(schema.items)) {
    const items = schema.items;
    return value.map((item, index) =>
      fill(item, items, `${path}/${index}`, added));
  }
  if (!isPlain(value) || !isPlain(schema.properties)) return value;
  const properties = schema.properties as Record<string, Schema>;
  const result: Fields = {};
  for (const [key, inner] of Object.entries(value)) {
    result[key] = properties[key] ?
      fill(inner, properties[key], `${path}/${key}`, added) : inner;
  }
  for (const key of (schema.required ?? []) as string[]) {
    if (key in result) continue;
    added.add(`${path}/${key}`);
    result[key] = sample(properties[key] ?? {}, `${path}/${key}`, added);
  }
  return result;
}

function isTime(schema: Schema): boolean {
  if (isPlain(schema.properties)) return "_seconds" in schema.properties;
  return ((schema.anyOf ?? schema.oneOf ?? []) as Schema[]).some(isTime);
}

/** A test's stand-in for a stored time, as the live Timestamp a read returns. */
function time(value: unknown): unknown {
  if (value instanceof Timestamp) return value;
  if (value instanceof Date) return Timestamp.fromDate(value);
  const given = value as {toMillis?: () => number; toDate?: () => Date;
    seconds?: number; nanoseconds?: number} | null | undefined;
  if (typeof given?.toMillis === "function") {
    return Timestamp.fromMillis(given.toMillis());
  }
  if (typeof given?.toDate === "function") {
    return Timestamp.fromDate(given.toDate());
  }
  return typeof given?.seconds === "number" ?
    new Timestamp(given.seconds, given.nanoseconds ?? 0) : value;
}

/** The plainest value a schema allows: null, zero, empty, the first choice. */
function sample(schema: Schema, path: string, added: Set<string>): unknown {
  if ("const" in schema) return schema.const;
  if ("default" in schema) return schema.default;
  const types = [schema.type].flat();
  const notNull = (schema.not as Schema | undefined)?.type === "null" ||
    (typeof schema.type === "string" && schema.type !== "null");
  const choices = (schema.anyOf ?? schema.oneOf) as Schema[] | undefined;
  if (!notNull && (types.includes("null") ||
    (schema.enum as unknown[])?.includes(null) ||
    choices?.some(({type}) => [type].flat().includes("null")))) return null;
  if (schema.enum) {
    return (schema.enum as unknown[]).find((choice) => choice !== null);
  }
  const choice = choices?.find(({type}) => type !== "null");
  if (choice) return sample(choice, path, added);
  switch (types.find((type) => type !== "null")) {
  case "string": return text(schema);
  case "integer":
  case "number": return Math.max(0, Number(schema.minimum ?? 0),
    Number(schema.exclusiveMinimum ?? -1) + 1);
  case "boolean": return false;
  case "array": return Array.from({length: Number(schema.minItems ?? 0)},
    (_, index) => sample((schema.items ?? {}) as Schema, `${path}/${index}`,
      added));
  }
  if (isTime(schema)) {
    return Timestamp.fromMillis(1_700_000_000_000);
  }
  return fill({}, schema, path, added);
}

function text(schema: Schema): string {
  if (schema.format === "date-time") return "2026-01-01T00:00:00.000Z";
  if (schema.format === "date") return "2026-01-01";
  if (schema.format === "uri") return "https://example.com/";
  if (schema.format === "email") return "guest@example.com";
  const guesses = ["", "x", "0", "2026-01-01", "09:00", "+910000000000",
    "INR", "in", "in-mumbai", "a".repeat(64), "0".repeat(64), "a".repeat(40),
    "Asia/Kolkata", "2026-01-01T00:00:00.000Z", "https://example.com/"];
  const min = Number(schema.minLength ?? 0);
  const pattern = new RegExp(String(schema.pattern ?? ""), "u");
  return [...guesses, "x".repeat(min)].find((guess) =>
    guess.length >= min && pattern.test(guess) &&
    guess.length <= Number(schema.maxLength ?? Infinity)) ?? "";
}

/** What stands at a path of keys inside a record or a schema. */
function at(value: unknown, keys: string[]): unknown {
  return keys.reduce((inner, key) =>
    (inner as Fields | undefined)?.[decodeURIComponent(key)], value);
}

function isPlain(value: unknown): value is Fields {
  return typeof value === "object" && value !== null &&
    Object.getPrototypeOf(value) === Object.prototype;
}
