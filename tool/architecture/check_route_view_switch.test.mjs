import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {scanFile, scanRouteViewSwitch} from "./check_route_view_switch.mjs";

const screen = (onSelected) => `
class S extends StatelessWidget {
  Widget build(BuildContext context) => CatchViewScreen<V>(
    onSelected: ${onSelected},
  );
}
`;

test("a view screen that switches through its RouteView passes", () => {
  const findings = scanFile({
    relativePath: "apps/host/lib/people/people_screen.dart",
    source: screen("(view) => switchRouteView(context, peopleRouteView, view)"),
  });
  assert.deepEqual(findings, []);
});

test("a view screen that writes its own link is flagged", () => {
  const findings = scanFile({
    relativePath: "apps/host/lib/people/people_screen.dart",
    source: screen("(view) => context.goNamed('x', queryParameters: {'view': view.name})"),
  });
  assert.equal(findings.length, 1);
  assert.equal(findings[0].rule, "VIEW-SWITCH-001");
  assert.equal(findings[0].line, 3);
});

test("a local view screen passes only with a reason", () => {
  const local = screen("(view) => setState(() => _view = view)");
  assert.deepEqual(
    scanFile({
      relativePath: "apps/host/lib/events/rehearsal_practice_screen.dart",
      source: `// view-switch: local -- a rehearsal has no link\n${local}`,
    }),
    [],
  );
  assert.equal(
    scanFile({
      relativePath: "apps/host/lib/events/rehearsal_practice_screen.dart",
      source: `// view-switch: local --\n${local}`,
    }).length,
    1,
  );
});

test("a hand-rolled open*View helper is flagged", () => {
  const findings = scanFile({
    relativePath: "apps/host/lib/live/live_screen.dart",
    source: "void openHostLiveView(BuildContext context, HostLiveView view) {}\n",
  });
  assert.equal(findings.length, 1);
  assert.equal(findings[0].rule, "VIEW-SWITCH-002");
});

test("the scan walks app sources and counts view screens", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "route-view-switch-"));
  const write = (relativePath, source) => {
    const file = path.join(root, relativePath);
    fs.mkdirSync(path.dirname(file), {recursive: true});
    fs.writeFileSync(file, source);
  };
  write("apps/host/lib/a_screen.dart", screen("(v) => switchRouteView(context, r, v)"));
  write("apps/host/lib/b_screen.dart", screen("(v) => context.go('/b')"));
  write("lib/plain.dart", "class Plain {}\n");

  const result = scanRouteViewSwitch({root});
  assert.equal(result.viewScreens, 2);
  assert.deepEqual(
    result.findings.map((finding) => finding.path),
    ["apps/host/lib/b_screen.dart"],
  );
});
