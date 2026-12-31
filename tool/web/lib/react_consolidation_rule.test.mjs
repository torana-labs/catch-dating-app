import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {test} from "node:test";
import {consolidationFindings, pageStyleSheets} from "./react_consolidation_rule.mjs";

const libraryMeasures = ["t1WithoutStyledReact", "priorityWithoutStyledReact", "headlessControls", "t1WithoutCatalogParity"];
const clean = () => ({
  measures: Object.fromEntries(libraryMeasures.map((name) => [name, {value: 0, ids: []}])),
  inventory: {rows: [
    {id: "packages/web-ui/src/components/CatchButton.tsx::CatchButton", mapping: {kind: "concept", componentId: "catch.button"}},
    {id: "admin/src/features/a/ui/Panel.tsx::Panel", mapping: {kind: "t4", owner: "admin:features/a"}},
  ]},
  styleSheets: [],
});
const probes = [
  ["a clean tree has no findings", () => assert.deepEqual(consolidationFindings(clean()), [])],
  ["every library gate refuses the first contract it measures", () => {
    for (const name of libraryMeasures) {
      const source = clean(); source.measures[name] = {value: 1, ids: ["catch.example"]};
      const findings = consolidationFindings(source);
      assert.equal(findings.length, 1, name);
      assert.match(findings[0], /^catch\.example: /u);
    }
    const missing = clean(); delete missing.measures.headlessControls;
    assert.throws(() => consolidationFindings(missing), /missing canonical measure/u);
  }],
  ["a wrapper and a shared component with one user are refused by name", () => {
    const source = clean();
    source.inventory.rows.push(
      {id: "admin/src/shared/a.tsx::Adapter", mapping: {kind: "adapter", componentId: "catch.button"}},
      {id: "website/src/shared/b.tsx::Single", mapping: {kind: "t4", owner: "website:features/b", move: true}},
    );
    const findings = consolidationFindings(source);
    assert.equal(findings.length, 2);
    assert.match(findings[0], /Adapter: wraps catch\.button/u);
    assert.match(findings[1], /Single: only website:features\/b renders/u);
  }],
  ["a style sheet beside a page is refused, even an empty one", () => {
    const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-page-css-"));
    try {
      for (const file of ["website/src/a/page.css", "admin/src/node_modules/vendor.css", "admin/src/empty.css"]) {
        fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
        fs.writeFileSync(path.join(root, file), "");
      }
      const styleSheets = pageStyleSheets(root);
      assert.deepEqual(styleSheets, ["admin/src/empty.css", "website/src/a/page.css"]);
      assert.equal(consolidationFindings({...clean(), styleSheets}).length, 2);
    } finally { fs.rmSync(root, {recursive: true}); }
  }],
];

export function runConsolidationProbes() {
  for (const [, probe] of probes) probe();
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  for (const [name, probe] of probes) test(name, probe);
}
