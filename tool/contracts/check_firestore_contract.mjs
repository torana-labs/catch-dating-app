#!/usr/bin/env node
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {discoverFunctionExportNames} from "../firebase/function_binding_intent.mjs";
import {
  parseRulesMatchBlocks,
  rulesPathGoverns,
} from "./lib/firestore_rules_blocks.mjs";
import {firestoreContractDir, loadFirestoreContract} from "./lib/firestore_contract.mjs";
import {contextPackageRoots, pagesPackageRoots} from "../lib/catch_source_roots.mjs";

const toolDir = path.dirname(fileURLToPath(import.meta.url));
const args = process.argv.slice(2);
if (args.length !== 0 && (args.length !== 2 || args[0] !== "--root" ||
    !args[1] || args[1].startsWith("--"))) {
  console.error("Usage: node tool/contracts/check_firestore_contract.mjs [--root <directory>]");
  process.exit(64);
}
const repoRoot = args.length ? path.resolve(args[1]) : path.resolve(toolDir, "../..");

const rulesPath = path.join(repoRoot, "firestore.rules");
const generatedTypesPath = path.join(
  repoRoot,
  "functions/src/platform/generated/firestoreAdminTypes.ts"
);
const contractRoot = path.join(repoRoot, "contracts");

// STR-11 (see validateNewCollectionRule).
const NEW_COLLECTION_LIST = "collectionsPredatingNewCollectionRule";
const MIN_RATIONALE_CHARS = 40;

const OWNERSHIP_TAGS = new Set([
  "client-writable",
  "client-runtime-writable",
  "callable-owned",
  "trigger-owned",
  "server-only",
]);

const contract = loadFirestoreContract({root: repoRoot});
const rules = readText(rulesPath);
const generatedTypes = readText(generatedTypesPath);
const functionExports = new Set(discoverFunctionExportNames({sourceRoot: repoRoot}));
const rulesBlocks = parseRulesMatchBlocks(rules);
const rulesMatchPaths = new Set(rulesBlocks.map((block) => block.path));
const firestoreSchemaFiles = loadFirestoreSchemaFiles();
const schemaByCollectionId = loadFirestoreSchemas();

const errors = [];

assert(contract.schemaVersion === 2, "schemaVersion must be 2");
assert(Array.isArray(contract.collections), "collections must be an array");

const seenIds = new Set();
const seenPaths = new Set();

for (const collection of contract.collections ?? []) {
  const label = collection.id ?? collection.path ?? "<unknown>";

  requireString(collection.id, `${label}.id`);
  requireString(collection.path, `${label}.path`);
  requireString(collection.rulesMatch, `${label}.rulesMatch`);
  requireString(collection.owner, `${label}.owner`);
  // A record marked dead invites its removal, so the backend must not still use it.
  if (/^none\b/iu.test(collection.owner ?? "")) {
    const users = backendFilesNaming(collection.id);
    if (users.length) errors.push(`${label}: owner says none, but ${users[0]} still uses this collection. Name who writes it.`);
  }
  requireString(collection.read, `${label}.read`);
  requireString(collection.write, `${label}.write`);

  assertUnique(seenIds, collection.id, `collection id ${collection.id}`);
  assertUnique(seenPaths, collection.path, `collection path ${collection.path}`);

  if (!rulesMatchPaths.has(collection.rulesMatch)) {
    errors.push(`${label}: Firestore rules are missing match ${collection.rulesMatch}`);
  } else if (typeof collection.path === "string" &&
      !rulesPathGoverns(collection.rulesMatch, collection.path)) {
    errors.push(`${label}: rulesMatch ${collection.rulesMatch} does not govern path ${collection.path}`);
  }

  if (collection.dartModel) {
    requireExistingRepoPath(collection.dartModel, `${label}.dartModel`);
  }

  if (collection.rulesTestFile) {
    requireExistingRepoPath(collection.rulesTestFile, `${label}.rulesTestFile`);
    validateRulesTestMentionsCollection(collection, label);
  }

  validateSchemaContract(collection, label);

  validateOwnershipTags(collection, label);
  validateTypeContract(collection, label);
  validateSchemaFieldProjection(collection, label);
  validateRulesFieldAllowList(collection, label);
  validateExportedFunctions(collection, label);
  validateOperations(collection, label);

  for (const embeddedType of collection.embeddedTypes ?? []) {
    validateEmbeddedType(
      collection,
      embeddedType,
      `${label}.${embeddedType.typescriptInterface}`
    );
  }
}

validateCallableAliases();
validateDartCallableRoutes();

validateRulesTestCoverage();
validateNewCollectionRule();
validateRulesIntentForSchemas();
validateEveryRulesMatchIsRegistered();
validateEverySchemaIsRegistered();

