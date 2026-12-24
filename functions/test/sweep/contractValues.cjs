"use strict";

// Builds values that satisfy a JSON Schema contract, for callable inputs and
// for stored records. Values are the same on every run. A field named like an
// id points at the one record of that kind in the sweep's world, so an input
// built here reaches real records instead of stopping at "not found".

const Ajv = require("ajv").default ?? require("ajv");
const addFormats = require("ajv-formats").default ?? require("ajv-formats");

const ajv = new Ajv({allErrors: true, strict: false});
addFormats(ajv);
const compiled = new WeakMap();

/** Whether [value] satisfies [schema]; returns the failures, or none. */
function failures(schema, value) {
  if (!compiled.has(schema)) {
    const {$id: _id, ...anonymous} = schema;
    compiled.set(schema, ajv.compile(anonymous));
  }
  const validate = compiled.get(schema);
  return validate(value) ? [] : validate.errors.slice();
}

/** One string matching [pattern], as close to [length] characters as it allows. */
function sampleOf(pattern, length = 0) {
  const source = pattern.replace(/^\^/u, "").replace(/\$$/u, "");
  let at = 0;
  const peek = () => source[at];
  const classChars = () => {
    // Reads "[...]" and returns one character it admits.
    at += 1;
    const negated = peek() === "^";
    if (negated) at += 1;
    const members = [];
    for (let first = true; first || peek() !== "]"; first = false) {
      if (peek() === "\\") {
        const code = source[at + 1];
        if (code === "u") {
          members.push([String.fromCharCode(parseInt(source.slice(at + 2, at + 6), 16))]);
          at += 6;
          continue;
        }
        members.push({d: ["0", "9"], w: ["a", "z"], s: [" "]}[code] ?? [code]);
        at += 2;
        continue;
      }
      if (source[at + 1] === "-" && source[at + 2] !== "]") {
        members.push([source[at], source[at + 2]]);
        at += 3;
      } else {
        members.push([source[at]]);
        at += 1;
      }
    }
    at += 1;
    if (!negated) {
      const span = members.find((member) => member[0] === "a") ??
        members.find((member) => member[0] === "A") ?? members[0];
      return span[0];
    }
    const admits = (char) => !members.some(([from, to = from]) => char >= from && char <= to);
    return ["a", "1", "-", " "].find(admits) ?? "~";
  };
  const alternatives = () => {
    const options = [sequence()];
    while (peek() === "|") {
      at += 1;
      options.push(sequence());
    }
    return options;
  };
  const sequence = () => {
    const parts = [];
    while (at < source.length && peek() !== ")" && peek() !== "|") {
      let make;
      const char = peek();
      if (char === "(") {
        at += 1;
        let zeroWidth = false;
        if (peek() === "?") {
          zeroWidth = source[at + 1] !== ":";
          at += 2;
          if (zeroWidth && source[at - 1] === "<") at += 1;
        }
        const options = alternatives();
        at += 1;
        make = zeroWidth ? () => "" : (count) => options[0](count);
      } else if (char === "[") {
        const picked = classChars();
        make = () => picked;
      } else if (char === "\\") {
        const code = source[at + 1];
        at += 2;
        const picked = {d: "1", w: "a", s: " ", S: "a", D: "a", W: "-", b: ""}[code] ?? code;
        make = () => picked;
      } else {
        at += 1;
        make = () => char === "." ? "a" : char === "^" || char === "$" ? "" : char;
      }
      let least = 1;
      let most = 1;
      if (peek() === "*") [least, most] = [0, Infinity];
      else if (peek() === "+") [least, most] = [1, Infinity];
      else if (peek() === "?") [least, most] = [0, 1];
      if (peek() === "*" || peek() === "+" || peek() === "?") {
        at += 1;
        if (peek() === "?") at += 1;
      } else if (peek() === "{") {
        const end = source.indexOf("}", at);
        const [low, high] = source.slice(at + 1, end).split(",");
        least = Number(low);
        most = high === undefined ? least : high === "" ? Infinity : Number(high);
        at = end + 1;
      }
      parts.push({make, least, most});
    }
    return (extra) => {
      let spare = extra;
      return parts.map(({make, least, most}) => {
        const grown = Math.min(most, least + spare);
        spare -= grown - least;
        return Array.from({length: grown}, () => make(0)).join("");
      }).join("");
    };
  };
  const make = alternatives()[0];
  const shortest = make(0);
  const value = shortest.length >= length ? shortest : make(length - shortest.length);
  return value || make(1);
}

