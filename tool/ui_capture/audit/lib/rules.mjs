import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
export const defaultRulesPath = path.resolve(here, "../audit_rules.json");
export const rulesSchemaPath = path.resolve(here, "../audit_rules.schema.json");

/** The rules file, validated against its schema; throws with every problem. */
export function loadRules(file = defaultRulesPath) {
  const text = fs.readFileSync(file, "utf8");
  const rules = JSON.parse(text);
  const schema = JSON.parse(fs.readFileSync(rulesSchemaPath, "utf8"));
  const errors = validateSchema(rules, schema);
  if (errors.length) {
    throw new Error(`${file} does not match ${path.basename(rulesSchemaPath)}:\n- ${errors.join("\n- ")}`);
  }
  return {rules, sha256: crypto.createHash("sha256").update(text).digest("hex")};
}

/**
 * Validates `value` against the JSON Schema subset the rules schema uses:
 * type, enum, required, properties, additionalProperties, items, minItems,
 * minLength, minimum, maximum, exclusiveMinimum, pattern and local $ref.
 * Returns readable error strings; an empty list means valid.
 */
export function validateSchema(value, schema, root = schema, at = "$") {
  if (schema.$ref) return validateSchema(value, resolveRef(root, schema.$ref), root, at);
  const errors = [];
  if (schema.enum && !schema.enum.includes(value)) {
    errors.push(`${at} must be one of ${schema.enum.join(", ")}`);
    return errors;
  }
  if (schema.type && !typeMatches(value, schema.type)) {
    errors.push(`${at} must be ${schema.type}`);
    return errors;
  }
  if (typeof value === "number") {
    if (schema.minimum !== undefined && value < schema.minimum) errors.push(`${at} must be at least ${schema.minimum}`);
    if (schema.maximum !== undefined && value > schema.maximum) errors.push(`${at} must be at most ${schema.maximum}`);
    if (schema.exclusiveMinimum !== undefined && value <= schema.exclusiveMinimum) errors.push(`${at} must be above ${schema.exclusiveMinimum}`);
  }
  if (typeof value === "string") {
    if (schema.minLength !== undefined && value.length < schema.minLength) errors.push(`${at} must not be empty`);
    if (schema.pattern && !new RegExp(schema.pattern, "u").test(value)) errors.push(`${at} must match ${schema.pattern}`);
  }
  if (Array.isArray(value)) {
    if (schema.minItems !== undefined && value.length < schema.minItems) errors.push(`${at} needs at least ${schema.minItems} item(s)`);
    if (schema.items) value.forEach((item, i) => errors.push(...validateSchema(item, schema.items, root, `${at}[${i}]`)));
  }
  if (value && typeof value === "object" && !Array.isArray(value)) {
    for (const key of schema.required ?? []) {
      if (!(key in value)) errors.push(`${at}.${key} is required`);
    }
    for (const [key, item] of Object.entries(value)) {
      const sub = schema.properties?.[key];
      if (sub) errors.push(...validateSchema(item, sub, root, `${at}.${key}`));
      else if (schema.additionalProperties === false) errors.push(`${at}.${key} is not allowed`);
      else if (schema.additionalProperties && typeof schema.additionalProperties === "object") {
        errors.push(...validateSchema(item, schema.additionalProperties, root, `${at}.${key}`));
      }
    }
  }
  return errors;
}

function resolveRef(root, ref) {
  if (!ref.startsWith("#/")) throw new Error(`Only local $ref is supported: ${ref}`);
  return ref.slice(2).split("/").reduce((node, key) => node[key], root);
}

function typeMatches(value, type) {
  switch (type) {
    case "object": return value !== null && typeof value === "object" && !Array.isArray(value);
    case "array": return Array.isArray(value);
    case "string": return typeof value === "string";
    case "number": return typeof value === "number" && Number.isFinite(value);
    case "integer": return Number.isInteger(value);
    case "boolean": return typeof value === "boolean";
    default: throw new Error(`Unsupported schema type ${type}`);
  }
}
