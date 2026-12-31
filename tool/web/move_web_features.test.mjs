import assert from "node:assert/strict";
import test from "node:test";
import {layerOf, planMoves, rewrite} from "./move_web_features.mjs";

const plan = (files) => Object.fromEntries(planMoves(Object.keys(files), (file) => files[file]));

test("a file's layer follows what it is", () => {
  assert.equal(layerOf("a/EventPage.tsx", ""), "ui");
  assert.equal(layerOf("a/useEventPage.ts", ""), "controllers");
  assert.equal(layerOf("a/eventRepository.ts", ""), "api");
  assert.equal(layerOf("a/eventLeads.ts", `const response = await fetch("/api/leads");`), "api");
  assert.equal(layerOf("a/eventResponse.ts", `import schema from "../../../contracts/callable_responses/x_response.schema.json" with {type: "json"};`), "api");
  assert.equal(layerOf("a/eventModel.ts", "export const prefetch = (x) => x.fetch(1);"), "model");
  assert.equal(layerOf("a/event.module.css", ""), null);
});

test("tests and styles follow their file, and a topic folder stays inside ui", () => {
  const at = "website/src/features/events";
  assert.deepEqual(plan({
    [`${at}/eventModel.ts`]: "", [`${at}/eventModel.edge.test.ts`]: "",
    [`${at}/sections/Hero.tsx`]: "", [`${at}/sections/Hero.module.css`]: "",
    [`${at}/ui/Done.tsx`]: "", [`${at}/ui/Done.test.tsx`]: "",
  }), {
    [`${at}/eventModel.ts`]: `${at}/model/eventModel.ts`,
    [`${at}/eventModel.edge.test.ts`]: `${at}/model/eventModel.edge.test.ts`,
    [`${at}/sections/Hero.tsx`]: `${at}/ui/sections/Hero.tsx`,
    [`${at}/sections/Hero.module.css`]: `${at}/ui/sections/Hero.module.css`,
  });
});

test("two files never land on one path", () => {
  assert.throws(() => plan({"admin/src/features/sales/ui/a.ts": "", "admin/src/features/sales/api/a.ts": ""}), /would both be/u);
});

test("imports, mocks and named paths follow the files", () => {
  const moves = new Map([
    ["website/src/features/a/aModel.ts", "website/src/features/a/model/aModel.ts"],
    ["website/src/features/a/APage.tsx", "website/src/features/a/ui/APage.tsx"],
    ["website/src/analytics.ts", "website/src/shared/analytics/analytics.ts"],
  ]);
  const files = new Set([...moves.keys(), "website/src/shared/text.ts", "website/src/analytics/tags.ts"]);
  const folders = new Set(["website", "website/src/shared/contracts/generated"]);
  const after = (file, text) => rewrite(file, text, moves, (it) => files.has(it), (it) => folders.has(it));
  assert.equal(after("website/src/features/a/APage.tsx", `import "./aModel"; vi.mock("../../shared/text"); import("./aModel?again-1");`),
    `import "../model/aModel"; vi.mock("../../../shared/text"); import("../model/aModel?again-1");`);
  assert.equal(after("website/src/features/a/aModel.ts", `resolve(__dirname, "../../.."); from "../../shared/contracts/generated/later"`),
    `resolve(__dirname, "../../../.."); from "../../../shared/contracts/generated/later"`);
  assert.equal(after("website/src/analytics/tags.ts", `from "../analytics"; readFileSync("../contracts/x.json")`),
    `from "../shared/analytics/analytics"; readFileSync("../contracts/x.json")`);
  assert.equal(after("tool/web/check.mjs", `from "../../website/src/features/a/aModel.ts"; "features/a/APage.tsx"; "features/b/APage.tsx"`),
    `from "../../website/src/features/a/model/aModel.ts"; "features/a/ui/APage.tsx"; "features/b/APage.tsx"`);
});