if (errors.length > 0) {
  console.error("Firestore contract check failed:");
  for (const error of errors) {
    console.error(`- ${error}`);
  }
  process.exit(1);
}

console.log("Firestore contract check passed.");

function validateCallableAliases() {
  for (const {dir, labelPrefix} of callableSchemaDirs()) {
    if (!fs.existsSync(dir)) continue;
    for (const entry of fs.readdirSync(dir)) {
      if (!entry.endsWith(".schema.json")) continue;
      const schema = readJson(path.join(dir, entry));
      const aliases = schema["x-callable-aliases"];
      if (aliases === undefined) continue;
      const label = `${labelPrefix}/${entry}`;
      if (!Array.isArray(aliases)) {
        errors.push(`${label}: x-callable-aliases must be an array when present`);
        continue;
      }
      const seen = new Set();
      for (const name of aliases) {
        if (typeof name !== "string" || name.length === 0) {
          errors.push(`${label}: x-callable-aliases contains a non-string value`);
          continue;
        }
        assertUnique(seen, name, `${label}.x-callable-aliases.${name}`);
        if (!hasNamedExport(name)) {
          errors.push(
            `${label}: x-callable-aliases lists "${name}" but ` +
            `functions/src/index.ts does not export it`
          );
        }
      }
    }
  }
}

function validateDartCallableRoutes() {
  // Their payloads have a schema (organizer_moment_action_payload and
  // program_id_payload), whose x-callable-aliases do not name them yet. One
  // that is named there leaves this list.
  const callablesWithoutAlias = new Set(["armOrganizerMoment", "listProgramGuestGroups"]);
  const callableContracts = collectCallableContractNames();
  const uses = collectDartHttpsCallableUses();
  for (const use of uses) {
    if (callablesWithoutAlias.has(use.name)) {
      if (callableContracts.has(use.name)) {
        errors.push(`${use.name} is named by a schema now: take it off callablesWithoutAlias`);
      }
    } else if (!callableContracts.has(use.name)) {
      errors.push(
        `${use.location}: httpsCallable("${use.name}") is not declared by ` +
        `a callable schema title, x-callable-aliases, or Firestore contract ` +
        `operation.function`
      );
      continue;
    }
    if (!hasNamedExport(use.name)) {
      errors.push(
        `${use.location}: httpsCallable("${use.name}") has a contract ` +
        `declaration but functions/src/index.ts does not export it`
      );
    }
  }
}

function collectCallableContractNames() {
  const names = new Map();
  for (const collection of contract.collections ?? []) {
    for (const operation of collection.operations ?? []) {
      if (typeof operation.function === "string" && operation.function.length > 0) {
        names.set(operation.function, `${collection.id}.${operation.id}`);
      }
    }
  }

  for (const {dir, labelPrefix} of callableSchemaDirs()) {
    if (!fs.existsSync(dir)) continue;
    for (const entry of fs.readdirSync(dir)) {
      if (!entry.endsWith(".schema.json")) continue;
      const schema = readJson(path.join(dir, entry));
      const label = `${labelPrefix}/${entry}`;
      const canonicalName = canonicalCallableName(schema.title);
      if (canonicalName) names.set(canonicalName, label);
      for (const alias of schema["x-callable-aliases"] ?? []) {
        if (typeof alias === "string" && alias.length > 0) {
          names.set(alias, `${label}.x-callable-aliases`);
        }
      }
    }
  }

  return names;
}

function callableSchemaDirs() {
  return [
    {
      dir: path.join(contractRoot, "callables"),
      labelPrefix: "contracts/callables",
    },
    {
      dir: path.join(contractRoot, "callable_responses"),
      labelPrefix: "contracts/callable_responses",
    },
  ];
}

function canonicalCallableName(title) {
  if (typeof title !== "string" || title.length === 0) return null;
  for (const suffix of ["CallablePayload", "CallableResponse"]) {
    if (!title.endsWith(suffix)) continue;
    const base = title.slice(0, -suffix.length);
    if (base.length === 0) return null;
    return `${base[0].toLowerCase()}${base.slice(1)}`;
  }
  return null;
}

