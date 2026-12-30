// Organizer is the product entity and club is one organizer subtype
// (docs/app_architecture.md, Organizer Domain Cutover). The Club-to-Organizer
// renames are done; tool/check_organizer_nomenclature.mjs keeps them done by
// failing on any name either rename would still change. This is that
// detection, kept when the rename codemods retired (#3095; the last commit
// holding them is named in docs/app_architecture.md).
//
// Flutter names (clubNameFindings): Dart files and folders, Dart identifiers
// and localization keys. It keeps:
//
// - names the generated schema contracts declare (clubId, CreateClubRequest),
//   which follow their contracts;
// - the club subtype: OrganizerType.club, run clubs, and the enum constants
//   in keptEnumConstants, which are stored values.
//
// Wire names (wireNameFindings): the field, enum and type names the contracts
// declare, TypeScript identifiers and script file names. It keeps the
// subtype's values, snake_case code keys, generated outputs and the
// clubs-to-organizers migration record.

import ts from "typescript";
import {scanDartSource} from "./dart_source.mjs";

// A club that is the subtype or a run club keeps its name.
const subtypeName = /(?:[Rr]un|Type)Club/u;

// A club organizer is the organizer, not an organizer organizer.
export function renameWord(value) {
  return value
    .replace(/ClubOrganizer/gu, "Organizer")
    .replace(/clubOrganizer/gu, "organizer")
    .replace(/club_organizer/gu, "organizer")
    .replace(/CLUB/gu, "ORGANIZER")
    .replace(/Club/gu, "Organizer")
    .replace(/club/gu, "organizer");
}

const matches = (patterns, file) => patterns.some((pattern) => pattern.test(file));
const renamedPath = (file) => file.split("/")
  .map((segment) => subtypeName.test(segment) ? segment : renameWord(segment)).join("/");

// --- Flutter names -------------------------------------------------------------

