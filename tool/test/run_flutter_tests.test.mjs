import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {flutterPackageOf, groupTestsByPackage, parseArgs} from "./run_flutter_tests.mjs";

test("each test path runs from the package that holds it", () => {
  assert.equal(flutterPackageOf("test/core/forms/contract_alignment_test.dart"), ".");
  assert.equal(flutterPackageOf("apps/host/test/organizer/contract_alignment_test.dart"), "apps/host");
  assert.equal(flutterPackageOf("packages/catch_ui/test/foundations/foundations_test.dart"), "packages/catch_ui");
  assert.equal(flutterPackageOf("widgetbook/test/x_test.dart"), "widgetbook");
  assert.deepEqual(groupTestsByPackage([
    "test/a_test.dart",
    "apps/host/test/b_test.dart",
    "test/c_test.dart",
  ]), [
    {packageDir: ".", tests: ["test/a_test.dart", "test/c_test.dart"]},
    {packageDir: "apps/host", tests: ["test/b_test.dart"]},
  ]);
});

test("paths outside the repository are refused", () => {
  assert.throws(() => groupTestsByPackage(["/tmp/x_test.dart"]), /repository-relative/u);
  assert.throws(() => groupTestsByPackage(["test/../../x_test.dart"]), /repository-relative/u);
});

test("flags pass through and --paths-from reads a tests table", () => {
  const readText = () => JSON.stringify({tests: ["apps/host/test/x_test.dart"]});
  assert.deepEqual(parseArgs(["--concurrency=1", "--paths-from", "t.json", "test/y_test.dart"], readText), {
    flags: ["--concurrency=1"],
    tests: ["apps/host/test/x_test.dart", "test/y_test.dart"],
  });
  assert.throws(() => parseArgs(["--concurrency=1"], readText), /at least one test path/u);
  assert.throws(() => parseArgs(["--paths-from", "t.json"], () => "{\"tests\": \"x\"}"), /must hold/u);
});

test("the form contract alignment table names test files that exist", () => {
  const table = JSON.parse(fs.readFileSync(
    new URL("../ci/form_contract_alignment_tests.json", import.meta.url), "utf8"));
  assert.ok(table.tests.length > 0);
  for (const testPath of table.tests) {
    assert.ok(fs.existsSync(new URL(`../../${testPath}`, import.meta.url)), testPath);
  }
});
