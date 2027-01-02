import assert from "node:assert/strict";
import path from "node:path";
import fs from "node:fs";
import os from "node:os";
import test from "node:test";
import {ESLint} from "eslint";
import preset, {correctness, oneWayToWriteDates} from "./eslint.mjs";
import {suppressionFiles} from "../../../tool/web/check_react_ui.mjs";

const cwd = path.resolve(import.meta.dirname, "../../..");
// Rules that need types read real files; these probes exist only here.
const untyped = {files: ["src/**/*.{js,jsx,ts,tsx}"], languageOptions: {parserOptions: {projectService: false}},
  rules: Object.fromEntries(correctness.flatMap((block) => Object.keys(block.rules ?? {}))
    .filter((rule) => rule.startsWith("@typescript-eslint/")).map((rule) => [rule, "off"]))};
const eslint = new ESLint({cwd, overrideConfigFile: true, overrideConfig: [...preset, untyped]});
const lint = (code, filePath = "src/probe.tsx") => eslint.lintText(code, {filePath});
const rules = (results) => results.flatMap((r) => r.messages.map((m) => m.ruleId)).sort();

test("production JSX and createElement controls fail, library composition passes", async () => {
  assert.deepEqual(rules(await lint("export const View = () => <CatchPageBody><CatchText variant='bodyM'>Hello</CatchText></CatchPageBody>;")), []);
  for (const code of ["<div />", "<button />", "React.createElement('input')",
    "createElement('textarea')"]) {
    assert.deepEqual(rules(await lint(`import React, {createElement} from 'react'; export const View = () => ${code};`)), ["react/forbid-elements"]);
  }
  assert.deepEqual(rules(await lint("const text = '<button className=\"fake\" />'; // <input />\nexport {text};")), []);
});

test("dates a screen writes itself fail, numbers and the shared writer pass", async () => {
  const website = new ESLint({cwd, overrideConfigFile: true, overrideConfig: [...preset, oneWayToWriteDates, untyped]});
  const found = async (code) => rules(await website.lintText(code, {filePath: "src/probe.ts"}));
  for (const code of ["new Intl.DateTimeFormat('en-IN').format(at)", "Intl.DateTimeFormat('en-IN').format(at)",
    "new Intl.RelativeTimeFormat('en').format(1, 'day')", "at.toLocaleDateString('en-IN')", "at.toLocaleTimeString()",
    "new Date(at).toLocaleString()", "at.toLocaleString('en-IN', {weekday: 'short'})"]) {
    assert.deepEqual(await found(`export const text = (at) => ${code};`), ["no-restricted-syntax"], code);
  }
  for (const code of ["at.toLocaleString('en-IN')", "at.toLocaleString('en-IN', {maximumFractionDigits: 2})", "weekdayDayMonth(at, zone)"]) {
    assert.deepEqual(await found(`export const text = (at) => ${code};`), [], code);
  }
});

test("hooks that run only sometimes or keep old values fail", async () => {
  assert.deepEqual(rules(await lint("import {useState} from 'react'; export function View({open}) { if (!open) return null; useState(1); return null; }")),
    ["react-hooks/rules-of-hooks"]);
  assert.deepEqual(rules(await lint("import {useCallback} from 'react'; export const useSend = (places) => useCallback(() => places, []);", "src/probe.ts")),
    ["react-hooks/exhaustive-deps"]);
});

test("DOM and component drawing props fail without inline allow markers", async () => {
  const result = await lint("/* eslint-disable */\nexport const View = () => <><div className='box' style={{padding: 8}} /><CatchText className='x' style={{color: 'red'}}>Text</CatchText></>;");
  const findings = rules(result).filter(Boolean);
  assert.equal(findings.filter((r) => r === "react/forbid-dom-props").length, 2);
  assert.equal(findings.filter((r) => r === "react/forbid-component-props").length, 2);
  assert.equal(findings.filter((r) => r === "react/forbid-elements").length, 1);
});

test("D17 table/image families remain usable until their styled components exist", async () => {
  assert.deepEqual(rules(await lint("export const View = () => <><table className='data' style={{width: '100%'}}><tbody><tr><td>Cell</td></tr></tbody></table><img className='photo' style={{width: 24}} src='/test.png' /></>;")), []);
  // The preset scopes only app src; the actual library can draw raw elements.
  assert.equal(rules(await lint("export const View = () => <button />;", "packages/web-ui/src/Probe.tsx")).filter(Boolean).length, 0);
});

test("examples preserve the previous control/class guards and owner-fixture boundary", async () => {
  assert.deepEqual(rules(await lint("export const Story = () => <div><span>Example</span></div>;", "src/probe.stories.tsx")), []);
  assert.deepEqual(rules(await lint("export const Story = () => <button className='x' />;", "src/probe.stories.tsx")), ["react/forbid-dom-props", "react/forbid-elements"]);
  assert.deepEqual(rules(await lint("export const Fixture = () => <button />;", "src/shared/ui/probe.test.tsx")), []);
});

test("both app typecheck pipelines run the replacement gate once", async () => {
  for (const surface of ["website", "admin"]) {
    const {scripts} = JSON.parse(fs.readFileSync(path.join(cwd, surface, "package.json"), "utf8"));
    assert.equal(scripts["check:ui"], `node ../tool/web/check_react_ui.mjs --surface ${surface}`);
    const pipeline = [scripts.pretypecheck, scripts.typecheck].join(" && ").split(" && ");
    assert.equal(pipeline.filter((command) => command === "npm run check:ui").length, 1);
    assert.ok(!Object.values(scripts).some((command) => /check:ui-primitives|check:class-names/.test(command)));
    const actual = new ESLint({cwd: path.join(cwd, surface)});
    const probe = await actual.lintText("export const Probe = () => <div className='x' style={{padding: 8}} />;",
      {filePath: surface === "admin" ? "src/app/App.tsx" : "src/app/CustomFormDomainGate.tsx"});
    assert.deepEqual(rules(probe), ["react/forbid-dom-props", "react/forbid-dom-props", "react/forbid-elements"]);
  }
});

test("a surface that records allowed violations fails", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-suppressions-"));
  try {
    assert.deepEqual(suppressionFiles(root), []);
    fs.writeFileSync(path.join(root, "eslint-suppressions.json"), "{}");
    fs.writeFileSync(path.join(root, "stylelint-suppressions.json"), "{}");
    assert.deepEqual(suppressionFiles(root), ["eslint-suppressions.json", "stylelint-suppressions.json"]);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});

test("only the server's preview card may draw raw elements on the website", async () => {
  const website = new ESLint({cwd: path.join(cwd, "website")});
  const forbids = async (file) => (await website.calculateConfigForFile(file)).rules["react/forbid-elements"][0];
  assert.equal(await forbids("src/server/generatedPreviewCardImage.tsx"), 0);
  for (const file of ["src/server/other.tsx", "src/features/home/HomePage.tsx"]) assert.equal(await forbids(file), 2, file);
});