function collectDartHttpsCallableUses() {
  const uses = [];
  const pattern = /(?:httpsCallable|callServer|tellServer)(?:<[^()]*>)?\(\s*['"]([^'"]+)['"]/g;
  const dirs = ["lib", ...pagesPackageRoots(repoRoot), "packages/platform/lib", ...contextPackageRoots(repoRoot)]
    .map((root) => path.join(repoRoot, root)).filter((dir) => fs.existsSync(dir));
  for (const file of dirs.flatMap((dir) => walkFiles(dir))) {
    if (!file.endsWith(".dart") ||
        file.endsWith(".g.dart") ||
        file.endsWith(".freezed.dart")) {
      continue;
    }
    const source = readText(file);
    for (const match of source.matchAll(pattern)) {
      uses.push({
        name: match[1],
        location: `${relative(file)}:${lineNumber(source, match.index ?? 0)}`,
      });
    }
  }
  return uses;
}

function walkFiles(dir) {
  const files = [];
  for (const entry of fs.readdirSync(dir, {withFileTypes: true})) {
    const fullPath = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      files.push(...walkFiles(fullPath));
    } else if (entry.isFile()) {
      files.push(fullPath);
    }
  }
  return files;
}

function lineNumber(source, index) {
  return source.slice(0, index).split(/\r\n|\r|\n/).length;
}

function readJson(filePath) {
  return JSON.parse(readText(filePath));
}

/** Backend sources, tests, generated code and the erasure map aside, that quote a collection's id. */
function backendFilesNaming(id) {
  const root = path.join(repoRoot, "functions/src");
  return fs.readdirSync(root, {recursive: true})
    .filter((file) => file.endsWith(".ts") && !file.endsWith(".test.ts") && !file.split(path.sep).includes("generated"))
    .filter((file) => new RegExp(`["'\`/]${id}["'\`/]`, "u").test(fs.readFileSync(path.join(root, file), "utf8")))
    .map((file) => `functions/src/${file}`).sort();
}

function readText(filePath) {
  return fs.readFileSync(filePath, "utf8");
}

function relative(filePath) {
  return path.relative(repoRoot, filePath);
}

/** Every contracts/firestore schema, in file-name order. */
function loadFirestoreSchemaFiles() {
  const firestoreSchemaDir = path.join(contractRoot, "firestore");
  return fs.readdirSync(firestoreSchemaDir, {withFileTypes: true})
    .filter((entry) => entry.isFile() && entry.name.endsWith(".schema.json"))
    .map((entry) => entry.name)
    .sort()
    .map((name) => {
      const filePath = path.join(firestoreSchemaDir, name);
      return {schema: readJson(filePath), filePath};
    });
}

function loadFirestoreSchemas() {
  const schemas = new Map();
  for (const {schema, filePath} of firestoreSchemaFiles) {
    const collectionId = schema["x-firestore-collection"];
    if (typeof collectionId === "string" && collectionId.length > 0) {
      schemas.set(collectionId, {schema, filePath});
    }
  }
  return schemas;
}

function resolveRef(ref, fromFilePath) {
  const [filePart, pointerPart] = ref.split("#");
  let target;
  if (filePart) {
    const targetPath = path.resolve(path.dirname(fromFilePath), filePart);
    target = readJson(targetPath);
  } else {
    return null;
  }
  if (pointerPart) {
    const segments = pointerPart.split("/").filter(Boolean);
    for (const seg of segments) {
      if (target == null) return null;
      target = target[seg];
    }
  }
  return target ?? null;
}

function resolveNestedProperty(parentSchema, parentFilePath, propertyPath) {
  const segments = propertyPath.split(".");
  let current = parentSchema;
  let currentFilePath = parentFilePath;
  for (const segment of segments) {
    if (!current || !current.properties) return null;
    let next = current.properties[segment];
    if (!next) return null;
    if (typeof next.$ref === "string") {
      const refStr = next.$ref;
      const [filePart] = refStr.split("#");
      const nextFilePath = filePart
        ? path.resolve(path.dirname(currentFilePath), filePart)
        : currentFilePath;
      next = resolveRef(refStr, currentFilePath);
      if (!next) return null;
      currentFilePath = nextFilePath;
    }
    current = next;
  }
  return current;
}

function requireString(value, label) {
  assert(typeof value === "string" && value.length > 0, `${label} is required`);
}

function requireExistingRepoPath(relativePath, label) {
  const absolutePath = path.join(repoRoot, relativePath);
  if (!fs.existsSync(absolutePath)) {
    errors.push(`${label} points at missing file: ${relativePath}`);
  }
}

function assert(condition, message) {
  if (!condition) {
    errors.push(message);
  }
}

function assertUnique(seen, value, label) {
  if (seen.has(value)) {
    errors.push(`duplicate ${label}`);
    return;
  }
  seen.add(value);
}

