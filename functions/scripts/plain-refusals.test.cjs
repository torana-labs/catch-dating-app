// A refusal is the server saying no for a reason: this is full, that changed.
// The apps and the website show the reason only when it reads like a sentence
// for the person; otherwise they show a general line and the reason is lost.
// This checks every refusal against the same rule the website uses, so a new
// one written for engineers fails here instead of being hidden from a host.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const ts = require("typescript");

const functionsRoot = path.resolve(__dirname, "..");
const readerRule = path.resolve(functionsRoot,
  "../packages/web-data/src/errors.ts");

/** Codes that mean the request was understood and turned down. The others are
 * for requests an app should never send, or for something breaking. */
const REFUSALS = new Set(["failed-precondition", "already-exists",
  "resource-exhausted", "aborted", "not-found"]);

/** "Event not found." names a record and leaves the person where they were. */
const ONLY_A_NAME = /\bnot found\b/iu;

/** Read only by our own staff, who also see the error's code. */
const STAFF_ONLY = ["src/domain/sales/", "src/domain/supply/",
  "src/surfaces/admin/", "src/surfaces/ops/", "src/platform/services/"];

/** Not seen by a person in an app, with why. */
const NOT_SHOWN = new Map([
  ["Field assertion retention scope needs reconciliation.",
    "The nightly clean-up job logs it."],
  ["Lodging retention scope needs reconciliation.",
    "The nightly clean-up job logs it."],
  ["X would put operator content in organizer public fields: X. Keep intake " +
    "evidence and review context in the intake record or the review note.",
  "Only publishing a listing from Admin raises it."],
  ["Event roster exceeds supported preview cohort.",
    "The typed answers work left it; it still needs plain words."],
]);

/** The website's own test of whether a message was written for people. */
function websiteRule() {
  const source = ts.transpileModule(fs.readFileSync(readerRule, "utf8"),
    {compilerOptions: {module: ts.ModuleKind.CommonJS,
      target: ts.ScriptTarget.ES2022}}).outputText;
  const loaded = {exports: {}};
  new Function("module", "exports", source)(loaded, loaded.exports);
  return (message) => loaded.exports.publicErrorText(new Error(message), "") !== "";
}

/** A message's text, with X for each part filled in when it runs. */
function messageText(node) {
  if (ts.isStringLiteralLike(node)) return node.text;
  if (ts.isTemplateExpression(node)) {
    return node.head.text +
      node.templateSpans.map((span) => `X${span.literal.text}`).join("");
  }
  if (ts.isParenthesizedExpression(node)) return messageText(node.expression);
  if (ts.isBinaryExpression(node)) {
    const parts = [messageText(node.left), messageText(node.right)];
    return parts.includes(null) ? null : parts.join("");
  }
  return null;
}

function refusals(file, text) {
  const source = ts.createSourceFile(file, text, ts.ScriptTarget.Latest, true);
  const found = [];
  (function visit(node) {
    if (ts.isNewExpression(node) && node.arguments?.length > 1 &&
        node.expression.getText(source) === "HttpsError" &&
        REFUSALS.has(messageText(node.arguments[0]))) {
      const message = messageText(node.arguments[1]);
      const {line} = source.getLineAndCharacterOfPosition(node.getStart());
      if (message !== null) {
        found.push({file, line: line + 1, message,
          code: messageText(node.arguments[0])});
      }
    }
    ts.forEachChild(node, visit);
  })(source);
  return found;
}

function sourceFiles(folder) {
  return fs.readdirSync(folder, {withFileTypes: true}).flatMap((entry) => {
    const file = path.join(folder, entry.name);
    if (entry.isDirectory()) {
      return entry.name === "generated" ? [] : sourceFiles(file);
    }
    return /(?<!\.d|test|[Ff]ixtures?|TestStore)\.ts$/u.test(entry.name) ?
      [file] : [];
  });
}

test("every refusal people can meet is a sentence written for them", () => {
  const readable = websiteRule();
  const all = sourceFiles(path.join(functionsRoot, "src"))
    .map((file) => path.relative(functionsRoot, file))
    .filter((file) => !STAFF_ONLY.some((folder) => file.startsWith(folder)))
    .flatMap((file) => refusals(file,
      fs.readFileSync(path.join(functionsRoot, file), "utf8")));
  assert.ok(all.length > 1000, `Read only ${all.length} refusals.`);
  const hidden = all.filter(({message}) =>
    !readable(message) && !NOT_SHOWN.has(message));
  assert.deepEqual(hidden.map(({file, line, message}) =>
    `${file}:${line} ${message}`), [],
  "The apps hide these. Say what happened and what to do next, without words " +
    "about our own records (INTERNAL_WORDS in packages/web-data).");
  const messages = new Set(all.map(({message}) => message));
  assert.deepEqual([...NOT_SHOWN.keys()].filter((key) => !messages.has(key)),
    [], "These exceptions are no longer needed. Remove them.");
});

test("what isn't there any more is said in a sentence for the person", () => {
  const named = sourceFiles(path.join(functionsRoot, "src"))
    .map((file) => path.relative(functionsRoot, file))
    .filter((file) => !STAFF_ONLY.some((folder) => file.startsWith(folder)))
    .flatMap((file) => refusals(file,
      fs.readFileSync(path.join(functionsRoot, file), "utf8")))
    .filter(({code, message}) =>
      code === "not-found" && ONLY_A_NAME.test(message));
  assert.deepEqual(named.map(({file, line, message}) =>
    `${file}:${line} ${message}`), [],
  "Write for example \"We couldn't find that event. It may have been removed.\"");
});

test("the check reads joined and filled-in messages", () => {
  const readable = websiteRule();
  const [bad, good] = refusals("sample.ts", `
    throw new HttpsError("aborted", "The seat ledger " + "changed.");
    throw new HttpsError("resource-exhausted", \`Only \${cap} people fit.\`);
    throw new HttpsError("invalid-argument", "Invalid cursor.");`);
  assert.equal(readable(bad.message), false);
  assert.equal(good.message, "Only X people fit.");
  assert.equal(readable(good.message), true);
});
