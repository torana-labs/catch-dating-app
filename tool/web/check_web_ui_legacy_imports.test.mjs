import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {
  fixedAllowances,
  legacyExports,
  measure,
  parseBaseline,
  ratchetFindings,
  serializeBaseline,
} from "./check_web_ui_legacy_imports.mjs";

const fixture = {
  "packages/web-ui/package.json": JSON.stringify({
    name: "@catch/web-ui",
    exports: {".": {types: "./src/index.ts"}, "./phone": {types: "./src/phone/index.ts"}},
  }),
  "packages/web-ui/src/index.ts":
    "export * from './components/CatchLegacyText';\nexport {CatchBand, CatchStack} from './components/layout';\n",
  "packages/web-ui/src/components/CatchLegacyText.tsx":
    "export type CatchSurfaceTone = 'surface' | 'raised';\nexport function CatchLegacyText() { return null; }\n",
  "packages/web-ui/src/components/layout.tsx":
    "/** @deprecated Legacy: use CatchStack; deleted in P7. */\nexport function CatchBand() { return null; }\n" +
    "export function CatchStack() { return null; }\n",
  "packages/web-ui/src/phone/index.ts":
    "/** @deprecated Legacy: use phone; deleted in P7. */\nexport const oldPhone = 1;\nexport const phone = 2;\n",
  // The library may use its own legacy exports until P7; it is not a web root.
  "packages/web-ui/src/components/uses.tsx": "import {CatchBand} from '@catch/web-ui';\nexport const x = CatchBand;\n",
  "website/src/a.tsx": "import {CatchBand as Band, CatchStack} from '@catch/web-ui';\nexport const a = [Band, CatchStack];\n",
  "admin/src/b.ts":
    "import * as UI from '@catch/web-ui';\nexport const b = UI.CatchLegacyText;\nexport type T = UI.CatchSurfaceTone;\n" +
    "export const c = UI.CatchStack;\n",
  "website/app/c.ts": "export * from '@catch/web-ui/phone';\n",
  "website/src/clean.ts": "import {CatchStack} from '@catch/web-ui';\nimport {phone} from '@catch/web-ui/phone';\n" +
    "export const d = [CatchStack, phone];\n",
};

function withFixture(run) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "web-ui-legacy-imports-"));
  try {
    for (const [file, source] of Object.entries(fixture)) {
      fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
      fs.writeFileSync(path.join(root, file), source);
    }
    return run(root);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
}

test("legacy exports are the @deprecated and CatchLegacy* module exports of each entry point", () => {
  withFixture((root) => {
    const legacy = legacyExports(root);
    assert.deepEqual([...legacy.get("@catch/web-ui").keys()].sort(), ["CatchBand", "CatchLegacyText", "CatchSurfaceTone"]);
    assert.equal(legacy.get("@catch/web-ui").get("CatchBand"), "Legacy: use CatchStack; deleted in P7.");
    assert.match(legacy.get("@catch/web-ui").get("CatchSurfaceTone"), /legacy module CatchLegacyText\.tsx/u);
    assert.deepEqual([...legacy.get("@catch/web-ui/phone").keys()], ["oldPhone"]);
  });
});

test("named, aliased, namespace and star re-export imports under the web roots are measured", () => {
  withFixture((root) => {
    const measured = measure(root);
    assert.deepEqual(measured.deprecatedExports, ["CatchBand", "CatchLegacyText", "CatchSurfaceTone", "oldPhone"]);
    assert.deepEqual(measured.importers, {
      "admin/src/b.ts": ["CatchLegacyText", "CatchSurfaceTone"],
      "website/app/c.ts": ["oldPhone"],
      "website/src/a.tsx": ["CatchBand"],
    });
  });
});

test("a new legacy import fails with its replacement note; a recorded one passes", () => {
  withFixture((root) => {
    const measured = measure(root);
    const recorded = parseBaseline(JSON.parse(serializeBaseline(measured)));
    assert.deepEqual(ratchetFindings({measured, recorded}), []);
    const fewer = {...recorded, importers: {...recorded.importers}};
    delete fewer.importers["website/src/a.tsx"];
    assert.deepEqual(ratchetFindings({measured, recorded: fewer}), [
      "website/src/a.tsx imports legacy @catch/web-ui export CatchBand (Legacy: use CatchStack; deleted in P7.)",
    ]);
  });
});

test("a new legacy export needs a hand-raised baseline", () => {
  withFixture((root) => {
    const measured = measure(root);
    const recorded = parseBaseline(JSON.parse(serializeBaseline(measured)));
    const findings = ratchetFindings({measured, recorded: {...recorded, deprecatedExports: ["CatchBand"]}});
    assert.equal(findings.length, 3);
    assert.ok(findings.every((finding) => finding.startsWith("new legacy export")));
  });
});

test("the importers record may not grow against the merge base, and fixed entries never fail", () => {
  withFixture((root) => {
    const measured = measure(root);
    const recorded = parseBaseline(JSON.parse(serializeBaseline(measured)));
    const previous = {...recorded, importers: {"admin/src/b.ts": ["CatchLegacyText", "CatchSurfaceTone"]}};
    assert.deepEqual(ratchetFindings({measured, recorded, previous}), [
      "tool/web/web_ui_legacy_imports_baseline.json gained importer website/app/c.ts: oldPhone; the importers record may only shrink",
      "tool/web/web_ui_legacy_imports_baseline.json gained importer website/src/a.tsx: CatchBand; the importers record may only shrink",
    ]);
    const stale = {...recorded, deprecatedExports: [...recorded.deprecatedExports, "CatchGap"],
      importers: {...recorded.importers, "website/src/old.tsx": ["CatchGap"]}};
    assert.deepEqual(ratchetFindings({measured, recorded: stale}), []);
    assert.equal(fixedAllowances({measured, recorded: stale}), 2);
  });
});

test("the baseline rejects a malformed record", () => {
  const valid = {version: 1, owner: "web_surface_architecture",
    targetPhase: "docs/app_architecture.md#phase-library-shims-reach-zero", deprecatedExports: [], importers: {}};
  assert.doesNotThrow(() => parseBaseline(valid));
  assert.throws(() => parseBaseline({...valid, owner: "someone"}), /owner/u);
  assert.throws(() => parseBaseline({...valid, targetPhase: undefined}), /targetPhase/u);
  assert.throws(() => parseBaseline({...valid, deprecatedExports: ["A", "A"]}), /unique export names/u);
  assert.throws(() => parseBaseline({...valid, importers: {"packages/web-ui/src/a.ts": ["A"]}}), /web-root file/u);
  assert.throws(() => parseBaseline({...valid, importers: {"website/src/a.ts": []}}), /web-root file/u);
});
