"use strict";

// Refuses a query that production would refuse for want of an index. The
// Firestore emulator answers every query, so a list whose filter has no index
// passes every emulator test and fails for the first person who uses it.
//
// Every read of a query, count or listener builds its request through
// Query.toProto, so one wrapper there sees them all.

const fs = require("node:fs");
const path = require("node:path");

const EQUALITY = new Set(["EQUAL", "IN", "ARRAY_CONTAINS", "ARRAY_CONTAINS_ANY", "IS_NULL", "IS_NAN"]);
const direction = (value) => value === "DESCENDING" || value === 2 ? "DESCENDING" : "ASCENDING";

function readIndexes(file = path.resolve(__dirname, "../../../firestore.indexes.json")) {
  const config = JSON.parse(fs.readFileSync(file, "utf8"));
  return {
    composite: config.indexes.map((index) => ({collection: index.collectionGroup, scope: index.queryScope,
      fields: index.fields.map((field) => [field.fieldPath, field.order ?? field.mode ?? field.arrayConfig])})),
    overrides: new Map((config.fieldOverrides ?? []).map((entry) => [`${entry.collectionGroup}|${entry.fieldPath}`,
      entry.indexes.map((index) => [index.queryScope ?? "COLLECTION", index.order ?? index.arrayConfig])])),
  };
}

/** The filter as alternatives, each a list of single-field conditions. */
function alternatives(where) {
  if (!where) return [[]];
  if (where.compositeFilter) {
    const parts = where.compositeFilter.filters.map(alternatives);
    if (where.compositeFilter.op === "OR") return parts.flat();
    return parts.reduce((all, part) => all.flatMap((left) => part.map((right) => [...left, ...right])), [[]]);
  }
  const filter = where.fieldFilter ?? where.unaryFilter;
  return [[{field: filter.field.fieldPath, op: filter.op}]];
}

const withId = (sort) => !sort.length || sort.some(([field]) => field === "__name__") ? sort :
  [...sort, ["__name__", sort.at(-1)[1]]];

/** What one alternative of a query needs, or null when an index serves it. */
function missingIndex(indexes, {collection, group, conditions, order}) {
  const scope = group ? "COLLECTION_GROUP" : "COLLECTION";
  const equal = [...new Set(conditions.filter(({op}) => EQUALITY.has(op)).map(({field}) => field))]
    .filter((field) => field !== "__name__");
  const fixed = new Set(conditions.filter(({op}) => op === "EQUAL").map(({field}) => field));
  const contains = new Set(conditions.filter(({op}) => op.startsWith("ARRAY_")).map(({field}) => field));
  const ranged = [...new Set(conditions.filter(({op}) => !EQUALITY.has(op)).map(({field}) => field))];
  const sort = order.filter(([field]) => !fixed.has(field));
  for (const field of ranged) if (!sort.some(([sorted]) => sorted === field)) sort.push([field, sort.at(-1)?.[1] ?? "ASCENDING"]);
  const single = (field, mode) => {
    if (field === "__name__") return true;
    const override = indexes.overrides.get(`${collection}|${field}`);
    if (override) return override.some(([where, kind]) => where === scope && (mode === kind || (!mode && kind !== "CONTAINS")));
    return !group;
  };
  const wanted = withId(sort);
  const sorts = wanted.filter(([field]) => field !== "__name__");
  const turned = sorts.length === 1 && wanted[1] && wanted[1][1] !== wanted[0][1];
  const describe = () => `${collection} (${[...equal.map((field) => `${field} ${contains.has(field) ? "CONTAINS" : "="}`),
    ...sort.map((part) => part.join(" "))].join(", ")})`;
  if (!sorts.length) {
    // Equality alone is served by joining the automatic single-field indexes.
    return equal.every((field) => single(field, contains.has(field) ? "CONTAINS" : null) ||
      indexes.composite.some((index) => index.collection === collection && index.scope === scope &&
        index.fields.every(([name]) => name === "__name__" || equal.includes(name)) &&
        index.fields.some(([name]) => name === field))) ? null : describe();
  }
  if (!equal.length && sorts.length === 1 && !turned) {
    return single(sorts[0][0], sorts[0][1]) ||
      indexes.composite.some((index) => index.collection === collection && index.scope === scope &&
        index.fields[0][0] === sorts[0][0] && index.fields[0][1] === sorts[0][1]) ? null : describe();
  }
  // Indexes that end in the wanted sort combine: together their leading
  // fields must be exactly the equality filters.
  const usable = indexes.composite.flatMap((index) => {
    if (index.collection !== collection || index.scope !== scope) return [];
    const at = index.fields.findIndex(([field, mode]) => field === wanted[0][0] && mode === wanted[0][1]);
    if (at < 0 || JSON.stringify(withId(index.fields.slice(at))) !== JSON.stringify(wanted)) return [];
    const lead = index.fields.slice(0, at);
    return lead.every(([field, mode]) => equal.includes(field) && contains.has(field) === (mode === "CONTAINS")) ?
      [lead.map(([field]) => field)] : [];
  });
  const served = equal.length ? equal.every((field) => usable.some((lead) => lead.includes(field))) : usable.length > 0;
  return served ? null : describe();
}

/** Every index a structured query lacks. */
function missingIndexes(indexes, structuredQuery) {
  const [{collectionId, allDescendants}] = structuredQuery.from;
  const order = (structuredQuery.orderBy ?? []).map((part) => [part.field.fieldPath, direction(part.direction)]);
  return [...new Set(alternatives(structuredQuery.where).map((conditions) =>
    missingIndex(indexes, {collection: collectionId, group: Boolean(allDescendants), conditions, order})).filter(Boolean))];
}

class MissingIndexError extends Error {
  constructor(needed) {
    super(`9 FAILED_PRECONDITION: The query requires an index: ${needed.join("; ")}`);
    this.code = 9;
    this.needed = needed;
  }
}

/** Makes every Firestore query in this process obey firestore.indexes.json. */
function enforceIndexes({onMissing = () => {}, indexes = readIndexes()} = {}) {
  const {Query} = require("@google-cloud/firestore");
  const original = Query.prototype.toProto;
  Query.prototype.toProto = function toProto(...args) {
    const request = original.apply(this, args);
    const needed = missingIndexes(indexes, request.structuredQuery);
    if (needed.length) {
      onMissing(needed);
      throw new MissingIndexError(needed);
    }
    return request;
  };
  return () => { Query.prototype.toProto = original; };
}

module.exports = {enforceIndexes, missingIndexes, MissingIndexError, readIndexes};
