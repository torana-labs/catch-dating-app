import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {legacyExportFindings, legacyExports} from "./check_web_ui_legacy_imports.mjs";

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

test("every legacy export is a finding that names its replacement", () => {
  withFixture((root) => {
    assert.deepEqual(legacyExportFindings(root), [
      "@catch/web-ui exports legacy CatchBand (Legacy: use CatchStack; deleted in P7.)",
      "@catch/web-ui exports legacy CatchLegacyText (declared in legacy module CatchLegacyText.tsx)",
      "@catch/web-ui exports legacy CatchSurfaceTone (declared in legacy module CatchLegacyText.tsx)",
      "@catch/web-ui/phone exports legacy oldPhone (Legacy: use phone; deleted in P7.)",
    ]);
  });
});

test("a legacy component the library keeps for its own use passes once no entry point exports it", () => {
  withFixture((root) => {
    fs.writeFileSync(path.join(root, "packages/web-ui/src/index.ts"), "export {CatchStack} from './components/layout';\n");
    fs.writeFileSync(path.join(root, "packages/web-ui/src/phone/index.ts"), "export const phone = 2;\n");
    assert.deepEqual(legacyExportFindings(root), []);
  });
});