/** Reads a local or already inlined `$ref`. */
function follow(schema, root) {
  let current = schema;
  for (let step = 0; current?.$ref && step < 20; step += 1) {
    if (!current.$ref.startsWith("#")) break;
    const {$ref, ...rest} = current;
    const target = $ref.slice(1).split("/").filter(Boolean)
      .reduce((node, key) => node?.[key.replace(/~1/gu, "/").replace(/~0/gu, "~")], root);
    current = {...target, ...rest};
  }
  return current ?? {};
}

const mergeSchemas = (base, extra) => ({...base, ...extra,
  properties: {...base.properties, ...Object.fromEntries(Object.entries(extra.properties ?? {})
    .map(([key, value]) => [key, typeof value === "object" && typeof base.properties?.[key] === "object" ?
      {...base.properties[key], ...value} : base.properties?.[key] ?? value]))},
  required: [...new Set([...(base.required ?? []), ...(extra.required ?? [])])]});

/** Words for a record that is over, taken back or in trouble. */
const ENDED = /delet|hidden|cancel|revok|archiv|merged|withdr|suspend|expired|consum|closed|remov|complet|fail|block|disab|resolv|dismiss|retir|paus|suppress|reject|declin|reversed|refund|superse|purg|tombstone|lost|stopped|unavailable|invalid|error/iu;

const USUAL_NUMBERS = [[/^minAge$/iu, 21], [/^maxAge$/iu, 60], [/capacity|limit|^max/iu, 40],
  [/(?:price|amount).*(?:paise|minor)$|^(?:price|amount)/iu, 50000], [/latitude|lat$/iu, 22], [/longitude|lng$/iu, 75],
  [/(?:Count|Used|Sent|Attempts)$/u, 0], [/minutes$/iu, 60], [/hours$/iu, 24], [/days$/iu, 7], [/seconds$/iu, 60]];

const PREFERRED = ["index, follow", "index", "active", "published", "open", "public", "confirmed", "approved", "event", "INR", "IN", "en"];

/**
 * @param {object} options
 *   bind(name, schema, path): a chosen value for a field, or undefined.
 *   optional: "all", "none", or a Set of top-level optional names to include.
 *   now: the clock dates are written around.
 *   branch: which alternative of a top-level oneOf/anyOf to build.
 */
