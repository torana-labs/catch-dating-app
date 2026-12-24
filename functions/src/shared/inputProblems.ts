import type {ErrorObject} from "ajv";

/** The two ways a schema says that text can't be blank. */
const isBlank = (error: ErrorObject) => (error.keyword === "minLength" &&
  error.params.limit === 1) || (error.keyword === "pattern" &&
  error.params.pattern === "\\S");

/** Says nothing about which field to change. */
const EMPTY = new Set(["if", "anyOf", "oneOf"]);

/**
 * What is wrong with an input, as "month is required; note must be string".
 * Shared by the callables and the agent doors, so an agent reads field names
 * and never a schema path.
 */
export function inputProblems(errors: readonly ErrorObject[] | null |
  undefined, most = 5): string {
  const all = errors ?? [];
  const named = all.filter((error) => !EMPTY.has(error.keyword));
  const problems = new Set((named.length ? named : all).map((error) => {
    const at = error.instancePath.slice(1).replace(/\//gu, ".");
    if (error.keyword === "required") {
      const field = String(error.params.missingProperty);
      return `${at ? `${at}.` : ""}${field} is required`;
    }
    return `${at || "The input"} ${
      error.keyword === "additionalProperties" ?
        `has no field ${error.params.additionalProperty}` :
        isBlank(error) ? "can't be empty" : error.message}`;
  }));
  return [...problems].slice(0, most).join("; ");
}
