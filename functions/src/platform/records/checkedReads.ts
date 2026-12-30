import {HttpsError} from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";
import type {ErrorObject, ValidateFunction} from "ajv";
import {lazyValidator} from "../generated/schemaValidationRuntime";

/**
 * Reads stored records through the contract of their kind, so a type is
 * something checked and not something hoped for. Pass the generated validator
 * of that kind (platform/generated/validators), one import each.
 *
 * Fields a contract doesn't know are allowed here: while a release rolls out,
 * an older Function reads what a newer one wrote. Writes still refuse them.
 */

/** A stored record as read, or as a trigger hands it over. */
interface Snapshot {
  ref?: {path: string};
  data(): FirebaseFirestore.DocumentData | undefined;
}
type Schema = Record<string, unknown>;

/**
 * A contract's type as Firestore hands it back: contracts describe a time the
 * way it is serialized, and a read returns a live Timestamp.
 */
export type Stored<T> =
  T extends {_seconds: number; _nanoseconds: number} ?
    FirebaseFirestore.Timestamp :
    T extends FirebaseFirestore.Timestamp ? T :
      T extends object ? {[K in keyof T]: Stored<T[K]>} : T;

/** A stored record that breaks its contract. Its message is for people. */
export class BrokenRecordError extends HttpsError {
  constructor() {
    super("failed-precondition",
      "Something saved here is damaged, so we stopped. Contact support.");
  }
}

/** The record, which the caller can't go on without. */
export function readRecord<T>(snap: Snapshot, validate: ValidateFunction<T>):
  Stored<T> {
  const data = readRecordIfAny(snap, validate);
  if (data === undefined) {
    logger.warn("Record missing", {path: snap.ref?.path});
    throw new HttpsError("not-found",
      "We couldn't find that. It may have been removed.");
  }
  return data;
}

/**
 * The record, or undefined when there is none. A broken record is refused and
 * never reads as missing: a stop or a refund that can't be read still counts.
 */
export function readRecordIfAny<T>(snap: Snapshot | null | undefined,
  validate: ValidateFunction<T>): Stored<T> | undefined {
  const data = snap?.data();
  if (data === undefined) return undefined;
  if (matches(data, validate)) return data;
  logBroken(snap as Snapshot, validate);
  throw new BrokenRecordError();
}

/**
 * The records of a list or a scheduled job, without the broken ones, which
 * are logged. Not for money, access or safety: there a record left out would
 * read as "none", so use readRecordIfAny.
 */
export function readRecords<T, S extends Snapshot>(snaps: readonly S[],
  validate: ValidateFunction<T>): {snap: S; data: Stored<T>}[] {
  return snaps.flatMap((snap) => {
    const data = snap.data();
    if (data === undefined) return [];
    if (matches(data, validate)) return [{snap, data}];
    logBroken(snap, validate);
    return [];
  });
}

/**
 * A copy that its reader is about to write anew from the source, or null when
 * there is none or it is broken: refusing a broken copy would keep it broken.
 * Not for a copy that adds up over time, whose earlier value matters.
 */
export function readCopy<T>(snap: Snapshot | null | undefined,
  validate: ValidateFunction<T>): Stored<T> | null {
  return snap ? readRecords([snap], validate)[0]?.data ?? null : null;
}

/**
 * One record of a list whose others must not wait for it, or null when there
 * is none or it is broken, which is logged. The same limits as readRecords:
 * where money, access or safety turns on it, refuse that one with a null
 * check, or use readRecordIfAny.
 */
export function readListed<T>(snap: Snapshot | null | undefined,
  validate: ValidateFunction<T>): Stored<T> | null {
  return readCopy(snap, validate);
}

/**
 * Runs one item of a job that serves many, giving null when a broken record
 * refused it: the rest go on, and the item is tried again next time. The read
 * that refused has logged the record.
 */
export async function unlessBroken<T>(work: () => Promise<T>):
  Promise<T | null> {
  try {
    return await work();
  } catch (error) {
    if (error instanceof BrokenRecordError) return null;
    throw error;
  }
}

/**
 * What a record was before the change a trigger runs for. It is only compared
 * with what the record is now, so a broken one is logged and handed over:
 * reading it as absent would make repairing a record look like creating it,
 * and send its messages again. Undefined when the record is new.
 */
export function readBefore<T>(snap: Snapshot | null | undefined,
  validate: ValidateFunction<T>): Stored<T> | undefined {
  const data = snap?.data();
  if (!snap || data === undefined) return undefined;
  if (!matches(data, validate)) logBroken(snap, validate);
  return data as Stored<T>;
}