function build(rootSchema, options = {}) {
  const {bind = () => undefined, optional = "none", now = new Date(), branch = 0} = options;
  const timestamp = options.timestamp ?? ((date) => ({_seconds: Math.floor(date.getTime() / 1000), _nanoseconds: 0}));
  // Whether a stay crosses midnight must not depend on when the sweep runs:
  // everything ahead starts at the same time of day, 19:00 in India.
  const DAY = 86400000;
  const EVENING = 13.5 * 3600000;
  const evening = Math.ceil((now.getTime() - EVENING) / DAY) * DAY + EVENING;
  const ahead = (days) => new Date(evening + days * DAY);
  const wants = (name, depth) => optional === "all" ? depth < 5 :
    optional instanceof Set ? depth === 0 && optional.has(name) : false;

  function stringOf(schema, name) {
    const {minLength = 0, maxLength = Infinity} = schema;
    const start = /(?:start|begin|from)/iu.test(name);
    const end = /(?:end|until|expire|close|to$|before)/iu.test(name);
    const moment = end ? ahead(5.125) : start ? ahead(5) : now;
    if (schema.format === "date-time") return moment.toISOString();
    if (schema.format === "date") return moment.toISOString().slice(0, 10);
    if (schema.format === "email" || (/email$/iu.test(name) && !schema.pattern)) return "guest@example.com";
    if (schema.format === "uri" || schema.format === "url") return "https://example.com/page";
    if (schema.pattern) {
      const day = now.toISOString();
      // An id made of today's date would point at another record tomorrow.
      const dates = /Id$/u.test(name) ? [] : [day.slice(0, 10), day.slice(0, 7), day];
      const known = ["https://example.com/page", "https://www.linkedin.com/in/sample-guest", "example.com", "guest@example.com", "+919800000001", ...dates, "INR", "IN",
        "sweep-value-00000001"].find((text) => new RegExp(schema.pattern, "u").test(text) &&
          text.length >= minLength && text.length <= maxLength);
      return known ?? sampleOf(schema.pattern, minLength);
    }
    const text = /url|link|href/iu.test(name) ? "https://example.com/page" :
      /phone/iu.test(name) ? "+919800000001" : `Sample ${name || "text"}`;
    return text.padEnd(minLength, "a").slice(0, Math.min(maxLength, Math.max(minLength, 60)));
  }

  function numberOf(schema, name) {
    const low = schema.minimum ?? (schema.exclusiveMinimum !== undefined ? schema.exclusiveMinimum + 1 : undefined);
    const high = schema.maximum ?? (schema.exclusiveMaximum !== undefined ? schema.exclusiveMaximum - 1 : undefined);
    if (/(?:Millis|AtMs)$/u.test(name) && !(high < 1e12)) {
      return (/(?:end|expire|until|close)/iu.test(name) ? ahead(5.125) :
        /start/iu.test(name) ? ahead(5) : now).getTime();
    }
    const step = schema.multipleOf ?? 1;
    // Room to spare: a full event or an age band of one refuses everybody.
    const usual = USUAL_NUMBERS.find(([pattern]) => pattern.test(name))?.[1] ?? 1;
    const value = Math.max(low ?? usual, Math.min(high ?? usual, usual));
    return schema.multipleOf ? Math.ceil(value / step) * step : value;
  }

  function make(input, name, path, depth) {
    if (depth > 14) return null;
    let schema = follow(input, rootSchema);
    const bound = bind(name, schema, path);
    if (bound !== undefined && failures({...schema, definitions: rootSchema.definitions}, bound).length === 0) return bound;
    if (schema["x-firestore-type"] === "timestamp" && !(ENDED.test(name) && [schema.type].flat().includes("null"))) {
      return timestamp(/end|expire|close|until/iu.test(name) ? ahead(5.125) : /start|due/iu.test(name) ? ahead(5) :
        new Date(now.getTime() - 3600000));
    }
    if ("const" in schema) return schema.const;
    if (schema.enum) return PREFERRED.find((value) => schema.enum.includes(value)) ??
      schema.enum.find((value) => value !== null && !ENDED.test(String(value))) ?? schema.enum.find((value) => value !== null) ?? null;
    for (const part of schema.allOf ?? []) {
      const resolved = follow(part, rootSchema);
      if (!resolved.if) schema = mergeSchemas(schema, resolved);
    }
    const choices = schema.oneOf ?? schema.anyOf;
    // A healthy record: nothing about it has ended.
    if (depth && ENDED.test(name) && ([schema.type].flat().includes("null") ||
        choices?.some((choice) => follow(choice, rootSchema).type === "null"))) return null;
    if (choices) {
      // allOf is merged in above; keeping it would bring these choices back.
      const {oneOf: _one, anyOf: _any, allOf: _all, ...rest} = schema;
      const options = choices.map((choice) => follow(choice, rootSchema));
      const real = options.filter((choice) => choice.type !== "null");
      const list = real.length ? real : options;
      return make(mergeSchemas(rest, list[depth === 0 ? branch % list.length : 0]), name, path, depth);
    }
    const types = [schema.type].flat().filter(Boolean);
    const type = types.find((entry) => entry !== "null") ?? types[0] ?? (schema.properties ? "object" : "string");
    if (type === "null") return null;
    if (type === "boolean") return !(ENDED.test(name) || /synthetic|required$|^requires|dryRun|cleared?$/iu.test(name));
    if (type === "integer" || type === "number") return numberOf(schema, name);
    if (type === "string") return stringOf(schema, name);
    if (type === "array") {
      const count = Math.max(schema.minItems ?? 0, optional === "all" && depth < 5 ? 1 : 0);
      const singular = name.replace(/ies$/u, "y").replace(/s$/u, "");
      const items = Array.isArray(schema.items) ? schema.items : null;
      const list = Array.from({length: items ? items.length : count}, (_, index) =>
        make(items ? items[index] : schema.items ?? {}, singular, [...path, index], depth + 1));
      if (!schema.uniqueItems) return list;
      const allowed = follow(schema.items ?? {}, rootSchema).enum;
      return list.map((value, index) => allowed ? allowed[index] : index && typeof value === "string" ? `${value}${index}` : value);
    }
    const result = {};
    for (const [key, property] of Object.entries(schema.properties ?? {})) {
      if (property === false) continue;
      if (!(schema.required ?? []).includes(key) && !wants(key, depth)) continue;
      result[key] = make(property, key, [...path, key], depth + 1);
    }
    for (const key of schema.required ?? []) {
      if (!(key in result)) result[key] = make({}, key, [...path, key], depth + 1);
    }
    const spare = typeof schema.additionalProperties === "object" ? schema.additionalProperties : null;
    if (spare && (schema.minProperties || wants("*", depth)) && !Object.keys(result).length) {
      const keySchema = schema.propertyNames ?? {};
      const key = keySchema.enum?.[0] ?? (keySchema.pattern ? sampleOf(keySchema.pattern, keySchema.minLength ?? 0) : "entry");
      result[key] = make(spare, key, [...path, key], depth + 1);
    }
    return result;
  }

  return repair(rootSchema, make(rootSchema, "", [], 0), make);
}

