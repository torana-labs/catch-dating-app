#!/usr/bin/env node
// Builds one map of the stored data: every Firestore collection with its
// fields, the vocabularies (enums) its fields use, which collections point at
// which, and which Functions write each one. Then it lists suspected duplicate
// sources of truth for a person to triage:
//   - the same vocabulary declared more than once in the contracts;
//   - a vocabulary hand-written again in code (TypeScript, Dart, rules);
//   - vocabularies that overlap without being the same;
//   - the same field stored in many collections;
//   - currency codes written as literals outside catalogs and generated code.
// It reads only files; it changes nothing.
//
// Usage: node tool/data_map/build_data_map.mjs [--root <repo>] [--json <out>]
//   [--report <out.md>]
import fs from "node:fs";
import path from "node:path";

const TIMESTAMP_FIELD = /(At|Millis|AtMillis|Date|Time)$/u;
const GENERIC_FIELDS = new Set([
  "id", "revision", "version", "schemaVersion", "status", "state", "kind",
  "type", "source", "reason", "notes", "note", "metadata", "label", "title",
  "description", "name", "key", "value", "count", "mode", "enabled",
]);
// Plumbing fields that every projection or receipt carries on purpose.
const INFRA_FIELDS = new Set([
  "classification", "requestHash", "payloadHash", "sourceCoverage",
  "incompleteSource", "view", "context", "synthetic", "seedPrefix", "demoOps",
  "demoOpsCommand", "scenario", "createdBy", "updatedBy", "action", "outcome",
  "active",
]);
// Areas of the product, matched against a file or collection name in order.
export const DOMAINS = [
  ["memberships", /membership/iu],
  ["payments", /payment|checkout|refund|razorpay|stripe|khalti|payout|commission|billing|bill(s|ing)?[A-Z_]|invoice|finance|money|pricing|subscription|entitlement|ledger|settlement|charge/iu],
  ["sales and intake", /sales|prospect|lead|partner|outreach|intake|claim|supply|acquisition/iu],
  ["messaging", /messag|whatsapp|sms|rcs|campaign|notification|consent|permission|delivery|moment|communication|sender|inbox|email/iu],
  ["matching", /assignment|matching|pairing|rotation|pods?[A-Z_.]|compatib|wingman|crossPaths|cross_paths/iu],
  ["forms and admission", /form|application|admission|offer|response/iu],
  ["programs", /program|function|hotel|pickup|travel/iu],
  ["event assistance", /assistance|assistant|rehearsal|accountability|checkpoint|departure/iu],
  ["events and bookings", /event|booking|attendee|roster|waitlist|seat|door|checkin|rsvp|runtime|ticket/iu],
  ["profiles", /profile|user|onboarding|person|prompt|photo|account|identity/iu],
  ["organizers", /organi[sz]er|host|team|staff|community|contact|follow/iu],
  ["places and listings", /market|city|location|venue|listing|discovery|domain/iu],
  ["analytics", /analytic|insight|metric|growth|audience|attribution|\bads?[A-Z_]/iu],
  ["admin and safety", /admin|audit|safety|block|ban|moderation|report/iu],
];

/** The product area a file or collection belongs to. */
export function domainOf(name) {
  // The file's own name only: folder names such as callable_responses say
  // nothing about the area. Contract suffixes are dropped for the same reason.
  const base = name.split("/").pop()
    .replace(/\.(schema\.json|json|tsx?|mjs|dart)$/u, "")
    .replace(/_(payload|response|document)$/u, "")
    .replace(/(Payload|Response|Document)$/u, "");
  for (const [domain, pattern] of DOMAINS) {
    if (pattern.test(base)) return domain;
  }
  return "platform";
}