function validateOwnershipTags(collection, label) {
  const legacyGroups = [
    "clientWritableFields",
    "clientRuntimeWritableFields",
    "callableOwnedFields",
    "triggerOwnedFields",
    "serverOwnedFields",
  ];
  for (const groupName of legacyGroups) {
    if (collection[groupName] !== undefined) {
      errors.push(
        `${label}.${groupName} is no longer carried in the Firestore contract. ` +
        `Move ownership to per-property "x-catch-ownership" annotations on ` +
        `the corresponding schema in contracts/firestore/.`
      );
    }
  }

  if (collection.allFields !== undefined) {
    errors.push(
      `${label}.allFields is no longer carried in the Firestore contract. ` +
      `Schema properties are the source of truth.`
    );
  }

  if (collection.internalDemoFields !== undefined) {
    errors.push(
      `${label}.internalDemoFields is no longer carried in the Firestore contract. ` +
      `Use the schema's "x-internal-demo-fields" root array.`
    );
  }

  const entry = schemaByCollectionId.get(collection.id);
  if (!entry) return;
  const {schema} = entry;

  for (const [field, def] of Object.entries(schema.properties ?? {})) {
    const ownership = def["x-catch-ownership"];
    if (ownership === undefined) continue;
    if (typeof ownership !== "string" || !OWNERSHIP_TAGS.has(ownership)) {
      errors.push(
        `${label}: property "${field}" has unrecognized x-catch-ownership ` +
        `"${ownership}". Valid: ${[...OWNERSHIP_TAGS].join(", ")}.`
      );
    }
  }
}


function validateSchemaFieldProjection(collection, label) {
  // Allowable schema metadata is enforced by node tool/contracts/validate_schema_contracts.mjs.
  // Field-shape drift between schema and contract is no longer possible: schemas are the
  // single source of truth for field names and internal-demo markers.
  return;
}

function validateRulesFieldAllowList(collection, label) {
  if (collection.id !== "users") return;

  const rulesFields = extractFirstHasOnlyFields(
    rules,
    "function hasValidUserShape(data)"
  );
  if (!rulesFields) {
    errors.push(`${label}: could not find hasValidUserShape hasOnly fields.`);
    return;
  }
  const expected = [...effectiveAllFields(collection)].sort();
  const actual = [...rulesFields].sort();
  if (expected.join("\n") !== actual.join("\n")) {
    errors.push(
      `${label}: firestore.rules hasValidUserShape fields differ from ` +
      `ownership contract. expected [${expected.join(", ")}], actual ` +
      `[${actual.join(", ")}]`
    );
  }
}

function validateTypeContract(collection, label) {
  if (!collection.typescriptInterface) {
    return;
  }

  const generatedFields = extractInterfaceFields(
    generatedTypes,
    collection.typescriptInterface
  );
  if (!generatedFields) {
    errors.push(`${label}: generated TS interface not found: ${collection.typescriptInterface}`);
    return;
  }

  const fields = effectiveAllFields(collection);
  if (fields.length > 0) {
    const expected = [...fields].sort();
    const actual = [...generatedFields].sort();
    if (expected.join("\n") !== actual.join("\n")) {
      errors.push(
        `${label}: allFields differ from ${collection.typescriptInterface}. ` +
        `expected [${expected.join(", ")}], actual [${actual.join(", ")}]`
      );
    }
  }
}

function effectiveAllFields(collection) {
  const entry = schemaByCollectionId.get(collection.id);
  return entry ? schemaModelFields(entry.schema) : [];
}

function validateEmbeddedType(parentCollection, embeddedType, label) {
  if (!embeddedType.typescriptInterface) return;

  const generatedFields = extractInterfaceFields(
    generatedTypes,
    embeddedType.typescriptInterface
  );
  if (!generatedFields) {
    errors.push(`${label}: generated TS interface not found: ${embeddedType.typescriptInterface}`);
    return;
  }

  let sourceFields = null;
  if (typeof embeddedType.propertyPath === "string") {
    const parentEntry = schemaByCollectionId.get(parentCollection.id);
    if (!parentEntry) {
      errors.push(`${label}: parent collection has no schema entry to resolve propertyPath`);
      return;
    }
    const resolved = resolveNestedProperty(
      parentEntry.schema,
      parentEntry.filePath,
      embeddedType.propertyPath
    );
    if (!resolved || !resolved.properties) {
      errors.push(
        `${label}: propertyPath "${embeddedType.propertyPath}" did not resolve to a ` +
        `schema with properties`
      );
      return;
    }
    sourceFields = Object.keys(resolved.properties);
  } else if (Array.isArray(embeddedType.allFields)) {
    sourceFields = embeddedType.allFields;
  }

  if (sourceFields === null) {
    errors.push(
      `${label}: embedded type needs either "propertyPath" (preferred) or "allFields"`
    );
    return;
  }

  const expected = [...sourceFields].sort();
  const actual = [...generatedFields].sort();
  if (expected.join("\n") !== actual.join("\n")) {
    errors.push(
      `${label}: fields differ from ${embeddedType.typescriptInterface}. ` +
      `expected [${expected.join(", ")}], actual [${actual.join(", ")}]`
    );
  }
}

