#!/usr/bin/env node
// Finds words nobody reads: a key inside one of the website's copy objects
// (an exported object in website/src/content/*.ts) that no page reads.
//
// TypeScript resolves each read to the key it names, so a short key such as
// `title` counts as read only where that object's own title is. Reads in tests
// and stories do not count. An object handed on whole is followed into the
// type that receives it: the keys that type's readers use count as read, and
// all of them do where the receiver can list any key.
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import ts from "typescript";

const contentDir = "website/src/content";

/** Keys kept although no page reads them, each with its reason. One that is read, or gone, must leave this list. */
const kept = new Map([
  ["hostPricing.cycleDays", "a fact of the fee model that the backend bills by"],
  ["hostPricing.referralTrialDays", "playbookPages.test.ts holds the /refer/ page's words to it"],
  ["publishedLegalContent.operator", "ownerGatedContent.test.mjs holds the legal pages to it"],
  ["publicFormsCopy.brandWord", "for the forms cleanup to delete"],
  ["publicFormsCopy.phonePlaceholder", "for the forms cleanup to delete"],
  ["weddingsCopy.stepTwo.step", "for the weddings page's own cleanup to delete"],
]);

export function unreadCopyKeys(root) {
  const configFile = path.join(root, "website/tsconfig.json");
  const {config} = ts.readConfigFile(configFile, ts.sys.readFile);
  const parsed = ts.parseJsonConfigFileContent(config, ts.sys, path.dirname(configFile));
  // The site's own config leaves out Next's pages and the script that draws the preview cards.
  const pages = [...ts.sys.readDirectory(path.join(root, "website/app"), [".ts", ".tsx"]),
    ...ts.sys.readDirectory(path.join(root, "website/scripts"), [".mjs"])];
  const program = ts.createProgram([...new Set([...parsed.fileNames, ...pages])].filter(isLive), {...parsed.options, allowJs: true, noEmit: true, incremental: false});
  const checker = program.getTypeChecker();
  const website = path.join(root, "website") + path.sep;
  const own = (file) => path.resolve(file.fileName).startsWith(website) && !file.fileName.includes("/node_modules/");
  const sources = program.getSourceFiles().filter((file) => !file.isDeclarationFile && own(file) && isLive(file.fileName));

  // Two names for one key (the object's own and the receiving type's) share a group.
  const parents = new Map();
  const find = (node) => {
    let top = node;
    while (parents.has(top)) top = parents.get(top);
    return top;
  };
  const join = (a, b) => {
    const [x, y] = [find(a), find(b)];
    if (x !== y) parents.set(x, y);
  };
  const read = new Set();
  const nodesOf = (symbol) => checker.getRootSymbols(symbol).flatMap((root) => [root, ...(root.declarations ?? [])]);
  const group = (symbol) => {
    const nodes = nodesOf(symbol);
    nodes.slice(1).forEach((node) => join(nodes[0], node));
    return nodes[0];
  };
  const markRead = (symbol) => { if (symbol) read.add(group(symbol)); };

  const seenDeep = new Set();
  const markAll = (type) => {
    for (const part of parts(type)) {
      if (seenDeep.has(part) || !ownObject(part)) continue;
      seenDeep.add(part);
      if (checker.isArrayType(part) || checker.isTupleType(part)) {
        checker.getTypeArguments(part).forEach(markAll);
        continue;
      }
      for (const property of part.getProperties()) {
        markRead(property);
        markAll(checker.getTypeOfSymbol(property));
      }
    }
  };
  const parts = (type) => type.isUnionOrIntersection() ? type.types.flatMap(parts) : [type];
  const ownObject = (type) => (type.flags & ts.TypeFlags.Object) !== 0 && type.getCallSignatures().length === 0;

  const seenLinks = new Set();
  const link = (from, to) => {
    if (from === to) return;
    if (to.flags & (ts.TypeFlags.Any | ts.TypeFlags.Unknown | ts.TypeFlags.TypeParameter | ts.TypeFlags.NonPrimitive)) {
      markAll(from);
      return;
    }
    for (const a of parts(from)) for (const b of parts(to)) {
      if (a === b || !ownObject(a)) continue;
      if (b.flags & ts.TypeFlags.TypeParameter) { markAll(a); continue; }
      if (!ownObject(b)) continue;
      const key = `${a.id}:${b.id}`;
      if (seenLinks.has(key)) continue;
      seenLinks.add(key);
      const [listA, listB] = [a, b].map((type) => checker.isArrayType(type) || checker.isTupleType(type));
      if (listA || listB) {
        const elementA = checker.getIndexTypeOfType(a, ts.IndexKind.Number);
        const elementB = checker.getIndexTypeOfType(b, ts.IndexKind.Number);
        if (elementA && elementB) link(elementA, elementB);
        continue;
      }
      const index = checker.getIndexTypeOfType(b, ts.IndexKind.String);
      // A receiver generic over the keys, such as Record<Key, string>, can list any of them.
      if (b.objectFlags & ts.ObjectFlags.Mapped && !index && !b.getProperties().length) { markAll(a); continue; }
      for (const property of a.getProperties()) {
        const target = b.getProperty(property.name);
        if (target) {
          join(group(property), group(target));
          // The reads of a shared part's own type are the part's business, and a
          // Record's key has no declaration to follow a read to.
          const declarations = checker.getRootSymbols(target).flatMap((symbol) => symbol.declarations ?? []);
          if (!declarations.length || declarations.some((node) => !own(node.getSourceFile()))) markRead(property);
          link(checker.getTypeOfSymbol(property), checker.getTypeOfSymbol(target));
        } else if (index) {
          markRead(property);
          link(checker.getTypeOfSymbol(property), index);
        }
      }
    }
  };

  const readElement = (node) => {
    const type = checker.getTypeAtLocation(node.expression);
    const names = parts(checker.getTypeAtLocation(node.argumentExpression));
    for (const part of parts(type)) {
      if (!ownObject(part) || checker.isArrayType(part) || checker.isTupleType(part)) continue;
      const literal = names.every((name) => name.isStringLiteral() || name.isNumberLiteral());
      if (literal) names.forEach((name) => markRead(part.getProperty(String(name.value))));
      else part.getProperties().forEach(markRead);
    }
  };
  const readBinding = (node) => {
    const type = checker.getTypeAtLocation(node);
    if (!ts.isObjectBindingPattern(node)) return;
    for (const element of node.elements) {
      if (element.dotDotDotToken) continue;
      const name = element.propertyName ?? element.name;
      if (ts.isIdentifier(name) || ts.isStringLiteral(name)) {
        parts(type).forEach((part) => markRead(part.getProperty(name.text)));
      }
    }
  };

  const visit = (node) => {
    if (ts.isTypeNode(node) && !ts.isExpressionWithTypeArguments(node)) return;
    if (ts.isPropertyAccessExpression(node)) markRead(checker.getSymbolAtLocation(node.name));
    if (ts.isElementAccessExpression(node)) readElement(node);
    if (ts.isObjectBindingPattern(node)) readBinding(node);
    if (ts.isExpression(node) && !ts.isJsxAttributes(node)) {
      const accepted = checker.getContextualType(node);
      if (accepted) link(checker.getTypeAtLocation(node), accepted);
      if (ts.isAsExpression(node) || ts.isSatisfiesExpression(node)) {
        link(checker.getTypeAtLocation(node.expression), checker.getTypeFromTypeNode(node.type));
      }
    }
    if (ts.isForInStatement(node)) markAll(checker.getTypeAtLocation(node.expression));
    ts.forEachChild(node, visit);
  };
  sources.forEach(visit);

  const readGroups = new Set([...read].map(find));
  const unread = [];
  let count = 0;
  const isRead = (symbol) => nodesOf(symbol).some((node) => readGroups.has(find(node)));
  const inspect = (literal, trail, file) => {
    for (const property of literal.properties) {
      if (!ts.isPropertyAssignment(property) && !ts.isShorthandPropertyAssignment(property)) continue;
      const symbol = checker.getSymbolAtLocation(property.name);
      if (!symbol) continue;
      count += 1;
      const at = `${trail}.${symbol.name}`;
      if (!isRead(symbol)) {
        const {line} = file.getLineAndCharacterOfPosition(property.getStart());
        unread.push({file: path.relative(root, file.fileName), key: at, line: line + 1});
      } else if (ts.isPropertyAssignment(property)) {
        objectsIn(property.initializer).forEach((child) => inspect(child, at, file));
      }
    }
  };
  for (const file of sources) {
    if (path.relative(root, path.dirname(file.fileName)) !== contentDir) continue;
    for (const statement of file.statements) {
      if (!ts.isVariableStatement(statement) || !(ts.getCombinedModifierFlags(statement.declarationList.declarations[0]) & ts.ModifierFlags.Export)) continue;
      for (const declaration of statement.declarationList.declarations) {
        if (!declaration.initializer) continue;
        objectsIn(declaration.initializer).forEach((literal) => inspect(literal, declaration.name.getText(), file));
      }
    }
  }
  return {count, unread};
}