const CURRENCY_LITERAL = /(["'])(INR|NPR|USD|AUD|EUR|GBP)\1/gu;
const RUPEE_SIGN = /₹/gu;

export function parseArgs(argv) {
  const args = {root: process.cwd(), json: null, report: null};
  for (let i = 0; i < argv.length; i += 1) {
    const flag = argv[i];
    if (flag === "--root") args.root = path.resolve(argv[++i]);
    else if (flag === "--json") args.json = path.resolve(argv[++i]);
    else if (flag === "--report") args.report = path.resolve(argv[++i]);
    else throw new Error(`Unknown argument: ${flag}`);
  }
  return args;
}

function readJson(file) {
  return JSON.parse(fs.readFileSync(file, "utf8"));
}

/** Lists files under [dir] whose path passes [keep], skipping vendored and
 * build output folders. */
export function walk(dir, keep, out = []) {
  if (!fs.existsSync(dir)) return out;
  for (const entry of fs.readdirSync(dir, {withFileTypes: true})) {
    if (["node_modules", "build", "dist", ".dart_tool", "lib-cov", "coverage",
      ".next", "out", ".git"].includes(entry.name)) continue;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full, keep, out);
    else if (keep(full)) out.push(full);
  }
  return out;
}

/** The sorted, de-duplicated string values of an enum, null dropped. */
export function vocabularyKey(values) {
  const strings = [...new Set(values.filter((value) =>
    typeof value === "string"))].sort();
  return strings.length >= 2 ? strings.join("|") : null;
}

/** Every string enum in one JSON schema, with its JSON pointer. */
export function schemaEnums(schema, file) {
  const found = [];
  const visit = (node, pointer) => {
    if (Array.isArray(node)) {
      node.forEach((child, index) => visit(child, `${pointer}/${index}`));
      return;
    }
    if (!node || typeof node !== "object") return;
    if (Array.isArray(node.enum)) {
      const key = vocabularyKey(node.enum);
      if (key) {
        const definition = /\/(definitions|\$defs)\/[^/]+$/u.test(pointer);
        const field = [...(pointer.matchAll(
          /\/(?:properties|definitions|\$defs)\/([^/]+)/gu))].pop()?.[1] ??
          null;
        found.push({key, file, pointer: pointer || "/", field,
          kind: definition ? "definition" : "inline"});
      }
    }
    for (const [name, child] of Object.entries(node)) {
      if (name === "enum" || name === "examples" || name === "default") {
        continue;
      }
      visit(child, `${pointer}/${name}`);
    }
  };
  visit(schema, "");
  return found;
}

/** Generated files say so in their header; their copies are intended. */
export function isGeneratedText(text) {
  return /AUTO-GENERATED|GENERATED CODE|DO NOT EDIT|@generated/iu
    .test(text.slice(0, 600));
}

function relative(root, file) {
  return path.relative(root, file).split(path.sep).join("/");
}

/** Collections with their top-level fields, from contracts/firestore. */
export function loadCollections(root) {
  const dir = path.join(root, "contracts", "firestore");
  const collections = [];
  for (const file of walk(dir, (f) => f.endsWith(".schema.json"))) {
    const schema = readJson(file);
    const id = schema["x-firestore-collection"];
    if (!id) continue;
    const demo = new Set(schema["x-internal-demo-fields"] ?? []);
    const fields = Object.entries(schema.properties ?? {})
      .filter(([name]) => !demo.has(name)).map(
      ([name, spec]) => ({
        name,
        type: Array.isArray(spec.type) ? spec.type.join("|") :
          spec.type ?? (spec.$ref ? "ref" : spec.anyOf ? "anyOf" : "unknown"),
        ref: spec.$ref ?? spec.items?.$ref ?? null,
        vocabulary: Array.isArray(spec.enum) ? vocabularyKey(spec.enum) : null,
        ownership: spec["x-catch-ownership"] ?? null,
      }));
    collections.push({
      id,
      title: schema.title ?? null,
      path: schema["x-firestore-path"] ?? null,
      documentIdField: schema["x-document-id-field"] ?? null,
      owner: schema["x-owner"] ?? null,
      file: relative(root, file),
      domain: domainOf(id),
      fields,
    });
  }
  return collections.sort((a, b) => a.id.localeCompare(b.id));
}

/** Writers and owner per collection, from the Firestore ownership contract. */
export function loadOwnership(root) {
  const dir = path.join(root, "tool", "contracts", "firestore_contract",
    "collections");
  const byId = new Map();
  for (const file of walk(dir, (f) => f.endsWith(".json"))) {
    const entry = readJson(file);
    byId.set(entry.id, {
      writerContext: entry.writerContext ?? null,
      writers: entry.exportedFunctions ?? [],
      read: entry.read ?? null,
      write: entry.write ?? null,
    });
  }
  return byId;
}

/** Which collection a reference field such as `eventId` points at. */
export function referenceTargets(collections) {
  const byField = new Map();
  const singular = (id) => id.replace(/ies$/u, "y").replace(/s$/u, "");
  for (const collection of collections) {
    const names = new Set();
    if (collection.documentIdField) names.add(collection.documentIdField);
    names.add(`${singular(collection.id)}Id`);
    for (const name of names) {
      if (!byField.has(name)) byField.set(name, collection.id);
    }
  }
  for (const alias of ["uid", "userId", "linkedUid", "respondentUid"]) {
    if (collections.some((c) => c.id === "users")) byField.set(alias, "users");
  }
  return byField;
}

/** String-literal sets hand-written in code. */
export function codeVocabularies(root) {
  const sets = [];
  const add = (values, file, line, language) => {
    const key = vocabularyKey(values);
    if (key && key.split("|").length >= 3) {
      sets.push({key, file: relative(root, file), line, language});
    }
  };
  const lineOf = (text, index) => text.slice(0, index).split("\n").length;

  const tsRoots = ["functions/src", "website/src", "admin/src",
    "operations/src"];
  const isTsSource = (f) => /\.(ts|tsx|mjs|js)$/u.test(f) &&
    !/\.(test|spec|stories)\.[a-z]+$/u.test(f) &&
    !/[/\\]generated[/\\]/u.test(f) && !f.endsWith(".d.ts");
  const union = /"([^"\n]{1,60})"(?:\s*\|\s*"([^"\n]{1,60})"){2,}/gu;
  const array = /\[\s*(?:(["'])[^"'\n]{1,60}\1\s*,\s*){2,}(["'])[^"'\n]{1,60}\2\s*,?\s*\]/gu;
  for (const base of tsRoots) {
    for (const file of walk(path.join(root, base), isTsSource)) {
      const text = fs.readFileSync(file, "utf8");
      if (isGeneratedText(text)) continue;
      for (const match of text.matchAll(union)) {
        add([...match[0].matchAll(/"([^"\n]+)"/gu)].map((m) => m[1]), file,
          lineOf(text, match.index), "typescript");
      }
      for (const match of text.matchAll(array)) {
        add([...match[0].matchAll(/(["'])([^"'\n]+)\1/gu)].map((m) => m[2]),
          file, lineOf(text, match.index), "typescript");
      }
    }
  }

  const dartRoots = ["lib", "apps", "packages"];
  const isDartSource = (f) => f.endsWith(".dart") &&
    !f.endsWith(".g.dart") && !f.endsWith(".freezed.dart") &&
    !/[/\\](test|integration_test|generated)[/\\]/u.test(f) &&
    !f.endsWith("_test.dart");
  const dartEnum = /\benum\s+(\w+)\s*(?:with\s+[\w, ]+\s*)?(?:implements\s+[\w, <>]+\s*)?\{([^}]*)\}/gu;
  for (const base of dartRoots) {
    for (const file of walk(path.join(root, base), isDartSource)) {
      const text = fs.readFileSync(file, "utf8");
      if (isGeneratedText(text)) continue;
      for (const match of text.matchAll(dartEnum)) {
        const body = match[2].split(";")[0]
          .replace(/\/\/[^\n]*/gu, "").replace(/\/\*[\s\S]*?\*\//gu, "")
          .replace(/@\w+(\([^)]*\))?/gu, "");
        const values = [];
        let depth = 0;
        let token = "";
        for (const char of body) {
          if (char === "(") depth += 1;
          if (char === ")") depth -= 1;
          if (char === "," && depth === 0) {
            values.push(token);
            token = "";
          } else if (depth === 0 && char !== ")") token += char;
        }
        values.push(token);
        add(values.map((v) => v.trim().match(/^[A-Za-z_]\w*/u)?.[0])
          .filter(Boolean), file, lineOf(text, match.index), "dart");
      }
    }
  }

  const rules = path.join(root, "firestore.rules");
  if (fs.existsSync(rules)) {
    const text = fs.readFileSync(rules, "utf8");
    for (const match of text.matchAll(array)) {
      add([...match[0].matchAll(/(["'])([^"'\n]+)\1/gu)].map((m) => m[2]),
        rules, lineOf(text, match.index), "rules");
    }
  }
  return sets;
}

/** Currency codes and the rupee sign written as literals in source. */
export function currencyLiterals(root) {
  const hits = [];
  const keep = (f) => /\.(ts|tsx|mjs|dart)$/u.test(f) &&
    !/\.(test|spec|stories)\.[a-z]+$/u.test(f) && !f.endsWith("_test.dart") &&
    !/[/\\](generated|test|integration_test|stories|fixtures|design_fixtures|catch_test_support)[/\\]/u.test(f) &&
    !/(sampleData|TestFixture|testFixture|Fixture)\.[a-z]+$/u.test(f) &&
    !f.endsWith(".g.dart") && !f.endsWith(".freezed.dart");
  for (const base of ["functions/src", "website/src", "admin/src", "lib",
    "apps", "packages"]) {
    for (const file of walk(path.join(root, base), keep)) {
      const text = fs.readFileSync(file, "utf8");
      if (isGeneratedText(text)) continue;
      const codes = [...text.matchAll(CURRENCY_LITERAL)].map((m) => m[2]);
      const rupees = (text.match(RUPEE_SIGN) ?? []).length;
      if (codes.length || rupees) {
        hits.push({file: relative(root, file), codes: [...new Set(codes)],
          count: codes.length + rupees, rupeeSigns: rupees});
      }
    }
  }
  return hits.sort((a, b) => b.count - a.count);
}

function jaccard(a, b) {
  let shared = 0;
  for (const value of a) if (b.has(value)) shared += 1;
  return {shared, score: shared / (a.size + b.size - shared)};
}

/** Builds the whole map and every finding. */
export function buildDataMap(root) {
  const collections = loadCollections(root);
  const ownership = loadOwnership(root);
  const targets = referenceTargets(collections);

  const contractEnums = walk(path.join(root, "contracts"),
    (f) => f.endsWith(".schema.json"))
    .flatMap((file) => schemaEnums(readJson(file), relative(root, file)));
  const vocabularies = new Map();
  for (const found of contractEnums) {
    const entry = vocabularies.get(found.key) ??
      {key: found.key, values: found.key.split("|"), contract: [], code: []};
    entry.contract.push({file: found.file, pointer: found.pointer,
      field: found.field, kind: found.kind});
    vocabularies.set(found.key, entry);
  }
  const code = codeVocabularies(root);
  for (const found of code) {
    const entry = vocabularies.get(found.key);
    if (entry) entry.code.push(found);
  }

  for (const collection of collections) {
    Object.assign(collection, ownership.get(collection.id) ?? {
      writerContext: null, writers: [], read: null, write: null});
    collection.references = [...new Set(collection.fields
      .map((field) => targets.get(field.name))
      .filter((target) => target && target !== collection.id))];
  }

  // The same vocabulary declared in several contract places, at least one of
  // them inline (a copy rather than a $ref).
  const duplicateVocabularies = [...vocabularies.values()]
    .filter((v) => new Set(v.contract.map((c) => c.file)).size >= 2 &&
      v.contract.some((c) => c.kind === "inline"))
    .map((v) => ({values: v.values,
      fields: [...new Set(v.contract.map((c) => c.field).filter(Boolean))],
      contractCopies: v.contract.length,
      inlineCopies: v.contract.filter((c) => c.kind === "inline").length,
      codeCopies: v.code.length,
      domain: domainOf(v.contract[0].file),
      places: v.contract, code: v.code}))
    .sort((a, b) => (b.inlineCopies + b.codeCopies) -
      (a.inlineCopies + a.codeCopies));

  // A contract vocabulary hand-written again in code.
  const codeCopies = [...vocabularies.values()]
    .filter((v) => v.code.length > 0)
    .map((v) => ({values: v.values, code: v.code,
      domain: domainOf(v.contract[0].file),
      contract: v.contract.slice(0, 3)}))
    .sort((a, b) => b.code.length - a.code.length);

  // Vocabularies that overlap without being equal: often two status sets for
  // one concept.
  const distinct = [...vocabularies.values()]
    .filter((v) => v.values.length >= 3)
    .map((v) => ({...v, set: new Set(v.values)}));
  const overlaps = [];
  for (let i = 0; i < distinct.length; i += 1) {
    for (let j = i + 1; j < distinct.length; j += 1) {
      const {shared, score} = jaccard(distinct[i].set, distinct[j].set);
      if (shared >= 3 && score >= 0.5 && score < 1) {
        overlaps.push({score: Number(score.toFixed(2)), shared,
          domain: domainOf(distinct[i].contract[0].file),
          a: {values: distinct[i].values, where: distinct[i].contract[0]},
          b: {values: distinct[j].values, where: distinct[j].contract[0]}});
      }
    }
  }
  overlaps.sort((a, b) => b.shared - a.shared || b.score - a.score);

  // The same field name stored in many collections: a copy unless the schema
  // says it is one.
  const fieldHomes = new Map();
  for (const collection of collections) {
    for (const field of collection.fields) {
      if (GENERIC_FIELDS.has(field.name) || INFRA_FIELDS.has(field.name) ||
          TIMESTAMP_FIELD.test(field.name) ||
          targets.has(field.name) || /Id$|Ids$|Uid$/u.test(field.name)) {
        continue;
      }
      const homes = fieldHomes.get(field.name) ?? [];
      homes.push({collection: collection.id, type: field.type,
        vocabulary: field.vocabulary});
      fieldHomes.set(field.name, homes);
    }
  }
  const copiedFields = [...fieldHomes.entries()]
    .filter(([, homes]) => homes.length >= 4)
    .map(([name, homes]) => ({name, collections: homes.length,
      vocabularies: new Set(homes.map((h) => h.vocabulary).filter(Boolean))
        .size,
      domains: [...new Set(homes.map((h) => domainOf(h.collection)))],
      homes: homes.map((h) => h.collection)}))
    .sort((a, b) => b.collections - a.collections);

  const currencies = currencyLiterals(root)
    .map((hit) => ({...hit, domain: domainOf(hit.file)}));

  // Per-area totals, so a person can read the web one area at a time.
  const domains = {};
  const bump = (domain, key, by = 1) => {
    domains[domain] ??= {collections: 0, references: 0,
      duplicateVocabularies: 0, codeCopies: 0, overlaps: 0,
      currencyLiteralFiles: 0, referencedBy: {}};
    domains[domain][key] += by;
  };
  for (const c of collections) bump(c.domain, "collections");
  const domainOfCollection = new Map(collections.map((c) => [c.id, c.domain]));
  for (const c of collections) {
    for (const target of c.references) {
      const to = domainOfCollection.get(target);
      if (to && to !== c.domain) {
        bump(c.domain, "references");
        domains[c.domain].referencedBy[to] =
          (domains[c.domain].referencedBy[to] ?? 0) + 1;
      }
    }
  }
  for (const d of duplicateVocabularies) bump(d.domain, "duplicateVocabularies");
  for (const d of codeCopies) bump(d.domain, "codeCopies", d.code.length);
  for (const d of overlaps) bump(d.domain, "overlaps");
  for (const d of currencies) bump(d.domain, "currencyLiteralFiles");

  return {
    generatedFrom: "contracts/firestore, contracts/**/*.schema.json, " +
      "tool/contracts/firestore_contract/collections, source code",
    summary: {
      collections: collections.length,
      fields: collections.reduce((sum, c) => sum + c.fields.length, 0),
      vocabularies: vocabularies.size,
      duplicateVocabularies: duplicateVocabularies.length,
      vocabulariesCopiedInCode: codeCopies.length,
      handWrittenCodeCopies: codeCopies.reduce((s, c) => s + c.code.length, 0),
      overlappingVocabularies: overlaps.length,
      fieldsStoredInFourOrMoreCollections: copiedFields.length,
      filesWithCurrencyLiterals: currencies.length,
    },
    domains,
    collections,
    findings: {duplicateVocabularies, codeCopies, overlaps, copiedFields,
      currencyLiterals: currencies},
  };
}

function short(values, max = 6) {
  return values.length > max ?
    `${values.slice(0, max).join(", ")} … (${values.length})` :
    values.join(", ");
}

/** A readable report of the findings, largest first. */
export function renderReport(map, limit = 25) {
  const s = map.summary;
  const f = map.findings;
  const lines = ["# Data map findings", "",
    `${s.collections} collections, ${s.fields} top-level fields, ` +
    `${s.vocabularies} distinct vocabularies.`, "",
    `## Vocabularies declared more than once (${f.duplicateVocabularies.length})`,
    ""];
  for (const d of f.duplicateVocabularies.slice(0, limit)) {
    lines.push(`- [${d.domain}] \`${d.fields.slice(0, 3).join("/")}\` ` +
      `${short(d.values)}: ${d.inlineCopies} inline of ` +
      `${d.contractCopies} contract places, ` +
      `${d.codeCopies} in code. ` +
      d.places.slice(0, 3).map((p) => `\`${p.file}#${p.pointer}\``)
        .join(", "));
  }
  lines.push("", `## Contract vocabularies hand-written in code ` +
    `(${f.codeCopies.length})`, "");
  for (const c of f.codeCopies.slice(0, limit)) {
    lines.push(`- ${short(c.values)}: ` + c.code.slice(0, 4)
      .map((x) => `\`${x.file}:${x.line}\` (${x.language})`).join(", ") +
      (c.code.length > 4 ? ` and ${c.code.length - 4} more` : ""));
  }
  lines.push("", `## Overlapping vocabularies (${f.overlaps.length})`, "");
  for (const o of f.overlaps.slice(0, limit)) {
    lines.push(`- ${o.shared} shared (${o.score}): [${short(o.a.values)}] ` +
      `\`${o.a.where?.file}\` vs [${short(o.b.values)}] \`${o.b.where?.file}\``);
  }
  lines.push("", `## Fields stored in 4+ collections (${f.copiedFields.length})`,
    "");
  for (const c of f.copiedFields.slice(0, limit)) {
    lines.push(`- \`${c.name}\` in ${c.collections}: ` +
      short(c.homes, 8));
  }
  lines.push("", `## Currency literals in source ` +
    `(${f.currencyLiterals.length} files)`, "");
  for (const c of f.currencyLiterals.slice(0, limit)) {
    lines.push(`- \`${c.file}\`: ${c.count} (${[...c.codes,
      ...(c.rupeeSigns ? ["₹"] : [])].join(", ")})`);
  }
  return `${lines.join("\n")}\n`;
}

const invokedDirectly = process.argv[1] &&
  path.resolve(process.argv[1]) === path.resolve(new URL(import.meta.url)
    .pathname);
if (invokedDirectly) {
  const args = parseArgs(process.argv.slice(2));
  const map = buildDataMap(args.root);
  if (args.json) fs.writeFileSync(args.json, `${JSON.stringify(map)}\n`);
  const report = renderReport(map);
  if (args.report) fs.writeFileSync(args.report, report);
  if (!args.json && !args.report) process.stdout.write(report);
  else process.stdout.write(`${JSON.stringify(map.summary, null, 2)}\n`);
}
