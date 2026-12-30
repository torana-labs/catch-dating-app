import {Timestamp} from "firebase-admin/firestore";
import {contractSchema, contractValidator} from "./contractTestValidators";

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
  const schema = contractSchema(kind);
  const record = fill(fields as Fields, schema, schema) as T & Fields;
  const validate = contractValidator(kind);
  if (!validate(record)) {
    throw new Error(`This ${kind} can't be stored: ` + (validate.errors ?? [])
      .map(({instancePath, message, params}) =>
        `${instancePath || "/"} ${message} ${JSON.stringify(params)}`)
      .join("; "));
  }
  return record;
}

/** Adds the required fields that are missing, at every depth given. */
function fill(value: unknown, schema: Schema, root: Schema): unknown {
  const found = resolve(schema, root);
  if (!isPlain(value) || !isPlain(found.properties)) return value;
  const properties = found.properties as Record<string, Schema>;
  const result: Fields = {};
  for (const [key, inner] of Object.entries(value)) {
    result[key] = properties[key] ? fill(inner, properties[key], root) : inner;
  }
  for (const key of (found.required ?? []) as string[]) {
    if (!(key in result)) result[key] = sample(properties[key] ?? {}, root);
  }
  return result;
}

/** The plainest value a schema allows: null, zero, empty, the first choice. */
function sample(given: Schema, root: Schema): unknown {
  const schema = resolve(given, root);
  if ("const" in schema) return schema.const;
  if ("default" in schema) return schema.default;
  const types = [schema.type].flat();
  const choices = (schema.anyOf ?? schema.oneOf) as Schema[] | undefined;
  if (types.includes("null") || (schema.enum as unknown[])?.includes(null) ||
    choices?.some((choice) => resolve(choice, root).type === "null")) {
    return null;
  }
  if (schema.enum) return (schema.enum as unknown[])[0];
  if (choices) return sample(choices[0], root);
  switch (types[0]) {
  case "string": return text(schema);
  case "integer":
  case "number": return Math.max(0, Number(schema.minimum ?? 0),
    Number(schema.exclusiveMinimum ?? -1) + 1);
  case "boolean": return false;
  case "array": return Array.from({length: Number(schema.minItems ?? 0)},
    () => sample((schema.items ?? {}) as Schema, root));
  }
  if (isPlain(schema.properties) && "_seconds" in schema.properties) {
    return Timestamp.fromMillis(1_700_000_000_000);
  }
  return fill({}, schema, root);
}

function text(schema: Schema): string {
  if (schema.format === "date-time") return "2026-01-01T00:00:00.000Z";
  if (schema.format === "date") return "2026-01-01";
  if (schema.format === "uri") return "https://example.com/";
  if (schema.format === "email") return "guest@example.com";
  const guesses = ["", "x", "0", "2026-01-01", "09:00", "+910000000000",
    "INR", "in", "a".repeat(64), "0".repeat(64), "a".repeat(40),
    "Asia/Kolkata", "2026-01-01T00:00:00.000Z", "https://example.com/"];
  const min = Number(schema.minLength ?? 0);
  const pattern = new RegExp(String(schema.pattern ?? ""), "u");
  return [...guesses, "x".repeat(min)].find((guess) =>
    guess.length >= min && pattern.test(guess) &&
    guess.length <= Number(schema.maxLength ?? Infinity)) ?? "";
}

function resolve(schema: Schema, root: Schema): Schema {
  if (typeof schema.$ref !== "string") return schema;
  return resolve(schema.$ref.split("/").slice(1).reduce((at: Schema, part) =>
    at[part] as Schema, root), root);
}

function isPlain(value: unknown): value is Fields {
  return typeof value === "object" && value !== null &&
    Object.getPrototypeOf(value) === Object.prototype;
}