const arbPath = "packages/l10n/lib/app_en.arb";
const dartRoots = ["lib/", "test/", "integration_test/", "apps/", "widgetbook/", "packages/", "tool/"];
// Dart files whose paths say organizer; the generated contracts follow their
// contracts and gen-l10n writes the localizations.
const namedRoots = ["lib/", "test/", "integration_test/", "apps/", "widgetbook/", "packages/"];
const unnamed = [/^packages\/platform\/lib\/schema_contracts\//u, /^packages\/l10n\/lib\/generated\//u];
// The tools' tests read synthetic fixture sources; app fixtures say organizer.
const toolFixtures = /^(?:test\/)?tool\/(?:.*\/)?fixtures\//u;
const unread = [/^packages\/l10n\/lib\/generated\//u, toolFixtures];
const contractDeclarations = /^packages\/platform\/lib\/schema_contracts\/generated\//u;
export const keptEnumConstants = new Map([
  ["OrganizerType", new Set(["club"])],
  ["LaunchAccessEventType", new Set(["runClub"])],
]);

const isDart = (file) => file.endsWith(".dart");
const under = (roots, file) => roots.some((root) => file.startsWith(root));
const isFlutterSource = (file) => isDart(file) && under(dartRoots, file) && !matches(unread, file);

/** Dart files whose path says club, and the path each should have. */
export function clubPaths(files) {
  const paths = new Map();
  for (const file of files) {
    if (!isDart(file) || !under(namedRoots, file) || matches(unnamed, file)) continue;
    const next = renamedPath(file);
    if (next !== file) paths.set(file, next);
  }
  return paths;
}

function identifiers(source) {
  return scanDartSource(source).tokens
    .filter((token) => token.kind === "identifier")
    .map((token) => token.identifier);
}

// Names the generated contracts declare keep club, except the app types they
// import, which say organizer everywhere, inside the contracts too.
export function contractKeptNames({files, read}) {
  const dart = files.filter(isFlutterSource);
  const appTypes = new Set();
  for (const file of dart) {
    if (contractDeclarations.test(file)) continue;
    for (const match of read(file).matchAll(/\b(?:class|enum|mixin|typedef|extension(?:\s+type)?)\s+([A-Za-z_]\w*)/gu)) {
      appTypes.add(match[1]);
    }
  }
  const keep = new Set();
  for (const file of dart) {
    if (!contractDeclarations.test(file)) continue;
    for (const name of identifiers(read(file))) {
      if (/club/iu.test(name) && !appTypes.has(name)) keep.add(name);
    }
  }
  return keep;
}

// A kept name keeps its generated private forms too (_clubPhotos).
function isKept(name, keep) {
  return subtypeName.test(name) || keep.has(name) || keep.has(name.replace(/^[_$]+/u, ""));
}

// A kept enum constant stays where its enum qualifies it (OrganizerType.club)
// or declares it.
function isKeptEnumConstant(tokens, index, keptRanges) {
  const token = tokens[index];
  const owner = tokens[index - 2];
  if (tokens[index - 1]?.kind === "member-access" && owner?.kind === "identifier" &&
      keptEnumConstants.get(owner.identifier)?.has(token.identifier)) {
    return true;
  }
  return keptRanges.some(({start, end, names}) =>
    token.offset > start && token.offset < end && names.has(token.identifier));
}

function keptEnumBodies(source) {
  const ranges = [];
  for (const [type, names] of keptEnumConstants) {
    const match = new RegExp(`\\benum\\s+${type}\\b[^{]*\\{`, "u").exec(source);
    if (!match) continue;
    const start = match.index + match[0].length - 1;
    ranges.push({start, end: source.indexOf("}", start), names});
  }
  return ranges;
}

/** Club identifiers in Dart code (not strings or comments) that should say organizer. */
export function remainingClubNames(source, keep) {
  const {tokens} = scanDartSource(source);
  const keptRanges = keptEnumBodies(source);
  const names = new Set();
  for (const [index, token] of tokens.entries()) {
    if (token.kind !== "identifier" || !/club/iu.test(token.identifier)) continue;
    if (isKept(token.identifier, keep)) continue;
    if (isKeptEnumConstant(tokens, index, keptRanges)) continue;
    names.add(token.identifier);
  }
  return [...names];
}

export function clubNameFindings({files, read}) {
  const findings = [];
  for (const file of clubPaths(files).keys()) {
    findings.push({path: file, detail: "Dart file or folder name says club; it is an organizer."});
  }
  const keep = contractKeptNames({files, read});
  for (const file of files) {
    if (!isFlutterSource(file) || contractDeclarations.test(file)) continue;
    const names = remainingClubNames(read(file), keep);
    if (names.length === 0) continue;
    findings.push({path: file, detail: `Dart names say club; they are organizers: ${names.join(", ")}`});
  }
  const keys = files.includes(arbPath)
    ? Object.keys(JSON.parse(read(arbPath)))
      .filter((key) => !key.startsWith("@") && /club/iu.test(key) && !subtypeName.test(key))
    : [];
  if (keys.length > 0) {
    findings.push({path: arbPath, detail: `Localization keys say club; they are organizers: ${keys.join(", ")}`});
  }
  return findings;
}

// --- Wire names ----------------------------------------------------------------

// The subtype's own values and route reservation values a person decides
// (they name dead legacy collections, not fields).
const keptWireNames = new Set(["club", "clubs", "clubsToOrganizersMigration"]);
const generated = [
  /(?:^|\/)node_modules\//u,
  /(?:^|\/)generated\//u,
  /\.g\.dart$/u,
  /\.freezed\.dart$/u,
  /^packages\/l10n\/lib\/generated\//u,
  /^design\/source_packs\//u,
];
// This detection, the nomenclature gate and their tests name club on purpose.
const ownFiles = /^tool\/(?:lib\/organizer_name_findings|check_organizer_nomenclature)(?:\.test)?\.mjs$/u;
// The clubs-to-organizers migration record keeps the names it migrated.
const migrationRecord = [/^contracts\/migrations\//u, /^docs\/migrations\//u];
const excluded = [...generated, ownFiles, toolFixtures, ...migrationRecord];
const scriptFile = /\.(?:ts|tsx|mts|cts|js|jsx|mjs|cjs)$/u;
const contractSchema = /^contracts\/.*\.schema\.json$/u;
const namedScriptFile = /\.(?:ts|tsx|mts|cts|js|jsx|mjs|cjs|css)$|^contracts\/.*\.json$/u;
// Flutter files are clubPaths' to name; Dart takes only string edits.
const flutterRoots = ["lib/", "test/", "integration_test/", "apps/", "widgetbook/", "packages/"];
const isClubWord = (name) => /club/iu.test(name) && !subtypeName.test(name);
// Wire names keep the subtype's values; code identifiers keep snake_case
// names (analytics event keys) but not a variable `club`.
const isWireName = (name) => isClubWord(name) && !keptWireNames.has(name);
const isClubIdentifier = (name) => isClubWord(name) && !/^[a-z0-9]+(?:_[a-z0-9]+)+$/u.test(name);
// A code word is an identifier spelling (clubId, ClubCover, club_posts), not
// the prose word "club" or "Clubs".
const isCodeWord = (word) => /[A-Z_]/u.test(word.replace(/^[A-Z]/u, "")) || /[a-z][A-Z]/u.test(word);

// The names a contract declares: property, definition and enum names and
// titles. Descriptions are prose and keep their words.
export function contractWireNames(schema) {
  const names = new Set();
  const walk = (node) => {
    if (Array.isArray(node)) return node.forEach(walk);
    if (node == null || typeof node !== "object") return;
    for (const [key, value] of Object.entries(node)) {
      if ((key === "properties" || key === "definitions" || key === "$defs") && value != null && typeof value === "object") {
        for (const name of Object.keys(value)) names.add(name);
      }
      if ((key === "required" || key === "enum") && Array.isArray(value)) {
        for (const entry of value) if (typeof entry === "string" && /^[A-Za-z_][\w]*$/u.test(entry)) names.add(entry);
      }
      if ((key === "title" || key === "x-firestore-collection") && typeof value === "string") names.add(value);
      walk(value);
    }
  };
  walk(schema);
  return [...names].filter(isWireName);
}

/** Script and contract files whose name says club, and the name each should have. */
export function clubWirePaths(files) {
  const paths = new Map();
  for (const file of files) {
    if (!namedScriptFile.test(file) || matches(excluded, file) ||
        flutterRoots.some((root) => file.startsWith(root) && !file.startsWith("packages/web"))) continue;
    const next = renamedPath(file);
    if (next !== file) paths.set(file, next);
  }
  return paths;
}

function scriptKind(file) {
  if (/\.tsx$/u.test(file)) return ts.ScriptKind.TSX;
  if (/\.jsx$/u.test(file)) return ts.ScriptKind.JSX;
  if (/\.(?:js|mjs|cjs)$/u.test(file)) return ts.ScriptKind.JS;
  return ts.ScriptKind.TS;
}

/** Every identifier a script declares or uses. */
export function scriptIdentifiers(source, file) {
  const names = new Set();
  if (!/club/iu.test(source)) return names;
  const visit = (node) => {
    if (ts.isIdentifier(node) || ts.isPrivateIdentifier(node)) names.add(node.text);
    ts.forEachChild(node, visit);
  };
  visit(ts.createSourceFile(file, source, ts.ScriptTarget.Latest, true, scriptKind(file)));
  return names;
}

export function wireNameFindings({files, read}) {
  const findings = [];
  for (const file of files) {
    if (matches(excluded, file)) continue;
    if (contractSchema.test(file)) {
      for (const name of contractWireNames(JSON.parse(read(file)))) {
        findings.push({path: file, detail: `The contract declares ${name}; say organizer.`});
      }
    } else if (scriptFile.test(file)) {
      for (const name of scriptIdentifiers(read(file), file)) {
        if (isClubIdentifier(name) && isCodeWord(name)) {
          findings.push({path: file, detail: `${name} names club in code; say organizer.`});
        }
      }
    }
  }
  for (const [from, to] of clubWirePaths(files)) {
    findings.push({path: from, detail: `The file name says club; it is ${to}.`});
  }
  return findings;
}
