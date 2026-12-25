import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {spawnSync} from "node:child_process";
import {fileURLToPath} from "node:url";
import test from "node:test";
import {
  INVENTORY_END_MARKER,
  INVENTORY_START_MARKER,
  extractDocumentedFunctionNames,
  functionExportModules,
  scanFunctionReadmeInventory,
  writeFunctionReadmeInventory,
} from "./check_fn_readme_inventory.mjs";

test("functionExportModules reads the entry point's named re-exports and refuses declarations", (t) => {
  const root = createFixture({
    "functions/src/index.ts": `
      export {
        createEvent,
        updateEvent as updateEventCallable,
      } from "./events/mutateEvent";
    `,
  });
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  assert.deepEqual([...functionExportModules(root)], [
    ["createEvent", "./events/mutateEvent"],
    ["updateEventCallable", "./events/mutateEvent"],
  ]);
  fs.writeFileSync(path.join(root, "functions/src/index.ts"), "export const directCallable = onCall(() => {});\n");
  assert.throws(() => functionExportModules(root), /must not declare/u);
});

test("extractDocumentedFunctionNames reads current inventory rows only", () => {
  const documented = extractDocumentedFunctionNames(
    "`retiredFunction` was removed.\n## Function inventory\n" +
    "| Function | File | Purpose |\n|---|---|---|\n" +
    "| `createEvent` / `updateEvent` | `src/events/` | active |\n" +
    "## History\n| `retiredFunction` | old | old |\n",
  );

  assert.deepEqual([...documented].sort(), ["createEvent", "updateEvent"]);
});

test("scanFunctionReadmeInventory flags exports missing from README", () => {
  const root = createFixture({
    "functions/src/index.ts": `
      export {createEvent, updateEvent} from "./events/mutateEvent";
    `,
    "functions/README.md": "## Function inventory\n| `createEvent` | `src/events/` |\n",
  });

  const result = scanFunctionReadmeInventory({root});

  assert.deepEqual(result.findings.map((finding) => finding.function), [
    "updateEvent",
  ]);
});

test("scanFunctionReadmeInventory passes documented exports", () => {
  const root = createFixture({
    "functions/src/index.ts": `
      export {createEvent, updateEvent} from "./events/mutateEvent";
    `,
    "functions/README.md": "## Function inventory\n| `createEvent` / `updateEvent` | `src/events/` |\n",
  });

  assert.deepEqual(scanFunctionReadmeInventory({root}).findings, []);
});

test("scanFunctionReadmeInventory rejects stale active rows but permits historical mentions", (t) => {
  const root = createFixture({
    "functions/src/index.ts": "export {organizerMomentSweep, dormantSweep} from './moments';\n",
    "functions/README.md": "# Functions\nThe retired `sendEventReminders` cron was replaced.\n" +
      "## Function inventory\n### Scheduled\n" +
      "| Function | File | Schedule |\n|---|---|---|\n" +
      "| `organizerMomentSweep` | `src/moments/` | Current |\n" +
      "| `dormantSweep` | `src/moments/` | Dormant pending activation |\n" +
      "| `sendEventReminders` | `src/events/` | Every 15 minutes |\n",
  });
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  const readme = path.join(root, "functions/README.md");
  const check = () => {
    const result = spawnSync(process.execPath, [
      fileURLToPath(new URL("./check_fn_readme_inventory.mjs", import.meta.url)),
      "--root", root, "--json",
    ], {encoding: "utf8"});
    return {status: result.status, report: JSON.parse(result.stdout)};
  };
  const stale = check();
  assert.equal(stale.status, 1);
  assert.deepEqual(stale.report.findings.map(
    ({rule, function: name}) => [rule, name]),
  [["staleReadmeFunction", "sendEventReminders"]]);
  fs.writeFileSync(readme, fs.readFileSync(readme, "utf8").replace(
    /^\| `sendEventReminders`.*\n/mu, ""));
  const current = check();
  assert.equal(current.status, 0);
  assert.deepEqual(current.report.findings, []);
  assert.deepEqual(current.report.documented, ["dormantSweep", "organizerMomentSweep"]);
});

test("a row that does not say what its function does fails until it is described", (t) => {
  const row = (purpose) => "## Function inventory\n| Function | File | Purpose |\n|---|---|---|\n" +
    `| \`createEvent\` | \`src/events.ts\` | ${purpose} |\n`;
  const root = createFixture({
    "functions/src/index.ts": "export {createEvent} from './events';\n",
    "functions/README.md": row("Not yet described."),
  });
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  const check = () => spawnSync(process.execPath, [
    fileURLToPath(new URL("./check_fn_readme_inventory.mjs", import.meta.url)), "--root", root,
  ], {encoding: "utf8"});
  const undescribed = check();
  assert.equal(undescribed.status, 1);
  assert.match(undescribed.stderr, /createEvent: Say what it does in one sentence/u);
  assert.doesNotMatch(undescribed.stderr, /--write/u, "--write cannot describe a function");
  fs.writeFileSync(path.join(root, "functions/README.md"), row("Creates one event."));
  assert.equal(check().status, 0);
});

test("there is no list of exceptions to add a function to", () => {
  for (const flag of ["--baseline", "--write-baseline"]) {
    const result = spawnSync(process.execPath, [
      fileURLToPath(new URL("./check_fn_readme_inventory.mjs", import.meta.url)), flag,
    ], {encoding: "utf8"});
    assert.equal(result.status, 2);
    assert.match(result.stderr, /Unknown argument/u);
  }
});

