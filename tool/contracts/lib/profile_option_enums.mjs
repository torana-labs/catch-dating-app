// Profile option values (gender, relationship goal, drinking and the rest)
// are defined once, as enums in contracts/shared/profile_common.schema.json.
// Every other contract $refs those definitions, the person-field catalog
// names them in `options`, and the generator emits their value lists, so the
// values cannot drift between copies.

export const PROFILE_COMMON_SCHEMA = "shared/profile_common.schema.json";

const CHOICE_QUESTION_KINDS = new Set(["singleChoice", "multiChoice"]);

/** Each profile_common enum definition and its values, null excluded. */
export function profileOptionValueLists(profileCommon) {
  const lists = {};
  for (const [name, definition] of Object.entries(
    profileCommon?.definitions ?? {}
  )) {
    if (!Array.isArray(definition?.enum)) continue;
    lists[name] = definition.enum.filter((value) => value !== null);
  }
  return lists;
}

const valueKey = (values) =>
  JSON.stringify(values.filter((value) => value !== null).map(String).sort());

/**
 * Inline enums that repeat a profile_common enum, with or without null.
 * `schemas` yields [contract-relative path, parsed schema] pairs; the
 * profile_common definitions themselves are the one allowed spelling.
 */
export function inlineProfileOptionEnumCopies(schemas, profileCommon) {
  const byValues = new Map(
    Object.entries(profileOptionValueLists(profileCommon)).map(
      ([name, values]) => [valueKey(values), name]
    )
  );
  const copies = [];
  for (const [file, schema] of schemas) {
    visit(schema, "", (node, pointer) => {
      if (!Array.isArray(node.enum)) return;
      const definition = byValues.get(valueKey(node.enum));
      if (!definition) return;
      if (file === PROFILE_COMMON_SCHEMA &&
          pointer === `/definitions/${definition}`) return;
      copies.push({file, pointer, definition});
    });
  }
  return copies;
}

/**
 * Checks each person field's `options`: a profile_common enum definition
 * for choice questions, null otherwise, and the same definition the field's
 * private profile path already $refs in users.schema.json.
 */
export function personFieldOptionErrors(catalog, profileCommon, users) {
  const lists = profileOptionValueLists(profileCommon);
  const errors = [];
  for (const [index, field] of (catalog?.fields ?? []).entries()) {
    const label = `fields[${index}] ${field?.id ?? "?"}`;
    if (!Object.prototype.hasOwnProperty.call(field ?? {}, "options")) {
      errors.push(`${label}: options must be a profile_common enum ` +
        "definition name or null.");
      continue;
    }
    const {options, questionKind, privateProfilePath} = field;
    const isChoice = CHOICE_QUESTION_KINDS.has(questionKind);
    if (options === null) {
      if (isChoice) {
        errors.push(`${label}: ${questionKind} fields must name their ` +
          "profile_common options.");
      }
      continue;
    }
    if (typeof options !== "string" ||
        !Object.prototype.hasOwnProperty.call(lists, options)) {
      errors.push(`${label}: options ${String(options)} is not a ` +
        "profile_common enum definition.");
      continue;
    }
    if (!isChoice) {
      errors.push(`${label}: only singleChoice or multiChoice fields may ` +
        `declare options, not ${String(questionKind)}.`);
    }
    if (privateProfilePath === null) continue;
    const profileDefinition = profileCommonDefinitionOf(
      users?.properties?.[privateProfilePath]
    );
    if (profileDefinition !== options) {
      errors.push(`${label}: options ${options} must match the definition ` +
        `users.${privateProfilePath} references ` +
        `(${profileDefinition ?? "none"}).`);
    }
  }
  return errors;
}

/** The profile_common definition a property, its items or anyOf $refs. */
function profileCommonDefinitionOf(property) {
  const candidates = [
    property,
    property?.items,
    ...(property?.anyOf ?? []),
    ...(property?.items?.anyOf ?? []),
  ];
  for (const candidate of candidates) {
    const match = /profile_common\.schema\.json#\/definitions\/(\w+)$/u
      .exec(candidate?.$ref ?? "");
    if (match) return match[1];
  }
  return null;
}

function visit(node, pointer, callback) {
  if (Array.isArray(node)) {
    node.forEach((item, index) => visit(item, `${pointer}/${index}`, callback));
    return;
  }
  if (!node || typeof node !== "object") return;
  callback(node, pointer);
  for (const [key, value] of Object.entries(node)) {
    visit(value, `${pointer}/${key.replace(/~/g, "~0").replace(/\//g, "~1")}`,
      callback);
  }
}
