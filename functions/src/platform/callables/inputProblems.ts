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
  const all = closestShape(errors ?? []);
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

const CHOICE = /\/(?:anyOf|oneOf)\/(\d+)/gu;

/**
 * An input may allow several shapes, and Ajv lists what is wrong with each.
 * Only the shape the input is closest to says anything useful.
 */
function closestShape(errors: readonly ErrorObject[]): ErrorObject[] {
  const choices = new Map<string, Map<string, number>>();
  const shapesOf = (error: ErrorObject) =>
    [...error.schemaPath.matchAll(CHOICE)].map((match) => ({
      choice: error.schemaPath.slice(0, match.index), shape: match[1],
      // The input isn't this kind of thing at all: the furthest it can be.
      off: error.schemaPath.slice(match.index + match[0].length) === "/type" ?
        100 : 1}));
  for (const error of errors) {
    for (const {choice, shape, off} of shapesOf(error)) {
      const counts = choices.get(choice) ?? new Map<string, number>();
      choices.set(choice, counts.set(shape, (counts.get(shape) ?? 0) + off));
    }
  }
  const closest = new Map([...choices].map(([choice, counts]) => [choice,
    [...counts].sort(([, a], [, b]) => a - b)[0][0]]));
  return errors.filter((error) => shapesOf(error).every(({choice, shape}) =>
    closest.get(choice) === shape));
}
