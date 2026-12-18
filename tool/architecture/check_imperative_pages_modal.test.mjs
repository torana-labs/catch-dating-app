import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {scanFile, scanImperativePages} from "./check_imperative_pages_modal.mjs";

const scan = (source) =>
  scanFile({relativePath: "apps/host/lib/x/x_screen.dart", source});

test("a full-screen dialog passes", () => {
  const result = scan(`
void open(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => const PhotoViewer(),
  ),
);
`);
  assert.deepEqual(result.findings, []);
  assert.equal(result.pageRoutes, 1);
});

test("a page on the root navigator passes", () => {
  const result = scan(`
Future<bool?> open(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(builder: (_) => const PhotoEditor()),
    );
`);
  assert.deepEqual(result.findings, []);
});

test("a plain pushed page is flagged", () => {
  const result = scan(`
void open(BuildContext context) => Navigator.of(context).push(
  MaterialPageRoute<void>(builder: (_) => const PlanScreen()),
);
`);
  assert.equal(result.findings.length, 1);
  assert.equal(result.findings[0].rule, "PAGE-ROUTE-001");
  assert.equal(result.findings[0].line, 3);
});

test("a marked in-place page passes and is counted", () => {
  const result = scan(`
void open(BuildContext context) => _push(
  // page-route: in-place -- takes the live event and its callbacks.
  MaterialPageRoute<void>(builder: (_) => const Board()),
);
`);
  assert.deepEqual(result.findings, []);
  assert.equal(result.inPlace, 1);
});

test("a marker without a reason, or too far above, does not count", () => {
  for (const source of [
    `
void open(BuildContext context) => _push(
  // page-route: in-place --
  MaterialPageRoute<void>(builder: (_) => const Board()),
);
`,
    `
// page-route: in-place -- far away.
//
//
//
void open(BuildContext context) => _push(
  MaterialPageRoute<void>(builder: (_) => const Board()),
);
`,
  ]) {
    assert.equal(scan(source).findings.length, 1);
  }
});

test("a type annotation or show clause is not a page route", () => {
  const result = scan(`
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;
void _push(MaterialPageRoute<void> route) {}
`);
  assert.equal(result.pageRoutes, 0);
});

test("the repository scan walks app sources", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "page-route-"));
  const file = path.join(root, "apps/host/lib/x/x_screen.dart");
  fs.mkdirSync(path.dirname(file), {recursive: true});
  fs.writeFileSync(
    file,
    "void f(c) => Navigator.of(c).push(MaterialPageRoute(builder: (_) => A()));\n",
  );
  const result = scanImperativePages({root});
  assert.equal(result.pageRoutes, 1);
  assert.equal(result.findings.length, 1);
});