/** The object literals an initializer holds, through `as const`, `satisfies` and arrays. */
function objectsIn(node) {
  if (ts.isAsExpression(node) || ts.isSatisfiesExpression(node) || ts.isParenthesizedExpression(node)) return objectsIn(node.expression);
  if (ts.isObjectLiteralExpression(node)) return [node];
  if (ts.isArrayLiteralExpression(node)) return node.elements.flatMap(objectsIn);
  return [];
}

function isLive(file) {
  return !/\.(?:test|stories|typecheck)\.[cm]?[jt]sx?$/u.test(file) && !/\/(?:stories|test|testing)\//u.test(file) &&
    !/smoke[^/]*$/iu.test(file);
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
  if (!fs.existsSync(path.join(root, contentDir))) throw new Error(`${contentDir} is missing`);
  const {count, unread} = unreadCopyKeys(root);
  const stale = [...kept.keys()].filter((key) => !unread.some((item) => item.key === key));
  for (const key of stale) console.error(`${key} is read, or gone. Take it out of the kept list in this check.`);
  const found = unread.filter((item) => !kept.has(item.key));
  for (const {file, key, line} of found) console.error(`${file}:${line} ${key} is never read. Delete it, or show it where it belongs.`);
  if (found.length || stale.length) process.exitCode = 1;
  else console.log(`Website copy keys: ${count - kept.size} of ${count} are read; ${kept.size} are kept for a stated reason.`);
}
