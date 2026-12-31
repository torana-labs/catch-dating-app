import assert from "node:assert/strict";
import test from "node:test";
import {
  AnalysisLedger, exitCodeFor, formatDiagnostics, globToRegExp, makeExcludedCheck, optionsExcludes, parseArguments,
} from "./complete_dart_analysis.mjs";

const finding = (file, severity = "INFO", code = "catch_no_positional_widget_finder", offset = 10) => ({
  severity, type: "LINT", code, message: "Use a semantic key.",
  location: {file, offset, length: 6, startLine: 571, startColumn: 37},
});
const errors = (file, list = []) => ({event: "analysis.errors", params: {file, errors: list}});
const status = (isAnalyzing) => ({event: "server.status", params: {analysis: {isAnalyzing}}});

// The case `dart analyze` gets wrong: the server goes idle before the plugin's
// result for a file arrives, and the CLI reports the file clean.
test("results are incomplete until every Dart file has the plugins' notification", () => {
  const ledger = new AnalysisLedger();
  ledger.accept(status(true));
  ledger.accept(errors("/repo/test/a_test.dart"));
  ledger.accept(errors("/repo/test/core_library_test.dart"));
  ledger.accept(errors("/repo/test/a_test.dart"));
  ledger.accept(status(false));
  assert.equal(ledger.complete(), false);
  assert.deepEqual(ledger.incompleteFiles(), ["/repo/test/core_library_test.dart"]);
  ledger.accept(errors("/repo/test/core_library_test.dart", [finding("/repo/test/core_library_test.dart")]));
  assert.equal(ledger.complete(), true);
  assert.equal(ledger.diagnostics().length, 1);
});

test("results are incomplete while the server is analyzing", () => {
  const ledger = new AnalysisLedger();
  ledger.accept(errors("/repo/lib/a.dart"));
  ledger.accept(errors("/repo/lib/a.dart"));
  assert.equal(ledger.complete(), false);
  ledger.accept(status(false));
  assert.equal(ledger.complete(), true);
});

test("an empty analysis never counts as complete", () => {
  const ledger = new AnalysisLedger();
  ledger.accept(status(false));
  assert.equal(ledger.complete(), false);
});

test("a file its options exclude, which the plugins skip, is not waited for", () => {
  const ledger = new AnalysisLedger({isExcluded: (file) => file.endsWith(".g.dart")});
  ledger.accept(errors("/repo/lib/a.dart"));
  ledger.accept(errors("/repo/lib/a.g.dart"));
  ledger.accept(errors("/repo/lib/a.dart"));
  ledger.accept(errors("/repo/pubspec.yaml"));
  ledger.accept(status(false));
  assert.equal(ledger.complete(), true);
});

test("analyzed files leave out whatever the plugins have not reached", () => {
  const ledger = new AnalysisLedger();
  for (const file of ["/repo/lib/a.dart", "/repo/lib/a.dart", "/repo/lib/b.dart", "/repo/pubspec.yaml"]) ledger.accept(errors(file));
  assert.deepEqual(ledger.analyzedFiles("/repo"), ["lib/a.dart"]);
});

test("the latest notification for a file holds its diagnostics", () => {
  const ledger = new AnalysisLedger();
  ledger.accept(errors("/repo/lib/a.dart", [finding("/repo/lib/a.dart", "INFO", "prefer_const_constructors")]));
  ledger.accept(errors("/repo/lib/a.dart", [
    finding("/repo/lib/a.dart", "INFO", "prefer_const_constructors"),
    finding("/repo/lib/a.dart", "WARNING", "catch_no_async_flush_hack", 4),
    {...finding("/repo/lib/a.dart"), type: "TODO", code: "todo"},
  ]));
  assert.deepEqual(ledger.diagnostics().map((error) => error.code), ["catch_no_async_flush_hack", "prefer_const_constructors"]);
});

test("exit codes and formats follow dart analyze", () => {
  const info = [finding("/repo/test/core_library_test.dart")];
  assert.equal(exitCodeFor(info, {fatalInfos: true, fatalWarnings: true}), 1);
  assert.equal(exitCodeFor(info, {fatalInfos: false, fatalWarnings: true}), 0);
  assert.equal(exitCodeFor([finding("/r/a.dart", "WARNING")], {fatalInfos: false, fatalWarnings: true}), 2);
  assert.equal(exitCodeFor([finding("/r/a.dart", "ERROR")], {fatalInfos: false, fatalWarnings: false}), 3);
  assert.equal(formatDiagnostics(info, {format: "machine", cwd: "/repo"}),
    "INFO|LINT|CATCH_NO_POSITIONAL_WIDGET_FINDER|/repo/test/core_library_test.dart|571|37|6|Use a semantic key.\n");
  assert.equal(formatDiagnostics([{...finding("/r|a.dart"), message: "a|b\nc"}], {format: "machine", cwd: "/"}),
    "INFO|LINT|CATCH_NO_POSITIONAL_WIDGET_FINDER|/r\\|a.dart|571|37|6|a\\|b\\nc\n");
  assert.match(formatDiagnostics(info, {format: "default", cwd: "/repo"}),
    /^ {3}info - test\/core_library_test\.dart:571:37 - Use a semantic key\. - catch_no_positional_widget_finder\n\n1 issue found\.\n$/u);
  assert.equal(formatDiagnostics([], {format: "default", cwd: "/repo"}), "\nNo issues found!\n");
});

test("arguments follow dart analyze, and unknown ones are refused", () => {
  assert.deepEqual(parseArguments(["lib", "test", "--fatal-infos"]),
    {targets: ["lib", "test"], fatalInfos: true, fatalWarnings: true, format: "default", timeoutSeconds: 900, filesOut: null});
  assert.equal(parseArguments(["--files-out", "/tmp/files.json"]).filesOut, "/tmp/files.json");
  assert.throws(() => parseArguments(["--files-out"]), /Unknown or incomplete/u);
  assert.deepEqual(parseArguments(["--format", "machine"]).targets, ["."]);
  assert.throws(() => parseArguments(["--fatal"]), /Unknown/u);
  assert.throws(() => parseArguments(["--format", "json"]), /Unsupported/u);
});

test("excludes come from the nearest options file and the repository files it includes", () => {
  const files = {
    "/repo/analysis_options.yaml": "include: package:flutter_lints/flutter.yaml\nanalyzer:\n  exclude:\n" +
      "    - build/**\n    # a comment\n    - '**/*.g.dart'\nlinter:\n  rules:\n    - prefer_single_quotes\n",
    "/repo/apps/host/analysis_options.yaml": "include: ../../analysis_options.yaml\n",
    "/repo/packages/catch_ui/analysis_options.yaml": "include: package:flutter_lints/flutter.yaml\n",
  };
  const read = (file) => {
    if (!(file in files)) throw new Error("missing");
    return files[file];
  };
  assert.deepEqual(optionsExcludes("/repo/analysis_options.yaml", read).map(({glob}) => glob), ["build/**", "**/*.g.dart"]);
  const excluded = makeExcludedCheck({exists: (file) => file in files, read});
  assert.equal(excluded("/repo/apps/host/lib/a.g.dart"), true);
  assert.equal(excluded("/repo/apps/host/lib/a.dart"), false);
  assert.equal(excluded("/repo/build/out.dart"), true);
  assert.equal(excluded("/repo/packages/catch_ui/lib/a.g.dart"), false, "catch_ui's own options exclude nothing");
  assert.equal(globToRegExp("**/*.freezed.dart").test("lib/a/b.freezed.dart"), true);
  assert.equal(globToRegExp("build/**").test("lib/build/a.dart"), false);
});