function schemaModelFields(schema) {
  const schemaFields = new Set(Object.keys(schema.properties ?? {}));
  const internalDemoFields = new Set(schema["x-internal-demo-fields"] ?? []);
  return [...schemaFields]
    .filter((field) => !internalDemoFields.has(field))
    .sort();
}

function extractInterfaceFields(source, interfaceName) {
  const escapedName = interfaceName.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  const headerMatch = new RegExp(
    `export interface ${escapedName}\\s*\\{`,
    "m"
  ).exec(source);
  if (!headerMatch || headerMatch.index === undefined) {
    return null;
  }

  const openBraceIndex = source.indexOf("{", headerMatch.index);
  const closeBraceIndex = matchingBraceIndex(source, openBraceIndex);
  if (openBraceIndex === -1 || closeBraceIndex === -1) {
    return null;
  }

  const body = source.slice(openBraceIndex + 1, closeBraceIndex);
  const fields = new Set();
  let depth = 1;
  for (const line of body.split("\n")) {
    const fieldMatch = depth === 1 ?
      /^\s*([A-Za-z_$][A-Za-z0-9_$]*)\??:/.exec(line) :
      null;
    if (fieldMatch) {
      fields.add(fieldMatch[1]);
    }
    depth += braceDelta(line);
  }
  return fields;
}

function matchingBraceIndex(source, openBraceIndex) {
  if (openBraceIndex === -1) return -1;
  let depth = 0;
  for (let index = openBraceIndex; index < source.length; index += 1) {
    const char = source[index];
    if (char === "{") depth += 1;
    if (char === "}") {
      depth -= 1;
      if (depth === 0) return index;
    }
  }
  return -1;
}

function braceDelta(line) {
  let delta = 0;
  for (const char of line) {
    if (char === "{") delta += 1;
    if (char === "}") delta -= 1;
  }
  return delta;
}

function extractFirstHasOnlyFields(source, functionHeader) {
  const functionIndex = source.indexOf(functionHeader);
  if (functionIndex === -1) return null;
  const hasOnlyIndex = source.indexOf(".hasOnly([", functionIndex);
  if (hasOnlyIndex === -1) return null;
  const arrayStart = source.indexOf("[", hasOnlyIndex);
  const arrayEnd = source.indexOf("]", arrayStart);
  if (arrayStart === -1 || arrayEnd === -1) return null;
  const body = source.slice(arrayStart + 1, arrayEnd);
  const fields = new Set();
  for (const match of body.matchAll(/'([^']+)'/g)) {
    fields.add(match[1]);
  }
  return fields;
}

function validateExportedFunctions(collection, label) {
  const exportedFunctions = collection.exportedFunctions ?? [];
  if (!Array.isArray(exportedFunctions)) {
    errors.push(`${label}.exportedFunctions must be an array when present`);
    return;
  }

  for (const functionName of exportedFunctions) {
    if (typeof functionName !== "string" || functionName.length === 0) {
      errors.push(`${label}.exportedFunctions contains a non-string value`);
      continue;
    }
    if (!hasNamedExport(functionName)) {
      errors.push(`${label}: functions/src/index.ts does not export ${functionName}`);
    }
  }
}

function validateOperations(collection, label) {
  const operations = collection.operations ?? [];
  if (!Array.isArray(operations)) {
    errors.push(`${label}.operations must be an array when present`);
    return;
  }

  const allFields = new Set(effectiveAllFields(collection));
  const rulesTestSource = collection.rulesTestFile ?
    readText(path.join(repoRoot, collection.rulesTestFile)) :
    null;
  const seenOperationIds = new Set();

  for (const operation of operations) {
    const operationLabel = `${label}.operations.${operation.id ?? "<unknown>"}`;
    requireString(operation.id, `${operationLabel}.id`);
    requireString(operation.type, `${operationLabel}.type`);
    requireString(operation.owner, `${operationLabel}.owner`);
    assertUnique(
      seenOperationIds,
      operation.id,
      `${label}.operations.${operation.id}`
    );

    if (operation.function && !hasNamedExport(operation.function)) {
      errors.push(
        `${operationLabel}: functions/src/index.ts does not export ` +
        operation.function
      );
    }

    validatePayloadSchemaRef(operation, operationLabel);

    for (const fieldGroup of [
      "allowedFields",
      "deniedFields",
      "pathDataFields",
      "serverOwnedFields",
    ]) {
      validateOperationFieldGroup(
        operation[fieldGroup],
        allFields,
        `${operationLabel}.${fieldGroup}`
      );
    }

    validateRequiredStrings(
      operation.rulesMustContain,
      rules,
      `${operationLabel}.rulesMustContain`,
      "firestore.rules"
    );

    if (operation.rulesTestNames && !rulesTestSource) {
      errors.push(`${operationLabel}.rulesTestNames requires rulesTestFile`);
    }
    validateRequiredStrings(
      operation.rulesTestNames,
      rulesTestSource,
      `${operationLabel}.rulesTestNames`,
      collection.rulesTestFile
    );
  }
}

