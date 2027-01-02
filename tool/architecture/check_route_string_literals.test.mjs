import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {
  scanFile,
  scanRouteStringLiterals,
} from "./check_route_string_literals.mjs";

test("scanFile flags context navigation with raw path strings", () => {
  const findings = scanFile({
    relativePath: "lib/events/presentation/calendar/calendar_screen.dart",
    source: "void open(BuildContext context) => context.push<void>('/clubs');\n",
  });

  assert.equal(findings.length, 1);
  assert.equal(findings[0].rule, "rawRouteStringLiteral");
  assert.equal(findings[0].route, "/clubs");
});

test("scanFile flags GoRouter navigation with raw path strings", () => {
  const findings = scanFile({
    relativePath: "lib/events/presentation/saved_events_screen.dart",
    source:
      "void open(BuildContext context) => GoRouter.of(context).push('/clubs/club-1');\n",
  });

  assert.equal(findings.length, 1);
  assert.equal(findings[0].route, "/clubs/club-1");
});

test("scanFile allows named routes and route constants", () => {
  const findings = scanFile({
    relativePath: "lib/onboarding/presentation/pages/onboarding_welcome_body.dart",
    source: [
      "context.goNamed(Routes.exploreScreen.name);",
      "context.go(Routes.exploreScreen.path);",
      "GoRouter.of(context).pushNamed(Routes.savedEventsScreen.name);",
    ].join("\n"),
  });

  assert.deepEqual(findings, []);
});

test("scanFile allows raw route paths in route definitions", () => {
  const findings = scanFile({
    relativePath: "packages/catch_pages/lib/frame/routing/consumer_router.dart",
    source: "final path = '/calendar/clubs/:organizerId/events/:eventId';\n",
  });

  assert.deepEqual(findings, []);
});

const host = (source, file = "apps/host/lib/organizer/team_screen.dart") =>
  scanFile({relativePath: file, source}).map((finding) => finding.rule);

test("a Host page is opened over another, never in its place", () => {
  assert.deepEqual(host("context.goNamed(Routes.hostInboxScreen.name);\n"), ["opensInPlace"]);
  assert.deepEqual(host("context.go(\n  Routes.authScreen.path,\n);\n"), ["opensInPlace"]);
  assert.deepEqual(host("router.goNamed(Routes.hostEventsScreen.name);\n"), ["opensInPlace"]);
  assert.deepEqual(
    host("context.pushNamed(Routes.hostInboxScreen.name);\nhostSwitchTo(context, Routes.hostEventsScreen);\n"),
    [],
  );
});

test("a Host page closes through the workspace", () => {
  assert.deepEqual(host("Navigator.of(context).maybePop();\n"), ["closesItself"]);
  assert.deepEqual(host("Navigator.of(context).pop(eventId);\n"), ["closesItself"]);
  assert.deepEqual(host("Navigator.pop(context, true);\n"), ["closesItself"]);
  assert.deepEqual(host("context.canPop() ? context.pop() : null;\n"), ["closesItself", "closesItself"]);
  assert.deepEqual(
    host("hostWorkspaceBack(context);\nNavigator.of(sheetContext).pop(value);\n"),
    [],
  );
  // A sheet's own file may pop itself.
  assert.deepEqual(
    host("Navigator.of(context).pop(value);\n", "apps/host/lib/organizer/team_sheet.dart"),
    [],
  );
});

test("an exception says why, right above the call", () => {
  assert.deepEqual(
    host("// page-route: replaces -- the event is gone.\nrouter.goNamed(Routes.hostEventsScreen.name);\n"),
    [],
  );
  assert.deepEqual(
    host("// page-route: replaces --\nrouter.goNamed(Routes.hostEventsScreen.name);\n"),
    ["opensInPlace"],
  );
  assert.deepEqual(
    host("// page-route: replaces -- the event is gone.\nfinal a = 1;\nrouter.goNamed(Routes.hostEventsScreen.name);\n"),
    ["opensInPlace"],
  );
});

test("the Host's routing folder and the other apps are not held to the Host's rules", () => {
  const source = "context.goNamed(Routes.exploreScreen.name);\nNavigator.of(context).maybePop();\n";
  assert.deepEqual(host(source, "apps/host/lib/routing/host_navigation_workspace.dart"), []);
  assert.deepEqual(host(source, "apps/consumer/lib/explore/explore_screen.dart"), []);
});

test("scanRouteStringLiterals scans production files and skips routing files", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-routes-"));
  // The map puts the pages in their package, so the scan reaches its routing
  // folder and skips it.
  writeFile(
    root,
    "tool/architecture/context_map.json",
    JSON.stringify({roots: {pages: "packages/catch_pages/lib/"}, contexts: []}),
  );
  writeFile(
    root,
    "lib/events/presentation/calendar/calendar_screen.dart",
    "void open(BuildContext context) => context.push('/calendar/clubs/c1/events/e1');\n",
  );
  writeFile(
    root,
    "packages/catch_pages/lib/frame/routing/host_router.dart",
    "final route = GoRoute(path: '/calendar/clubs/:organizerId/events/:eventId');\n",
  );

  const result = scanRouteStringLiterals({root});

  assert.equal(result.checkedFiles, 1);
  assert.equal(result.findings.length, 1);
  assert.equal(
    result.findings[0].path,
    "lib/events/presentation/calendar/calendar_screen.dart",
  );
});

test("scanRouteStringLiterals flags raw route paths in app packages", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-routes-apps-"));
  const source = "void open(BuildContext context) => context.push('/events/e1');\n";
  writeFile(root, "lib/core/kept.dart", "class Kept {}\n");
  writeFile(root, "apps/host/lib/today/today_screen.dart", source);
  writeFile(root, "apps/consumer/lib/explore/explore_screen.dart", source);

  const result = scanRouteStringLiterals({root});

  assert.equal(result.checkedFiles, 3);
  assert.deepEqual(result.findings.map((finding) => finding.path), [
    "apps/consumer/lib/explore/explore_screen.dart",
    "apps/host/lib/today/today_screen.dart",
  ]);
});

function writeFile(root, relativePath, source) {
  const file = path.join(root, relativePath);
  fs.mkdirSync(path.dirname(file), {recursive: true});
  fs.writeFileSync(file, source);
}

test("scanFile flags a back press that does not check there is a page under it", () => {
  const scan = (source) => scanFile({relativePath: "apps/host/lib/a.dart", source});
  assert.equal(scan("onPressed: () => context.pop(),")[0].rule, "uncheckedBack");
  assert.deepEqual(scan("if (context.canPop()) {\n  context.pop();\n}"), []);
  assert.deepEqual(scan("context.canPop() ? context.pop() : null;"), []);
  assert.deepEqual(scan("context.pop(choice);"), []);
});