/**
 * The record as it is stored, checked against nothing. Only for deleting,
 * erasing, taking down or repairing records, where a broken one must still be
 * dealt with. Treat every field as possibly missing or wrong.
 */
export function readUncheckedRecord<T>(snap: Snapshot | null | undefined):
  Partial<T> | undefined {
  return snap?.data() as Partial<T> | undefined;
}

/**
 * What a query with `select` returned: the chosen fields are checked and the
 * rest are simply not there. A broken one is left out and logged.
 */
export function readRecordParts<S extends Snapshot, T>(snaps: readonly S[],
  validate: ValidateFunction<T>): {snap: S; data: Partial<Stored<T>>}[] {
  return readRecords(snaps, partOf(validate) as ValidateFunction<Partial<T>>)
    .map(({snap, data}) => ({snap, data: data as Partial<Stored<T>>}));
}

const parts = new WeakMap<ValidateFunction, ValidateFunction>();

function partOf(validate: ValidateFunction): ValidateFunction {
  let found = parts.get(validate);
  if (!found) {
    found = lazyValidator(withoutRequirements(validate.schema) as Schema);
    parts.set(validate, found);
  }
  return found;
}

/** The same schema, asking for no field and tying none to another. */
function withoutRequirements(schema: unknown): unknown {
  if (Array.isArray(schema)) return schema.map(withoutRequirements);
  if (typeof schema !== "object" || schema === null) return schema;
  return Object.fromEntries(Object.entries(schema)
    .filter(([key, value]) => !(NEEDS_WHOLE.has(key) &&
      (key !== "required" || Array.isArray(value))) && key !== "$id")
    .map(([key, value]) => [key, SCHEMA_MAPS.has(key) ?
      Object.fromEntries(Object.entries(value as Schema)
        .map(([name, inner]) => [name, withoutRequirements(inner)])) :
      SCHEMA_VALUES.has(key) ? withoutRequirements(value) : value]));
}

const NEEDS_WHOLE = new Set(["required", "minProperties", "dependencies",
  "dependentRequired", "dependentSchemas", "if", "then", "else", "not",
  "allOf"]);

const tolerant = new WeakMap<ValidateFunction, ValidateFunction>();

function matches<T>(data: unknown, validate: ValidateFunction<T>): data is Stored<T> {
  if (validate(data)) return true;
  // Only now is it worth asking whether unknown fields are all that's wrong.
  return tolerantOf(validate)(data);
}

function tolerantOf(validate: ValidateFunction): ValidateFunction {
  let found = tolerant.get(validate);
  if (!found) {
    found = lazyValidator(allowingUnknownFields(
      validate.schema as Schema) as Schema);
    tolerant.set(validate, found);
  }
  return found;
}

const SCHEMA_MAPS = new Set(["properties", "patternProperties", "definitions",
  "$defs", "dependentSchemas"]);
const SCHEMA_VALUES = new Set(["items", "additionalItems", "contains",
  "additionalProperties", "propertyNames", "then", "else", "allOf", "anyOf",
  "oneOf", "prefixItems"]);

/** The same schema without its refusals of fields it doesn't name. */
function allowingUnknownFields(schema: unknown): unknown {
  if (Array.isArray(schema)) return schema.map(allowingUnknownFields);
  if (typeof schema !== "object" || schema === null) return schema;
  const result: Schema = {};
  for (const [key, value] of Object.entries(schema)) {
    if (key === "$id") continue;
    if ((key === "additionalProperties" ||
        key === "unevaluatedProperties") && value === false) continue;
    if (SCHEMA_MAPS.has(key)) {
      result[key] = Object.fromEntries(Object.entries(value as Schema)
        .map(([name, inner]) => [name, allowingUnknownFields(inner)]));
    } else if (SCHEMA_VALUES.has(key)) {
      // Variants told apart only by which fields they allow can now both fit.
      result[key === "oneOf" && !("anyOf" in schema) ?
        "anyOf" : key] = allowingUnknownFields(value);
    } else {
      result[key] = value;
    }
  }
  return result;
}

/** Logs which record broke and which fields, never what they hold. */
function logBroken(snap: Snapshot, validate: ValidateFunction): void {
  const errors = tolerantOf(validate).errors ?? [];
  logger.error("Record breaks its contract", {
    path: snap.ref?.path,
    fields: [...new Set(errors.map(fieldOf))].slice(0, 20),
  });
}

/** The top-level field only: deeper names can be map keys, such as an id. */
function fieldOf({instancePath, keyword, params}: ErrorObject): string {
  const field = instancePath.split("/")[1] ?? (keyword === "required" ?
    (params as {missingProperty: string}).missingProperty : "record");
  return `${field}: ${keyword}`;
}