function validatePayloadSchemaRef(operation, operationLabel) {
  const ref = operation.payloadSchemaRef;
  if (ref === undefined) return;
  if (typeof ref !== "string" || ref.length === 0) {
    errors.push(`${operationLabel}.payloadSchemaRef must be a non-empty string`);
    return;
  }

  const schemaPath = path.join(repoRoot, ref);
  if (!fs.existsSync(schemaPath)) {
    errors.push(`${operationLabel}.payloadSchemaRef points at missing schema: ${ref}`);
    return;
  }

  // Field-by-field cross-check is intentionally not done here: callable input
  // field names (e.g. startTimeMillis) commonly differ from the document field
  // names they map to (e.g. startTime). Catching that requires an explicit
  // input→doc mapping declaration, which the contract does not carry today.
  // The link is still useful: it makes the operation→schema relationship
  // explicit and catches stale references when schemas are renamed or deleted.

  if (operation.strictAllowedFieldsMatch === true && Array.isArray(operation.allowedFields)) {
    const payloadSchema = readJson(schemaPath);
    const patchProps = payloadSchema.properties?.fields?.properties;
    const inputProps = patchProps && typeof patchProps === "object"
      ? patchProps
      : payloadSchema.properties;
    if (inputProps && typeof inputProps === "object") {
      const inputSet = new Set(Object.keys(inputProps));
      for (const field of operation.allowedFields) {
        if (!inputSet.has(field)) {
          errors.push(
            `${operationLabel}.allowedFields.${field} is not in ${ref} ` +
            `(strictAllowedFieldsMatch: true)`
          );
        }
      }
    }
  }
}

function validateOperationFieldGroup(fields, allFields, label) {
  if (fields === undefined) return;
  if (!Array.isArray(fields)) {
    errors.push(`${label} must be an array when present`);
    return;
  }
  const seen = new Set();
  for (const field of fields) {
    if (typeof field !== "string" || field.length === 0) {
      errors.push(`${label} contains a non-string field`);
      continue;
    }
    assertUnique(seen, field, `${label}.${field}`);
    if (allFields.size > 0 && !allFields.has(field)) {
      errors.push(`${label}.${field} is missing from allFields`);
    }
  }
}

function validateRequiredStrings(values, source, label, sourceLabel) {
  if (values === undefined) return;
  if (!Array.isArray(values)) {
    errors.push(`${label} must be an array when present`);
    return;
  }
  if (source === null) return;
  for (const value of values) {
    if (typeof value !== "string" || value.length === 0) {
      errors.push(`${label} contains a non-string value`);
      continue;
    }
    if (!source.includes(value)) {
      errors.push(`${label}: ${sourceLabel} does not contain "${value}"`);
    }
  }
}

function hasNamedExport(functionName) {
  return functionExports.has(functionName);
}

// Every collection either names the rules test that covers it or appears in
// collectionsWithoutRulesTests with a reason and the issue tracking its tests,
// so a new collection cannot go untested without anyone noticing.
/**
 * Every Firestore schema's root collection needs a top-level match in
 * firestore.rules, so each collection states its client access. A
 * server-only collection says so with `allow read, write: if false`.
 */
function validateRulesIntentForSchemas() {
  const roots = topLevelRulesCollections();
  for (const [id, {schema, filePath}] of schemaByCollectionId) {
    const label = path.relative(repoRoot, filePath);
    const documentPath = schema["x-firestore-path"];
    if (typeof documentPath !== "string" || documentPath.length === 0) {
      errors.push(`${label}: ${id} needs x-firestore-path`);
      continue;
    }
    const root = documentPath.split("/")[0];
    if (!roots.has(root)) {
      errors.push(
        `${label}: ${id} lives at ${documentPath} but firestore.rules has no ` +
        `top-level match /${root}/; add one (server-only: allow read, write: if false)`
      );
    }
  }
}

/** Collection ids matched directly under the documents block of the rules. */
function topLevelRulesCollections() {
  const roots = new Set();
  for (const block of rulesBlocks) {
    const found = /^\/([A-Za-z_]\w*)\//u.exec(block.path);
    if (found) roots.add(found[1]);
  }
  return roots;
}