/** Fixes what conditional rules (if/then, not) still refuse, a few times over. */
function repair(schema, first, make) {
  let value = first;
  for (let round = 0; round < 12; round += 1) {
    const found = failures(schema, value);
    if (!found.length) return value;
    let changed = false;
    for (const error of found) {
      const keys = error.instancePath.split("/").slice(1).map((key) => key.replace(/~1/gu, "/").replace(/~0/gu, "~"));
      const last = keys.at(-1);
      const parent = keys.slice(0, -1).reduce((node, key) => node?.[key], value);
      const target = keys.reduce((node, key) => node?.[key], value);
      const set = (next) => {
        if (parent && last !== undefined) parent[last] = next;
        else if (!keys.length) value = next;
        changed = true;
      };
      if (error.keyword === "required" && target && typeof target === "object") {
        const key = error.params.missingProperty;
        const known = follow(schema, schema).properties?.[key];
        target[key] = make(keys.length ? {} : known ?? {}, key, [...keys, key], keys.length + 1);
        changed = true;
      } else if (error.keyword === "additionalProperties" && target) {
        delete target[error.params.additionalProperty];
        changed = true;
      } else if (error.keyword === "const") set(error.params.allowedValue);
      else if (error.keyword === "enum") set(error.params.allowedValues[0]);
      else if (error.keyword === "type") {
        const wanted = [error.params.type].flat();
        set(wanted.includes("null") ? null : make({type: wanted[0]}, last ?? "", keys, keys.length));
      } else if (error.keyword === "maxItems" && Array.isArray(target)) set(target.slice(0, error.params.limit));
      else if (error.keyword === "false schema" && parent) {
        delete parent[last];
        changed = true;
      } else if (error.keyword === "minimum") set(error.params.limit);
      else if (error.keyword === "maximum") set(error.params.limit);
      if (changed) break;
    }
    // A rule that forbids a field, or wants at least one: try each change
    // and keep the first that leaves fewer failures.
    for (const error of changed ? [] : found) {
      const keys = error.instancePath.split("/").slice(1);
      const target = keys.reduce((node, key) => node?.[key], value);
      if (!target || typeof target !== "object") continue;
      const shape = keys.reduce((node, key) => follow(follow(node, schema).properties?.[key] ?? {}, schema), schema);
      const tries = [...Object.keys(target).map((key) => () => delete target[key]),
        ...Object.keys(shape.properties ?? {}).filter((key) => !(key in target))
          .map((key) => () => { target[key] = make(shape.properties[key], key, [...keys, key], keys.length + 1); })];
      for (const attempt of tries) {
        const before = JSON.stringify(target);
        attempt();
        if (failures(schema, value).length < found.length) {
          changed = true;
          break;
        }
        for (const key of Object.keys(target)) delete target[key];
        Object.assign(target, JSON.parse(before));
      }
      if (changed) break;
    }
    if (!changed) break;
  }
  return value;
}

module.exports = {build, failures, sampleOf};
