#!/usr/bin/env node
import fs from "node:fs";
import {createRequire} from "node:module";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {contextPackageRoots, pagesPackageRoots} from "../lib/catch_source_roots.mjs";

const toolDir = path.dirname(fileURLToPath(import.meta.url));
const defaultRepoRoot = path.resolve(toolDir, "../..");
export const functionsSweepsPath =
  "tool/contracts/firestore_read_limit_sweeps.json";

export function hardcodedReadLimits(source, relativePath = "source.dart") {
  const patterns = [
    /\.(?:limit|take)\s*\(\s*(\d+)\s*\)/gu,
    /\bint\s+limit\s*=\s*(\d+)\b/gu,
  ];
  const findings = [];
  for (const pattern of patterns) {
    for (const match of source.matchAll(pattern)) {
      findings.push({
        path: relativePath,
        line: lineNumberForIndex(source, match.index ?? 0),
        value: Number(match[1]),
        expression: match[0],
      });
    }
  }
  return findings.sort((left, right) => left.line - right.line);
}

export function unboundedCollectionReads(
  source,
  relativePath = "source.dart"
) {
  const lines = source.split("\n");
  const findings = [];
  for (let index = 0; index < lines.length; index += 1) {
    const terminal = lines[index].match(/\.(snapshots|get)\s*\(\s*\)/u);
    if (terminal == null) continue;

    let start = index;
    while (start > 0 && index - start < 24) {
      const previous = lines[start - 1];
      if (/^\s*$/u.test(previous)) break;
      if (/^\s*(?:return\b|(?:final|var)\b.*=|\(\)\s*=>)/u.test(previous)) {
        start -= 1;
        break;
      }
      if (/[;}]\s*$/u.test(previous)) break;
      start -= 1;
    }
    const expression = lines.slice(start, index + 1).join("\n");
    const isCollectionQuery =
      /\.(?:where|orderBy)\s*\(/u.test(expression) ||
      /\bquery\s*\.(?:snapshots|get)\s*\(/u.test(expression);
    const isPointRead = /\.doc\s*\(/u.test(expression);
    const isBounded = /\.limit\s*\(/u.test(expression);
    const hasReviewedException =
      /firestore-read-exception:\s*[A-Z0-9-]+/u.test(expression);
    if (
      isCollectionQuery &&
      !isPointRead &&
      !isBounded &&
      !hasReviewedException
    ) {
      findings.push({
        path: relativePath,
        line: index + 1,
        kind: "unbounded",
        expression: `.${terminal[1]}()`,
      });
    }
  }
  return findings;
}

export function validateReadLimits(sources) {
  return sources.flatMap((source) => [
    ...hardcodedReadLimits(source.contents, source.path),
    ...unboundedCollectionReads(source.contents, source.path),
  ]);
}

// ── Functions (TypeScript) pass ─────────────────────────────────────────────
// Firestore query reads in functions/src must be bounded by .limit() (or be an
// aggregation such as .count()), or be a reviewed sweep in
// firestore_read_limit_sweeps.json. The pass reads the syntax tree: it follows
// a .get() receiver (or a transaction.get(query) argument) back through the
// call chain and through local const/let assignments in enclosing scopes.
// Reads it cannot resolve to a collection or query (a query built by another
// function, for example) are not judged.

const queryMethods = new Set([
  "where", "orderBy", "startAfter", "startAt", "endAt", "endBefore",
  "select", "offset", "withConverter",
]);
const boundingMethods = new Set(["limit", "limitToLast", "findNearest"]);
const aggregateMethods = new Set(["count", "aggregate"]);

/** typescript, resolved from functions/node_modules as the Functions lanes
 * install it (the same createRequire route the schema tools use for ajv). */
export function loadTypeScript(repoRoot = defaultRepoRoot) {
  try {
    return createRequire(path.join(repoRoot, "functions", "package.json"))(
      "typescript");
  } catch (error) {
    throw new Error("The Functions read-limit pass needs typescript from " +
      "functions/node_modules: run npm --prefix functions ci. " +
      `(${error.message})`);
  }
}

function unwrapExpression(ts, node) {
  let current = node;
  while (current && (ts.isParenthesizedExpression(current) ||
    ts.isNonNullExpression(current) || ts.isAsExpression(current) ||
    ts.isAwaitExpression(current) || ts.isTypeAssertionExpression(current) ||
    ts.isSatisfiesExpression(current))) {
    current = current.expression;
  }
  return current;
}

/** Method calls from the outermost inwards, and the expression they hang off. */
function callChain(ts, node) {
  const calls = [];
  let current = unwrapExpression(ts, node);
  while (current && ts.isCallExpression(current) &&
    ts.isPropertyAccessExpression(current.expression)) {
    calls.push({name: current.expression.name.text, args: current.arguments});
    current = unwrapExpression(ts, current.expression.expression);
  }
  return {calls, base: current};
}

function isFunctionScope(ts, node) {
  return ts.isSourceFile(node) || ts.isFunctionLike(node);
}

function enclosingScope(ts, node) {
  let current = node.parent;
  while (current && !isFunctionScope(ts, current)) current = current.parent;
  return current;
}

/** The nearest named function, method or variable around a node. */
function enclosingName(ts, node) {
  const names = [];
  for (let current = node.parent; current; current = current.parent) {
    let name = null;
    if ((ts.isFunctionDeclaration(current) || ts.isMethodDeclaration(current) ||
      ts.isClassDeclaration(current) || ts.isGetAccessorDeclaration(current)) &&
      current.name) {
      name = current.name.getText();
    } else if ((ts.isFunctionExpression(current) ||
      ts.isArrowFunction(current)) && current.parent &&
      (ts.isVariableDeclaration(current.parent) ||
        ts.isPropertyAssignment(current.parent) ||
        ts.isPropertyDeclaration(current.parent)) &&
      current.parent.name) {
      name = current.parent.name.getText();
    }
    if (name == null) continue;
    names.unshift(name);
    if (!ts.isMethodDeclaration(current) &&
      !ts.isGetAccessorDeclaration(current)) break;
  }
  return names.length > 0 ? names.join(".") : "<module>";
}

/** const/let initializers and plain assignments, by declaring scope. */
function collectAssignments(ts, sourceFile) {
  const byScope = new Map();
  const record = (scope, name, value) => {
    if (!byScope.has(scope)) byScope.set(scope, new Map());
    const names = byScope.get(scope);
    if (!names.has(name)) names.set(name, []);
    names.get(name).push(value);
  };
  const visit = (node) => {
    if (ts.isVariableDeclaration(node) && ts.isIdentifier(node.name) &&
      node.initializer) {
      record(enclosingScope(ts, node), node.name.text, node.initializer);
    }
    if (ts.isBinaryExpression(node) &&
      node.operatorToken.kind === ts.SyntaxKind.EqualsToken &&
      ts.isIdentifier(node.left)) {
      const declaringScope = declarationScope(ts, node, node.left.text,
        byScope);
      record(declaringScope ?? enclosingScope(ts, node), node.left.text,
        node.right);
    }
    ts.forEachChild(node, visit);
  };
  visit(sourceFile);
  return byScope;
}

function declarationScope(ts, node, name, byScope) {
  for (let scope = enclosingScope(ts, node); scope;
    scope = enclosingScope(ts, scope)) {
    if (byScope.get(scope)?.has(name)) return scope;
    if (ts.isSourceFile(scope)) break;
  }
  return null;
}

/** The where() filters on a chain, as "field op" text. */
function chainFilters(ts, calls) {
  return calls.filter((call) => call.name === "where")
    .map((call) => {
      const [field, op] = call.args;
      if (field == null) return "?";
      const fieldText = ts.isStringLiteralLike(field) ? field.text :
        field.getText();
      const opText = op != null && ts.isStringLiteralLike(op) ? op.text : "";
      return `${fieldText} ${opText}`.trim();
    })
    .reverse();
}

function collectionLabel(ts, call) {
  const [first] = call.args;
  if (first == null) return "<dynamic>";
  if (ts.isStringLiteralLike(first)) return first.text;
  return first.getText();
}

/**
 * Classifies a read target: "point" (a document), "aggregate", "bounded",
 * "unbounded" (a collection or query with no limit) or "unknown".
 */
function classifyRead(ts, node, assignments, depth = 0) {
  const {calls, base} = callChain(ts, node);
  const names = calls.map((call) => call.name);
  if (names.some((name) => aggregateMethods.has(name))) {
    return {kind: "aggregate"};
  }
  if (names.some((name) => boundingMethods.has(name))) return {kind: "bounded"};
  for (const call of calls) {
    if (call.name === "doc") return {kind: "point"};
    if (call.name === "collection" || call.name === "collectionGroup") {
      return {kind: "unbounded", collection: collectionLabel(ts, call),
        filters: chainFilters(ts, calls)};
    }
  }
  if (base && ts.isIdentifier(base) && depth < 4) {
    const values = resolveIdentifier(ts, base, assignments);
    const results = values.map((value) =>
      classifyRead(ts, value, assignments, depth + 1));
    // A paged loop reassigns its query (q = q.startAfter(last)) after a
    // bounded first build; any bounded build bounds the read.
    if (results.some((result) => result.kind === "bounded")) {
      return {kind: "bounded"};
    }
    const unbounded = results.find((result) => result.kind === "unbounded");
    if (unbounded) {
      return {...unbounded,
        filters: [...chainFilters(ts, calls), ...unbounded.filters]};
    }
    if (results.length > 0 &&
      results.every((result) => result.kind === "point")) {
      return {kind: "point"};
    }
    if (results.some((result) => result.kind === "aggregate")) {
      return {kind: "aggregate"};
    }
    if (results.length === 0 &&
      names.some((name) => queryMethods.has(name))) {
      // A query parameter narrowed here but never limited.
      return {kind: "unbounded", collection: base.text,
        filters: chainFilters(ts, calls)};
    }
  }
  return {kind: "unknown"};
}

function resolveIdentifier(ts, identifier, assignments) {
  for (let scope = enclosingScope(ts, identifier); scope;
    scope = enclosingScope(ts, scope)) {
    const values = assignments.get(scope)?.get(identifier.text);
    if (values) {
      // Ignore the read's own assignment (const snap = await q.get()).
      return values.filter((value) =>
        !(identifier.pos >= value.pos && identifier.end <= value.end));
    }
    if (ts.isSourceFile(scope)) break;
  }
  return [];
}

/** Unbounded collection and query reads in one Functions source file. */
export function unboundedFunctionsReads(
  source,
  relativePath = "functions/src/source.ts",
  ts = loadTypeScript(),
) {
  const sourceFile = ts.createSourceFile(relativePath, source,
    ts.ScriptTarget.Latest, true, ts.ScriptKind.TS);
  const assignments = collectAssignments(ts, sourceFile);
  const findings = [];
  const visit = (node) => {
    if (ts.isCallExpression(node) &&
      ts.isPropertyAccessExpression(node.expression) &&
      node.expression.name.text === "get" && node.arguments.length <= 1) {
      const target = node.arguments.length === 0 ?
        node.expression.expression : node.arguments[0];
      const result = classifyRead(ts, target, assignments);
      if (result.kind === "unbounded") {
        const {line} = sourceFile.getLineAndCharacterOfPosition(
          node.getStart(sourceFile));
        findings.push({
          path: relativePath,
          line: line + 1,
          kind: "functions-unbounded",
          function: enclosingName(ts, node),
          collection: result.collection,
          filters: result.filters,
          expression: node.arguments.length === 0 ? ".get()" : ".get(query)",
        });
      }
    }
    ts.forEachChild(node, visit);
  };
  visit(sourceFile);
  return findings;
}

function siteKey(site) {
  return `${site.path}|${site.function}|${site.collection}`;
}

/**
 * Matches findings against the reviewed sweeps. Each entry allows `count`
 * reads (default 1) with its path, function and collection. The list only
 * shrinks: an entry, or part of a count, that no read uses any more fails.
 */
export function applyReviewedSweeps(findings, sweeps) {
  const errors = [];
  const allowed = new Map();
  for (const [index, entry] of (sweeps?.sites ?? []).entries()) {
    const label = `${functionsSweepsPath} sites[${index}]`;
    for (const field of ["path", "function", "collection", "reason"]) {
      if (typeof entry[field] !== "string" || entry[field].trim() === "") {
        errors.push(`${label}: ${field} must be a non-empty string`);
      }
    }
    const count = entry.count ?? 1;
    if (!Number.isInteger(count) || count < 1) {
      errors.push(`${label}: count must be a positive integer`);
    }
    const key = siteKey(entry);
    if (allowed.has(key)) {
      errors.push(`${label}: duplicates another entry for ${key}; ` +
        "raise that entry's count instead");
      continue;
    }
    allowed.set(key, {entry, label, count, used: 0});
  }
  const unlisted = [];
  for (const finding of findings) {
    const slot = allowed.get(siteKey(finding));
    if (slot && slot.used < slot.count) {
      slot.used += 1;
    } else {
      unlisted.push(finding);
    }
  }
  for (const slot of allowed.values()) {
    if (slot.used < slot.count) {
      errors.push(`${slot.label}: allows ${slot.count} read(s) of ` +
        `${slot.entry.collection} in ${slot.entry.path} ` +
        `${slot.entry.function} but finds ${slot.used}; lower its count or ` +
        "remove it (the list only shrinks)");
    }
  }
  return {unlisted, errors};
}

function functionsSources(repoRoot) {
  const root = path.join(repoRoot, "functions", "src");
  if (!fs.existsSync(root)) return [];
  return walk(root)
    .filter((file) => file.endsWith(".ts") && !file.endsWith(".d.ts"))
    .filter((file) => !/\.test\.ts$/u.test(file))
    .filter((file) => !/Fixtures?\.ts$/u.test(path.basename(file)))
    .filter((file) => !file.split(path.sep).some((segment) =>
      segment === "generated" || segment === "testing"))
    .map((file) => ({
      path: path.relative(repoRoot, file).split(path.sep).join("/"),
      contents: fs.readFileSync(file, "utf8"),
    }));
}

export function validateFunctionsReadLimits(sources, sweeps, ts) {
  const findings = sources.flatMap((source) =>
    unboundedFunctionsReads(source.contents, source.path, ts));
  return applyReviewedSweeps(findings, sweeps);
}

function repositorySources(repoRoot) {
  const dartRoots = ["lib", ...pagesPackageRoots(repoRoot), "packages/platform/lib", ...contextPackageRoots(repoRoot)]
    .map((root) => path.join(repoRoot, root))
    .filter((root) => fs.existsSync(root));
  return dartRoots.flatMap((root) => walk(root))
    .filter((file) => file.endsWith(".dart"))
    .filter((file) => file.includes(`${path.sep}data${path.sep}`))
    .filter(
      (file) =>
        file.includes("repository") ||
        path.basename(file) === "event_stream_utils.dart"
    )
    .filter((file) => !file.endsWith(".g.dart"))
    .map((file) => ({
      path: path.relative(repoRoot, file),
      contents: fs.readFileSync(file, "utf8"),
    }));
}

function walk(directory) {
  const files = [];
  for (const entry of fs.readdirSync(directory, {withFileTypes: true})) {
    const absolute = path.join(directory, entry.name);
    if (entry.isDirectory()) files.push(...walk(absolute));
    if (entry.isFile()) files.push(absolute);
  }
  return files;
}

function lineNumberForIndex(source, index) {
  return source.slice(0, index).split("\n").length;
}

function runCli() {
  const rootFlag = process.argv.indexOf("--root");
  const repoRoot = rootFlag >= 0
    ? path.resolve(process.argv[rootFlag + 1])
    : defaultRepoRoot;
  const sources = repositorySources(repoRoot);
  const findings = validateReadLimits(sources);
  const functions = functionsSources(repoRoot);
  const sweeps = JSON.parse(fs.readFileSync(
    path.join(repoRoot, functionsSweepsPath), "utf8"));
  const {unlisted, errors} = validateFunctionsReadLimits(functions, sweeps,
    loadTypeScript(repoRoot));
  if (findings.length > 0 || unlisted.length > 0 || errors.length > 0) {
    console.error("Firestore read-limit policy check failed:");
    for (const finding of findings) {
      const requirement = finding.kind === "unbounded"
        ? "collection read must use ReadLimitPolicy or a reviewed exception"
        : "must use ReadLimitPolicy";
      console.error(`- ${finding.path}:${finding.line}: ` +
        `${finding.expression} ${requirement}`);
    }
    for (const finding of unlisted) {
      console.error(`- ${finding.path}:${finding.line}: ` +
        `${finding.expression} of ${finding.collection} in ` +
        `${finding.function} has no .limit(); bound it, or list a real ` +
        `sweep with a reason in ${functionsSweepsPath}`);
    }
    for (const error of errors) console.error(`- ${error}`);
    process.exitCode = 1;
    return;
  }
  console.log(
    `Firestore read-limit policy check passed across ${sources.length} ` +
      `repository sources and ${functions.length} Functions sources.`
  );
}

if (process.argv[1] === fileURLToPath(import.meta.url)) runCli();