/**
 * The reverse of the per-collection check: every match block in
 * firestore.rules is some registry entry's rulesMatch, so a collection
 * cannot gain client access, or a server-only lock, without a registry
 * entry and a schema contract.
 */
function validateEveryRulesMatchIsRegistered() {
  const registered = new Set((contract.collections ?? [])
    .map((collection) => collection.rulesMatch));
  for (const block of rulesBlocks) {
    if (!registered.has(block.path)) {
      errors.push(
        `firestore.rules:${block.line}: match ${block.path} has no entry in ` +
        `${firestoreContractDir}; register the collection in ` +
        `collections/<id>.json (id, path, rulesMatch, owner, read, write) with its schema contract`
      );
    }
  }
}

/** Every contracts/firestore schema describes a registered collection path. */
function validateEverySchemaIsRegistered() {
  const registeredPaths = new Set((contract.collections ?? [])
    .map((collection) => collection.path));
  for (const {schema, filePath} of firestoreSchemaFiles) {
    const documentPath = schema["x-firestore-path"];
    if (typeof documentPath !== "string" || documentPath.length === 0) continue;
    if (!registeredPaths.has(documentPath)) {
      errors.push(
        `${relative(filePath)}: ${documentPath} has no entry in ` +
        firestoreContractDir
      );
    }
  }
}

/**
 * Every registry entry has a schema contract: a contracts/firestore schema
 * whose x-firestore-path is exactly the entry's path, or, where the stored
 * shape is owned elsewhere, an explicit schemaContract file.
 */
function validateSchemaContract(collection, label) {
  if (typeof collection.path !== "string") return;
  const atPath = firestoreSchemaFiles.filter(({schema}) =>
    schema["x-firestore-path"] === collection.path);
  const explicit = collection.schemaContract;
  if (explicit === undefined) {
    if (atPath.length === 0) {
      errors.push(
        `${label}: no contracts/firestore schema has x-firestore-path ` +
        `${collection.path}; add one, or name the owning schema in schemaContract`
      );
    }
    return;
  }
  if (typeof explicit !== "string" || !/^contracts\/.+\.schema\.json$/u.test(explicit)) {
    errors.push(`${label}.schemaContract must be a contracts/**/*.schema.json path`);
    return;
  }
  if (atPath.length > 0) {
    errors.push(
      `${label}: ${relative(atPath[0].filePath)} already describes ` +
      `${collection.path}; remove schemaContract`
    );
  }
  requireExistingRepoPath(explicit, `${label}.schemaContract`);
}

/** A rules test file proves nothing about a collection it never names. */
function validateRulesTestMentionsCollection(collection, label) {
  const absolutePath = path.join(repoRoot, collection.rulesTestFile);
  if (!fs.existsSync(absolutePath) || typeof collection.path !== "string") return;
  const segments = collection.path.split("/");
  const name = segments[segments.length - 2] ?? segments[0];
  const escaped = name.replace(/[.*+?^${}()|[\]\\]/gu, "\\$&");
  if (!new RegExp(`(?<![\\w$])${escaped}(?![\\w$])`, "u").test(readText(absolutePath))) {
    errors.push(
      `${label}: rulesTestFile ${collection.rulesTestFile} never names ` +
      `"${name}"; point at the test that covers it, or list it in ` +
      `collectionsWithoutRulesTests`
    );
  }
}

// STR-11, the new-collection rule. A collection registered after the rule
// carries newCollectionRationale: why a field or a document type on an
// existing collection cannot hold the data, and the readers that need it
// (exported Functions or repository files). Collections registered before
// the rule are listed in collectionsPredatingNewCollectionRule, which only
// shrinks: an id leaves when its entry gains a rationale or the collection
// goes, and no id joins that is not already on origin/main's list.