const markedReadme = (rows) => "# Functions\n## Function inventory\nIntro prose.\n\n" +
  `${INVENTORY_START_MARKER}\n### Callable\n\n| Function | File | Purpose |\n|---|---|---|\n${rows}` +
  `\nA paragraph between tables stays.\n${INVENTORY_END_MARKER}\n\n## Shared modules\n| \`notAFunction\` | x |\n`;

test("writeFunctionReadmeInventory changes only missing and removed rows", (t) => {
  const root = createFixture({
    "functions/src/index.ts": "export {kept, shared} from './kept';\nexport {added} from './events/added';\n",
    "functions/src/events/added.ts": "export const added = 1;\n",
    "functions/README.md": markedReadme(
      "| `shared` / `retiredPartner` | `src/kept.ts` | Shared row keeps its purpose. |\n" +
      "| `retired` | `src/old.ts` | Gone. |\n" +
      "| `kept` | `src/kept.ts` | Kept as written. |\n"),
  });
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  const readme = path.join(root, "functions/README.md");

  const written = writeFunctionReadmeInventory({root});
  assert.deepEqual([written.changed, written.added, written.removed], [true, ["added"], ["retired", "retiredPartner"]]);
  const source = fs.readFileSync(readme, "utf8");
  assert.equal(source, markedReadme(
    "| `shared` | `src/kept.ts` | Shared row keeps its purpose. |\n" +
    "| `kept` | `src/kept.ts` | Kept as written. |\n").replace(`\n${INVENTORY_END_MARKER}`,
    "\n\n### Not yet described\n\n" +
    "`--write` adds each export missing from this inventory here; move its row to its section and describe it.\n\n" +
    "| Function | File | Purpose |\n|----------|------|---------|\n" +
    "| `added` | `src/events/added.ts` | Not yet described. |\n" + INVENTORY_END_MARKER));
  assert.deepEqual(scanFunctionReadmeInventory({root}).findings.map(({rule, function: name}) => [rule, name]),
    [["undescribedReadmeFunction", "added"]]);
  assert.equal(writeFunctionReadmeInventory({root}).changed, false, "a second write is a no-op");

  // Once the export goes, its undescribed row and the empty section go too.
  fs.writeFileSync(path.join(root, "functions/src/index.ts"), "export {kept, shared} from './kept';\n");
  writeFunctionReadmeInventory({root});
  assert.equal(fs.readFileSync(readme, "utf8"), markedReadme(
    "| `shared` | `src/kept.ts` | Shared row keeps its purpose. |\n" +
    "| `kept` | `src/kept.ts` | Kept as written. |\n"));
});

test("--check fails on drift and names --write, which adds the row and asks for its description", (t) => {
  const root = createFixture({
    "functions/src/index.ts": "export {kept, added} from './kept';\n",
    "functions/README.md": markedReadme("| `kept` | `src/kept.ts` | Kept. |\n| `retired` | `src/old.ts` | Gone. |\n"),
  });
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  const run = (...args) => spawnSync(process.execPath, [
    fileURLToPath(new URL("./check_fn_readme_inventory.mjs", import.meta.url)), "--root", root, ...args,
  ], {encoding: "utf8"});

  const drift = run("--check");
  assert.equal(drift.status, 1);
  assert.match(drift.stderr, /added: functions\/README\.md must list every exported function/);
  assert.match(drift.stderr, /retired: Current functions\/README\.md inventory row has no index\.ts export/);
  assert.match(drift.stderr, /Run `node tool\/audit\/check_fn_readme_inventory\.mjs --write`/);
  assert.equal(run().status, 1, "the default mode is --check");

  const write = run("--write");
  assert.equal(write.status, 1, "the new row still has to be described");
  assert.match(write.stdout, /1 row\(s\) added, 1 removed export\(s\) dropped/);
  assert.match(write.stderr, /added: Say what it does/);
  const readme = path.join(root, "functions/README.md");
  const source = fs.readFileSync(readme, "utf8");
  assert.match(source, /\| `added` \| `src\/kept` \| Not yet described\. \|/);
  assert.doesNotMatch(source, /`retired`/);
  fs.writeFileSync(readme, source.replace("Not yet described. |", "Adds one. |"));
  assert.equal(run("--check").status, 0);
});

test("--write refuses a README without inventory markers", (t) => {
  const original = "## Function inventory\n| `kept` | `src/kept.ts` |\n";
  const root = createFixture({
    "functions/src/index.ts": "export {kept, added} from './kept';\n",
    "functions/README.md": original,
  });
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  const result = spawnSync(process.execPath, [
    fileURLToPath(new URL("./check_fn_readme_inventory.mjs", import.meta.url)),
    "--root", root, "--write",
  ], {encoding: "utf8"});
  assert.equal(result.status, 1);
  assert.match(result.stderr, /needs the .*fn-inventory:start.* markers/);
  assert.equal(fs.readFileSync(path.join(root, "functions/README.md"), "utf8"), original);
});

function createFixture(files) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-fn-readme-"));
  for (const [relativePath, source] of Object.entries(files)) {
    const file = path.join(root, relativePath);
    fs.mkdirSync(path.dirname(file), {recursive: true});
    fs.writeFileSync(file, source);
  }
  return root;
}