function validateNewCollectionRule() {
  const header = contract[NEW_COLLECTION_LIST];
  if (header === undefined || header === null || typeof header !== "object" ||
      !Array.isArray(header.collections)) {
    errors.push(`${NEW_COLLECTION_LIST}.collections must be an array of collection ids`);
    return;
  }
  const listed = new Set();
  for (const id of header.collections) {
    if (typeof id !== "string" || id.length === 0) {
      errors.push(`${NEW_COLLECTION_LIST} holds a non-string id`);
      continue;
    }
    if (listed.has(id)) errors.push(`${NEW_COLLECTION_LIST}: duplicate id ${id}`);
    listed.add(id);
  }
  const ids = new Set((contract.collections ?? []).map((collection) => collection.id));
  for (const id of listed) {
    if (!ids.has(id)) {
      errors.push(`${NEW_COLLECTION_LIST}: ${id} is not a collection in this contract; remove it`);
    }
  }
  const previous = previousNewCollectionList();
  if (previous) {
    for (const id of listed) {
      if (!previous.has(id)) {
        errors.push(
          `${NEW_COLLECTION_LIST}: ${id} is not on origin/main's list, and the list only ` +
          `shrinks; give collections/${id}.json a newCollectionRationale instead`
        );
      }
    }
  }
  for (const collection of contract.collections ?? []) {
    const label = collection.id ?? "<unknown>";
    const rationale = collection.newCollectionRationale;
    if (rationale === undefined) {
      if (!listed.has(collection.id)) {
        errors.push(
          `${label}: a new collection needs newCollectionRationale ` +
          "{whyNotAnExistingCollection, readers}: why a field or a document type on an " +
          "existing collection cannot hold this data, and who reads it (STR-11)"
        );
      }
      continue;
    }
    if (listed.has(collection.id)) {
      errors.push(`${label}: has a newCollectionRationale, so remove it from ${NEW_COLLECTION_LIST}`);
    }
    validateNewCollectionRationale(rationale, `${label}.newCollectionRationale`);
  }
}

function validateNewCollectionRationale(rationale, label) {
  if (rationale === null || typeof rationale !== "object" || Array.isArray(rationale)) {
    errors.push(`${label} must be an object {whyNotAnExistingCollection, readers}`);
    return;
  }
  for (const key of Object.keys(rationale)) {
    if (key !== "whyNotAnExistingCollection" && key !== "readers") {
      errors.push(`${label}: unknown field ${key}`);
    }
  }
  const why = rationale.whyNotAnExistingCollection;
  if (typeof why !== "string" || why.trim().length < MIN_RATIONALE_CHARS) {
    errors.push(
      `${label}.whyNotAnExistingCollection must say, in at least ` +
      `${MIN_RATIONALE_CHARS} characters, why a field or a document type on an existing ` +
      "collection cannot hold this data"
    );
  }
  const readers = rationale.readers;
  if (!Array.isArray(readers) || readers.length === 0) {
    errors.push(`${label}.readers must name at least one reader`);
    return;
  }
  for (const reader of readers) {
    if (typeof reader !== "string" || reader.length === 0) {
      errors.push(`${label}.readers holds a non-string reader`);
    } else if (!hasNamedExport(reader) &&
        !(reader.includes("/") && fs.existsSync(path.join(repoRoot, reader)))) {
      errors.push(
        `${label}.readers: "${reader}" is neither an exported Function nor a ` +
        "repository file; name the Function, screen, repository or tool that reads it"
      );
    }
  }
}

/** origin/main's grandfather list, or null when origin/main is unreadable. */
function previousNewCollectionList() {
  const result = spawnSync("git", ["show",
    `origin/main:${firestoreContractDir}/contract.json`], {
    cwd: repoRoot, encoding: "utf8", stdio: ["ignore", "pipe", "ignore"],
  });
  if (result.status !== 0 || !result.stdout) return null;
  try {
    const previous = JSON.parse(result.stdout)[NEW_COLLECTION_LIST]?.collections;
    return Array.isArray(previous) ? new Set(previous) : null;
  } catch {
    return null;
  }
}

function validateRulesTestCoverage() {
  const gap = contract.collectionsWithoutRulesTests ?? {collections: []};
  const label = "collectionsWithoutRulesTests";
  if (!Array.isArray(gap.collections)) {
    errors.push(`${label}.collections must be an array`);
    return;
  }
  if (gap.collections.length > 0) requireString(gap.issue, `${label}.issue`);
  const listed = new Map();
  for (const entry of gap.collections) {
    requireString(entry?.id, `${label} entry id`);
    requireString(entry?.reason, `${label}.${entry?.id}.reason`);
    if (listed.has(entry?.id)) errors.push(`${label}: duplicate entry ${entry.id}`);
    listed.set(entry?.id, entry);
  }
  const ids = new Set((contract.collections ?? []).map((collection) => collection.id));
  for (const id of listed.keys()) {
    if (!ids.has(id)) errors.push(`${label}: ${id} is not a collection in this contract`);
  }
  for (const collection of contract.collections ?? []) {
    if (collection.rulesTestFile && listed.has(collection.id)) {
      errors.push(`${collection.id}: has a rulesTestFile, so remove it from ${label}`);
    }
    if (!collection.rulesTestFile && !listed.has(collection.id)) {
      errors.push(`${collection.id}: needs a rulesTestFile, or an entry with a reason in ${label}`);
    }
  }
}
