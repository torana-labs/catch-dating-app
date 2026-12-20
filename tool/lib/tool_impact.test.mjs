import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {planAffected} from "../harness/lib/component_graph.mjs";
import {matchesGlobPath} from "./path_glob.mjs";
import {
  canonicalHarnessFullPaths,
  duplicateCanonicalFullPathOverrides,
  formatAffectedToolGithubOutputs,
  hasExecutableChecks,
  planAffectedToolChecks,
  prerequisiteFingerprint,
  SHARED_CHECK_PREREQUISITES,
  splitSharedPrerequisite,
  projectToolCiRequirements,
  supportedToolCheckSafety,
  supportedToolSetupRequirements,
  toolChecksAreLocalReadonly,
  validateToolCheckSafety,
  validateToolCiRequirements,
} from "./tool_impact.mjs";
import {loadToolsManifest} from "./tools_manifest.mjs";

const productionGraph = JSON.parse(
  fs.readFileSync(new URL("../harness/component_graph.json", import.meta.url), "utf8"),
);
const productionManifest = loadToolsManifest();

function componentGraph() {
  return productionGraph;
}

function manifest(tools, overrides = {}) {
  return {
    version: 1,
    ciImpact: {
      mandatoryCheckIds: ["guard"],
      additionalFullPaths: ["tool/run.mjs"],
      ...overrides,
    },
    tools: [
      {
        id: "guard",
        path: "tool/guard.mjs",
        status: "active",
        checks: ["node tool/guard.mjs"],
        ciRequirements: {repositoryView: "index", setup: ["node"]},
      },
      ...tools,
    ],
  };
}

test("Admin pending inputs select the registered scanner without a full Tools fallback", () => {
  const scanner = productionManifest.tools.find((entry) => entry.id === "web:admin-pending-operations");
  // The graph suite derives and reconciles this scope from frozen feature cases.
  const inputs = productionGraph.classifications.find((entry) => entry.id === "admin-pending-input").paths.include;
  assert.deepEqual([...scanner.impactPaths].sort(), [...inputs].sort());
  assert.ok(scanner.checks.includes("node tool/web/check_admin_pending_operations.mjs --self-test"));
  assert.ok(scanner.checks.includes("node tool/web/check_admin_pending_operations.mjs --check --summary"));
  const cat50Paths = [
    "admin/src/app/App.mutationSession.test.tsx", "admin/src/app/App.session.test.tsx",
    "admin/src/app/App.test.tsx", "admin/src/app/App.tsx", "admin/src/app/sessionRequests.test.tsx",
    "admin/src/app/useAdminSession.test.tsx", "admin/src/app/useAdminSession.ts",
    "admin/src/features/money/controllers/useBillsController.test.tsx",
    "admin/src/features/money/controllers/useBillsController.ts", "admin/src/main.tsx",
    "admin/src/shared/query/queryClient.test.tsx", "admin/src/shared/query/queryClient.tsx",
    "admin/src/shared/query/queryKeys.ts",
  ];
  const expectedIds = [...productionManifest.ciImpact.mandatoryCheckIds, scanner.id,
    "design:icon-family-usage", "web:react-ui-lint", "web:web-ui-legacy-imports"].sort();
  const cases = [...inputs.map((file) => [file]), cat50Paths,
    [...cat50Paths, "tool/docs/check_doc_metadata.mjs"]];
  for (const changedPaths of cases) {
    for (const mode of ["pr", "merge_group", "main", "nightly"]) {
      const graphPlan = planAffected({changedPaths, graph: productionGraph, mode});
      assert.equal(graphPlan.complete, true);
      assert.deepEqual(graphPlan.operations.ciTargets, ["admin", "tools"]);
      const result = planAffectedToolChecks({changedPaths, manifest: productionManifest,
        componentGraph: productionGraph, mode});
      assert.equal(result.mode, "affected", `${changedPaths} ${mode}`);
      assert.deepEqual(result.fullReasons, []);
      assert.deepEqual(result.toolIds, expectedIds);
      assert.ok(result.setupRequirements.includes("root-npm"), "TypeScript must be installed");
    }
  }
});

// #1881 removed a Dart use of an ARB key beside Widgetbook edits. Only the
// Widgetbook paths could select checks then, so the orphaned key reached main.
test("a Dart edit beside a Tools-lane edit still selects the checks that read Dart", () => {
  const changedPaths = ["widgetbook/lib/dashboard/catalog/home.dart", "packages/catch_events/lib/domain/event_formatters.dart"];
  assert.deepEqual(planAffected({changedPaths: [changedPaths[0]], graph: productionGraph, mode: "pr"})
    .operations.ciTargets.includes("tools"), true, "the Widgetbook path is a Tools-lane path");
  const plan = planAffectedToolChecks({changedPaths, manifest: productionManifest, componentGraph: productionGraph});
  assert.equal(plan.mode, "affected");
  for (const id of ["copy:l10n-key-usage", "audit:provider-graph", "audit:backend-errors"]) {
    assert.ok(plan.toolIds.includes(id), id);
  }
  assert.deepEqual(plan.ownersByPath[changedPaths[1]].includes("copy:l10n-key-usage"), true);
});

test("removing all Admin source readers fails closed and unrelated Admin changes stay narrow", () => {
  const broken = structuredClone(productionManifest);
  // Remove every declared reader, including the shared ESLint preset. This
  // keeps the vacuity probe complete when another app-wide check is added.
  const readers = broken.tools.filter((entry) => entry.impactPaths?.some((pattern) =>
    matchesGlobPath("admin/src/app/App.tsx", pattern)));
  assert.ok(readers.some((entry) => entry.id === "web:react-ui-lint"));
  for (const reader of readers) delete reader.impactPaths;
  const result = planAffectedToolChecks({changedPaths: ["admin/src/app/App.tsx"],
    manifest: broken, componentGraph: productionGraph});
  assert.equal(result.mode, "full");
  assert.deepEqual(result.unmappedPaths, ["admin/src/app/App.tsx"]);
  const unrelated = "admin/src/shared/query/queryKeys.ts";
  assert.deepEqual(planAffected({changedPaths: [unrelated], graph: productionGraph, mode: "pr"})
    .operations.ciTargets, ["admin"]);
  const mixed = planAffectedToolChecks({changedPaths: [unrelated, "tool/docs/check_doc_metadata.mjs"],
    manifest: productionManifest, componentGraph: productionGraph});
  assert.equal(mixed.mode, "affected");
  // Non-Tools Admin paths keep their scanner in the React lane.
  assert.deepEqual(mixed.toolIds, [...productionManifest.ciImpact.mandatoryCheckIds].sort());
});

test("primary and declared impact paths select their active owner plus guards", () => {
  const fixture = manifest([
    {
      id: "docs-check",
      path: "tool/docs/check.mjs",
      impactPaths: ["tool/docs/check.test.mjs", "tool/docs/fixtures/**"],
      status: "active",
      checks: ["node tool/docs/check.mjs"],
    },
  ]);
  for (const changedPath of [
    "tool/docs/check.mjs",
    "tool/docs/check.test.mjs",
    "tool/docs/fixtures/example.json",
  ]) {
    const plan = planAffectedToolChecks({
      changedPaths: [changedPath],
      manifest: fixture,
      componentGraph: componentGraph(),
    });
    assert.equal(plan.mode, "affected");
    assert.deepEqual(plan.toolIds, ["docs-check", "guard"]);
  }
});

test("widget variants stay narrow while their comparison consumer closes safely", () => {
  const widgetbookPlan = planAffectedToolChecks({
    changedPaths: ["widgetbook/lib/example.dart"],
    manifest: productionManifest,
    componentGraph: componentGraph(),
  });
  assert.equal(widgetbookPlan.mode, "affected");
  assert.equal(widgetbookPlan.repositoryView, "full");
  assert.deepEqual(widgetbookPlan.setupRequirements, ["node"]);
  for (const id of ["design:widget-variant-inventory",
    "design:widgetbook-contract-refs", "design:section-headers"]) {
    assert.ok(widgetbookPlan.toolIds.includes(id), id);
  }

  const finderPlan = planAffectedToolChecks({
    changedPaths: ["tool/design/generate_widget_variant_inventory.mjs"],
    manifest: productionManifest,
    componentGraph: componentGraph(),
  });
  assert.equal(finderPlan.mode, "affected");
  assert.equal(finderPlan.repositoryView, "full");
  assert.deepEqual(finderPlan.setupRequirements, ["node"]);
  assert.ok(finderPlan.toolIds.includes("design:widget-variant-inventory"));
  assert.ok(finderPlan.toolIds.includes("design:widgetbook-compare-server"));
});

test("design authority ledgers select their exact consuming checks", () => {
  const expectations = new Map([
    ["design/public_surface_behavior.json", ["design:public-surface-behavior"]],
    [
      "design/screens/catch.screens.json",
      [
        "architecture:ui-composition-contracts",
        "design:screen-contracts",
        "design:screen-coverage",
      ],
    ],
    [
      // One file per screen: an entry selects the same checks as the index.
      "design/screens/registry/screens/screen.club.detail.json",
      [
        "architecture:ui-composition-contracts",
        "design:screen-contracts",
        "design:screen-coverage",
        "design:widgetbook-contract-refs",
      ],
    ],
    [
      "design/screens/catch.screens.schema.json",
      ["architecture:ui-composition-contracts", "design:screen-contracts"],
    ],
    [
      "design/screens/screen_coverage.json",
      ["architecture:ui-composition-contracts", "design:screen-coverage"],
    ],
    [
      // The route inventory is derived, not committed: its generator selects
      // every check that reads the routes.
      "tool/ui_capture/check_route_inventory.mjs",
      [
        "architecture:ui-composition-contracts",
        "design:host-shell-coverage",
        "design:screen-contracts",
        "design:screen-coverage",
        "ui-capture:coverage",
        "ui-capture:route-inventory",
      ],
    ],
    [
      "tool/design/screen_top_bar_contracts.json",
      ["architecture:ui-composition-contracts"],
    ],
    [
      "tool/design/screen_top_bar_contracts/contracts/activity_screen.json",
      ["architecture:ui-composition-contracts", "design:screen-top-bar-contracts"],
    ],
    [
      "tool/ui_capture/capture_coverage.json",
      ["design:screen-coverage", "ui-capture:coverage"],
    ],
    [
      "tool/ui_capture/capture_coverage/hostTodayScreen.json",
      ["design:screen-coverage", "ui-capture:coverage", "design:host-shell-coverage"],
    ],
    [
      "tool/design/lib/screen_registries.mjs",
      ["architecture:ui-composition-contracts", "design:screen-contracts", "design:screen-coverage",
        "design:screen-top-bar-contracts", "ui-capture:coverage"],
    ],
  ]);

  for (const [changedPath, expectedIds] of expectations) {
    const plan = planAffectedToolChecks({
      changedPaths: [changedPath],
      manifest: productionManifest,
      componentGraph: componentGraph(),
    });
    assert.equal(plan.mode, "affected", changedPath);
    assert.equal(plan.repositoryView, "full", changedPath);
    for (const expectedId of expectedIds) {
      assert.ok(plan.toolIds.includes(expectedId), `${changedPath} must select ${expectedId}`);
    }
  }

  const combined = planAffectedToolChecks({
    changedPaths: [...expectations.keys(), "widgetbook/lib/example.dart"],
    manifest: productionManifest,
    componentGraph: componentGraph(),
  });
  assert.deepEqual(combined.setupRequirements, [
    "node",
    "flutter",
    "flutter-pub",
    "root-npm",
  ]);
});

// Each input was an unmapped Tools-lane path in main CI history, so any change
// fell back to the full matrix. The listed checks are the ones that read it.
const consumedInputs = new Map([
  ["design/visual_baselines/website/linux/marketing-website-claims-sections--claim-hero.desktop.png",
    ["web:storybook-visuals"]],
  ["design/visual_baselines/website/darwin/marketing-website-claims-sections--claim-hero.desktop.png",
    ["web:storybook-visuals"]],
  ["artifacts/marketing/app-screenshots/host-live-console.png", ["marketing:app-media-sync",
    "marketing:app-screenshot-export", "marketing:hosted-capture-export"]],
  ["tool/design/generated/enforcement_expectations.json", ["design:component-enforcement-coverage",
    "design:lint-enforcement-generate", "lint:catch-ui-plugin-smoke"]],
  ["tool/data/lib/recompute_cli_test_support.mjs", ["data:repair-club-hosts",
    "data:repair-organizer-follower-counts", "data:repair-event-aggregates", "data:repair-review-authors"]],
  ["packages/web-config/firebase.ts", ["web:react-controller-test-targets",
    "web:react-dependency-graph", "web:shared-ui-adoption"]],
]);
// Tool code must not name the Operations runtime tree (operations:boundaries
// enforces that), so sample a file under the owners' declared source glob.
const operationsSource = productionManifest.tools.find((tool) => tool.id === "operations:cli")
  .impactPaths.find((pattern) => pattern.endsWith("/**"));
consumedInputs.set(operationsSource.replace("**", "example.mjs"), ["operations:admin-action-catalog",
  "operations:admin-cli", "operations:cli", "operations:workflow-manifest"]);

test("formerly unmapped inputs select every check that reads them without full fanout", () => {
  const added = new Set([...consumedInputs.values()].flat());
  for (const mode of ["pr", "merge_group", "main"]) {
    for (const [changedPath, readers] of consumedInputs) {
      const plan = planAffectedToolChecks({changedPaths: [changedPath], manifest: productionManifest,
        componentGraph: productionGraph, mode});
      assert.equal(plan.mode, "affected", `${mode}: ${changedPath}`);
      for (const id of [...readers, "operations:boundaries"]) {
        assert.ok(plan.toolIds.includes(id), `${changedPath} must select ${id}`);
      }
    }
  }
  // Reproduce the former fallback: without these declarations every input is unowned.
  const previousManifest = structuredClone(productionManifest);
  for (const tool of previousManifest.tools) {
    if (!added.has(tool.id)) continue;
    tool.impactPaths = (tool.impactPaths ?? []).filter((pattern) =>
      ![...consumedInputs.keys()].some((changedPath) => matchesGlobPath(changedPath, pattern)));
  }
  for (const changedPath of consumedInputs.keys()) {
    const plan = planAffectedToolChecks({changedPaths: [changedPath], manifest: previousManifest,
      componentGraph: productionGraph});
    assert.equal(plan.mode, "full", changedPath);
    assert.deepEqual(plan.unmappedPaths, [changedPath]);
  }
});

test("Widgetbook test source selects the icon scanner and fails closed without its owner", () => {
  const changedPaths = ["widgetbook/test/primitive_goldens_test.dart"];
  const plan = planAffectedToolChecks({changedPaths, manifest: productionManifest,
    componentGraph: productionGraph});
  assert.equal(plan.mode, "affected");
  assert.deepEqual(plan.toolIds,
    [...productionManifest.ciImpact.mandatoryCheckIds, "design:icon-family-usage"].sort());
  const broken = structuredClone(productionManifest);
  delete broken.tools.find(entry => entry.id === "design:icon-family-usage").impactPaths;
  const unowned = planAffectedToolChecks({changedPaths, manifest: broken,
    componentGraph: productionGraph});
  assert.equal(unowned.mode, "full");
  assert.deepEqual(unowned.unmappedPaths, changedPaths);
});

test("Tools-lane inputs that no registered check reads still fail closed", () => {
  // Only React-lane visual checks or Operations tests read these.
  for (const changedPath of [
    "design/visual_baselines/admin/linux/admin-shared-primitives--metric-card-story.mobile.png",
    "design/visual_baselines/webui/linux/catch-web-ui--button.desktop.png",
    "operations/test/test-runner.test.mjs",
  ]) {
    const plan = planAffectedToolChecks({changedPaths: [changedPath], manifest: productionManifest,
      componentGraph: productionGraph});
    assert.equal(plan.mode, "full", changedPath);
    assert.deepEqual(plan.unmappedPaths, [changedPath]);
  }
});

const layoutOwners = new Map([
  ["design:rail-contracts", ["tool/design/check_rail_contracts.mjs",
    "tool/design/check_rail_contracts.test.mjs"]],
  ["design:terminal-padding", ["tool/design/check_terminal_padding.mjs",
    "tool/design/check_terminal_padding.test.mjs"]],
  ["design:screen-gutters", ["tool/design/check_screen_gutters.mjs",
    "tool/design/check_screen_gutters.test.mjs",
    "tool/design/fixtures/screen_gutters/bad_presentation_widget.dart"]],
]);
const layoutPaths = [...layoutOwners.values()].flat();
const layoutPlan = (changedPaths, toolManifest = productionManifest, mode = "pr", full = false) =>
  planAffectedToolChecks({changedPaths, manifest: toolManifest,
    componentGraph: productionGraph, mode, full});

for (const [owner, paths] of layoutOwners) {
  for (const changedPath of paths) {
    test(`layout input selects its Node-only full-source owner: ${changedPath}`, () => {
      for (const mode of ["pr", "merge_group", "main", "nightly"]) {
        const plan = layoutPlan([changedPath], productionManifest, mode);
        assert.equal(plan.mode, "affected", mode);
        assert.deepEqual(plan.fullReasons, []);
        assert.deepEqual(plan.unmappedPaths, []);
        assert.deepEqual(plan.ownersByPath[changedPath], [owner]);
        assert.deepEqual(plan.toolIds, [...productionManifest.ciImpact.mandatoryCheckIds, owner].sort());
        assert.equal(plan.repositoryView, "full");
        assert.deepEqual(plan.setupRequirements, ["node"]);
      }
    });
  }
}

test("layout ownership removal and missing setup retain conservative fallbacks", () => {
  for (const [owner, [source, ...companions]] of layoutOwners) {
    for (const companion of companions) {
      const broken = structuredClone(productionManifest);
      const entry = broken.tools.find(tool => tool.id === owner);
      entry.impactPaths = (entry.impactPaths ?? []).filter(path => path !== companion);
      const plan = layoutPlan([companion], broken);
      assert.equal(plan.mode, "full", companion);
      assert.deepEqual(plan.unmappedPaths, [companion]);
      assert.deepEqual(plan.setupRequirements, supportedToolSetupRequirements);
    }
    const unannotated = structuredClone(productionManifest);
    delete unannotated.tools.find(tool => tool.id === owner).ciRequirements;
    const plan = layoutPlan([source], unannotated);
    assert.equal(plan.mode, "affected");
    assert.equal(plan.repositoryView, "full");
    assert.deepEqual(plan.toolIds, layoutPlan([source]).toolIds);
    assert.deepEqual(plan.setupRequirements, supportedToolSetupRequirements);
  }
});

test("combined layout inputs preserve all owner checks and mixed runtime requirements", () => {
  const combined = layoutPlan(layoutPaths);
  const expectedIds = [...layoutOwners.keys(), ...productionManifest.ciImpact.mandatoryCheckIds].sort();
  assert.equal(combined.mode, "affected");
  assert.deepEqual(combined.toolIds, expectedIds);
  assert.equal(combined.repositoryView, "full");
  assert.deepEqual(combined.setupRequirements, ["node"]);
  const unannotated = structuredClone(productionManifest);
  for (const tool of unannotated.tools) {
    if (layoutOwners.has(tool.id)) delete tool.ciRequirements;
  }
  assert.deepEqual(layoutPlan(layoutPaths, unannotated).toolIds, combined.toolIds);
  for (const [paths, setup] of [
    [["tool/design/check_component_lexicon.mjs"], ["node", "flutter", "flutter-pub", "root-npm"]],
    [["tool/design/check_public_surface_behavior.test.mjs"], ["node", "root-npm"]],
    [["tool/design/check_component_lexicon.mjs", "tool/design/check_public_surface_behavior.test.mjs"],
      ["node", "flutter", "flutter-pub", "root-npm"]],
  ]) {
    const companion = layoutPlan(paths);
    assert.equal(companion.mode, "affected");
    const mixed = layoutPlan([...layoutPaths, ...paths]);
    assert.equal(mixed.mode, "affected");
    assert.deepEqual(mixed.toolIds, [...new Set([...combined.toolIds, ...companion.toolIds])].sort());
    assert.equal(mixed.repositoryView, "full");
    assert.deepEqual(mixed.setupRequirements, setup);
  }
});

test("layout siblings, shared controls and explicit full cannot borrow narrow ownership", () => {
  for (const path of [
    "tool/design/unknown_companion.test.mjs",
    "tool/design/fixtures/screen_gutters/unreviewed.dart",
    "tool/lib/repo_paths.mjs", "tool/lib/tool_impact.mjs", "tool/manifest/manifest.json",
    "tool/harness/component_graph.json", ".github/workflows/ci.yml",
  ]) {
    const plan = layoutPlan([...layoutPaths, path]);
    assert.equal(plan.mode, "full", path);
    assert.ok(plan.fullReasons.length > 0);
    assert.equal(plan.repositoryView, "full");
    assert.deepEqual(plan.setupRequirements, supportedToolSetupRequirements);
    if (path.includes("unknown_companion") || path.includes("unreviewed")) {
      assert.ok(plan.unmappedPaths.includes(path));
    }
  }
  const explicit = layoutPlan(layoutPaths, productionManifest, "nightly", true);
  assert.equal(explicit.mode, "full");
  assert.ok(explicit.fullReasons.includes("full execution was explicitly requested"));
  assert.deepEqual(explicit.setupRequirements, supportedToolSetupRequirements);
});

test("l10n usage changes keep the full source view with Node-only setup", () => {
  for (const changedPath of [
    "tool/copy/check_l10n_key_usage.mjs",
    "tool/copy/check_l10n_key_usage.test.mjs",
    "tool/copy/fixtures/l10n_key_usage/no_orphans/lib/sample.dart",
  ]) {
    const plan = planAffectedToolChecks({
      changedPaths: [changedPath],
      manifest: productionManifest,
      componentGraph: componentGraph(),
    });
    assert.equal(plan.mode, "affected", changedPath);
    assert.equal(plan.repositoryView, "full", changedPath);
    assert.deepEqual(plan.setupRequirements, ["node"], changedPath);
    assert.ok(plan.toolIds.includes("copy:l10n-key-usage"), changedPath);
  }
});

test("provider graph changes keep a bounded Flutter source closure", () => {
  for (const changedPath of [
    "tool/architecture/provider_graph.dart",
  ]) {
    const plan = planAffectedToolChecks({
      changedPaths: [changedPath],
      manifest: productionManifest,
      componentGraph: componentGraph(),
    });
    assert.equal(plan.mode, "affected", changedPath);
    assert.equal(plan.repositoryView, "full", changedPath);
    assert.deepEqual(
      plan.setupRequirements,
      ["node", "flutter", "flutter-pub"],
      changedPath,
    );
    assert.ok(plan.toolIds.includes("audit:provider-graph"), changedPath);
  }
});

test("React dependency graph changes keep a bounded root npm closure", () => {
  // web-ui source also selects design:publish-design-system, whose token build
  // runs `dart format`, so it needs the Flutter SDK as well.
  for (const [changedPath, setup] of [
    ["tool/web/react_dependency_graph.mjs", ["node", "root-npm"]],
    ["tool/web/react_dependency_graph.test.mjs", ["node", "root-npm"]],
    ["packages/web-ui/src/primitives.tsx", ["node", "flutter", "root-npm"]],
    ["packages/web-ui/tsconfig.json", ["node", "flutter", "root-npm"]],
    ["packages/web-ui/package.json", ["node", "flutter", "root-npm"]],
  ]) {
    const plan = planAffectedToolChecks({
      changedPaths: [changedPath],
      manifest: productionManifest,
      componentGraph: componentGraph(),
    });
    assert.equal(plan.mode, "affected", changedPath);
    assert.equal(plan.repositoryView, "full", changedPath);
    assert.deepEqual(plan.setupRequirements, setup, changedPath);
    assert.ok(plan.toolIds.includes("web:react-dependency-graph"), changedPath);
  }
});

test("backend deploy helper repairs preserve checks with only Node setup", () => {
  const changedPaths = [
    "tool/firebase/plan_firebase_deploy_targets.test.mjs",
    "tool/deploy_firebase_targets.sh",
  ];
  const plan = planAffectedToolChecks({
    changedPaths,
    manifest: productionManifest,
    componentGraph: componentGraph(),
  });
  assert.equal(plan.mode, "affected");
  assert.equal(plan.repositoryView, "full");
  assert.deepEqual(plan.setupRequirements, ["node"]);

  // Filling in setup metadata must not remove any direct, mandatory, or
  // transitive check that the previous conservative plan selected.
  const unannotatedManifest = structuredClone(productionManifest);
  for (const id of ["firebase:deploy-target-plan", "firebase:deploy-targets"]) {
    delete unannotatedManifest.tools.find((tool) => tool.id === id).ciRequirements;
  }
  const previousPlan = planAffectedToolChecks({
    changedPaths,
    manifest: unannotatedManifest,
    componentGraph: componentGraph(),
  });
  assert.deepEqual(previousPlan.setupRequirements, supportedToolSetupRequirements);
  assert.deepEqual(
    {...plan, setupRequirements: previousPlan.setupRequirements},
    previousPlan,
  );
});

test("transitive check dependencies are selected once", () => {
  const fixture = manifest([
    {
      id: "owner",
      path: "tool/owner.mjs",
      status: "active",
      checks: ["node tool/owner.mjs"],
      alsoCheckIds: ["dependency"],
    },
    {
      id: "dependency",
      path: "tool/dependency.mjs",
      status: "active",
      checks: ["node tool/dependency.mjs"],
      alsoCheckIds: ["guard"],
    },
  ]);
  const plan = planAffectedToolChecks({
    changedPaths: ["tool/owner.mjs"],
    manifest: fixture,
    componentGraph: componentGraph(),
  });
  assert.deepEqual(plan.toolIds, ["dependency", "guard", "owner"]);
});

test("unmapped lane inputs and control-plane changes fail closed to full", () => {
  const fixture = manifest([]);
  const unmapped = planAffectedToolChecks({
    changedPaths: ["design/screens/catch.screens.json"],
    manifest: fixture,
    componentGraph: componentGraph(),
  });
  assert.equal(unmapped.mode, "full");
  assert.deepEqual(unmapped.unmappedPaths, ["design/screens/catch.screens.json"]);

  const controlPlane = planAffectedToolChecks({
    changedPaths: [".github/workflows/ci.yml"],
    manifest: fixture,
    componentGraph: componentGraph(),
  });
  assert.equal(controlPlane.mode, "full");
  assert.match(controlPlane.fullReasons[0], /control-plane/u);

  const noChecks = planAffectedToolChecks({
    changedPaths: ["tool/no-checks.mjs"],
    manifest: manifest([
      {
        id: "no-checks",
        path: "tool/no-checks.mjs",
        status: "active",
      },
    ]),
    componentGraph: componentGraph(),
  });
  assert.equal(noChecks.mode, "full");
  assert.deepEqual(noChecks.unmappedPaths, ["tool/no-checks.mjs"]);
});

test("a mixed plan cannot hide an unowned lane input behind an owned tool", () => {
  const fixture = manifest([
    {
      id: "docs-check",
      path: "tool/docs/check.mjs",
      status: "active",
      checks: ["node tool/docs/check.mjs"],
    },
  ]);
  const plan = planAffectedToolChecks({
    changedPaths: ["tool/docs/check.mjs", "design/screens/catch.screens.json"],
    manifest: fixture,
    componentGraph: componentGraph(),
  });
  assert.equal(plan.mode, "full");
  assert.deepEqual(plan.unmappedPaths, ["design/screens/catch.screens.json"]);
});

test("non-Tools companion files retain graph guards without a full matrix", () => {
  const fixture = manifest([
    {
      id: "docs-check",
      path: "tool/docs/check.mjs",
      status: "active",
      checks: ["node tool/docs/check.mjs"],
    },
    productionManifest.tools.find((tool) => tool.id === "docs:metadata"),
  ]);
  const plan = planAffectedToolChecks({
    changedPaths: ["tool/docs/check.mjs", "docs/audit_registry/passes.jsonl"],
    manifest: fixture,
    componentGraph: componentGraph(),
  });
  assert.equal(plan.mode, "affected");
  assert.deepEqual(plan.toolLanePaths, ["tool/docs/check.mjs"]);
  assert.deepEqual(plan.ignoredPaths, ["docs/audit_registry/passes.jsonl"]);
});

test("declared full-impact paths cannot be hidden as non-Tools companions", () => {
  const fixture = manifest([
    {
      id: "docs-check",
      path: "tool/docs/check.mjs",
      status: "active",
      checks: ["node tool/docs/check.mjs"],
    },
  ], {
    additionalFullPaths: ["pubspec.lock", "functions/package-lock.json"],
  });

  for (const fullPath of ["pubspec.lock", "functions/package-lock.json"]) {
    const plan = planAffectedToolChecks({
      changedPaths: ["tool/docs/check.mjs", fullPath],
      manifest: fixture,
      componentGraph: componentGraph(),
    });
    assert.equal(plan.mode, "full");
    assert.ok(plan.ignoredPaths.includes(fullPath));
    assert.ok(
      plan.fullReasons.includes(`control-plane path changed: ${fullPath}`),
    );
  }
});

test("tool-lane classification uses the authoritative Harness mode", () => {
  const graph = structuredClone(componentGraph());
  graph.operationProfiles["repo-tooling"].direct.pr = {ciTargets: []};
  const fixture = manifest([
    {
      id: "docs-check",
      path: "tool/docs/check.mjs",
      status: "active",
      checks: ["node tool/docs/check.mjs"],
    },
  ]);
  const main = planAffectedToolChecks({
    changedPaths: ["tool/docs/check.mjs"],
    manifest: fixture,
    componentGraph: graph,
    mode: "main",
  });
  assert.equal(main.mode, "affected");
  assert.equal(main.harnessMode, "main");
  assert.deepEqual(main.toolLanePaths, ["tool/docs/check.mjs"]);

  const pr = planAffectedToolChecks({
    changedPaths: ["tool/docs/check.mjs"],
    manifest: fixture,
    componentGraph: graph,
    mode: "pr",
  });
  // A path the PR mode does not assign to Tools no longer escalates to the
  // full matrix; it still selects the check that declares it.
  assert.equal(pr.mode, "affected");
  assert.deepEqual(pr.ignoredPaths, ["tool/docs/check.mjs"]);
  assert.ok(pr.toolIds.includes("docs-check"));
});

test("explicit full remains full and affected outputs stay bounded", () => {
  const plan = planAffectedToolChecks({
    changedPaths: [],
    manifest: manifest([]),
    componentGraph: componentGraph(),
    full: true,
  });
  assert.equal(plan.mode, "full");
  assert.equal(
    formatAffectedToolGithubOutputs(plan),
    "tool_mode=full\naffected=false\nfull=true\nrepository_view=full\n" +
      `setup_requirements=${JSON.stringify(supportedToolSetupRequirements)}\n`,
  );
  assert.throws(
    () => formatAffectedToolGithubOutputs({complete: false, mode: "affected"}),
    /incomplete affected-tool plan/u,
  );
});

test("CI requirements default to the full setup and union in canonical order", () => {
  assert.deepEqual(projectToolCiRequirements([{id: "legacy"}]), {
    repositoryView: "full",
    setup: [...supportedToolSetupRequirements],
  });
  assert.deepEqual(projectToolCiRequirements([
    {
      id: "node-only",
      ciRequirements: {repositoryView: "index", setup: ["node"]},
    },
    {
      id: "flutter-check",
      ciRequirements: {
        repositoryView: "index",
        setup: ["flutter-pub", "node", "flutter"],
      },
    },
  ]), {
    repositoryView: "index",
    setup: ["node", "flutter", "flutter-pub"],
  });
});

test("affected plans broaden safely across unannotated and transitive tools", () => {
  const legacyDependency = manifest([
    {
      id: "owner",
      path: "tool/owner.mjs",
      status: "active",
      checks: ["node tool/owner.mjs"],
      impactPaths: ["tool/owner.mjs"],
      alsoCheckIds: ["legacy"],
      ciRequirements: {repositoryView: "index", setup: ["node"]},
    },
    {
      id: "legacy",
      path: "tool/legacy.mjs",
      status: "active",
      checks: ["node tool/legacy.mjs"],
    },
  ]);
  const broadened = planAffectedToolChecks({
    changedPaths: ["tool/owner.mjs"],
    manifest: legacyDependency,
    componentGraph: componentGraph(),
  });
  assert.equal(broadened.mode, "affected");
  assert.deepEqual(broadened.toolIds, ["guard", "legacy", "owner"]);
  assert.equal(broadened.repositoryView, "full");
  assert.deepEqual(broadened.setupRequirements, supportedToolSetupRequirements);

  const annotatedDependency = structuredClone(legacyDependency);
  annotatedDependency.tools.find((tool) => tool.id === "legacy").ciRequirements = {
    repositoryView: "index",
    setup: ["node", "root-npm", "playwright"],
  };
  const unioned = planAffectedToolChecks({
    changedPaths: ["tool/owner.mjs"],
    manifest: annotatedDependency,
    componentGraph: componentGraph(),
  });
  assert.equal(unioned.repositoryView, "index");
  assert.deepEqual(unioned.setupRequirements, ["node", "root-npm", "playwright"]);
});

test("CI requirement declarations reject typos and unsafe dependency gaps", () => {
  assert.deepEqual(validateToolCiRequirements({id: "legacy"}), []);
  assert.match(
    validateToolCiRequirements({ciRequirements: null}).join("\n"),
    /must be an object/u,
  );
  const invalid = validateToolCiRequirements({
    id: "invalid",
    ciRequirements: {
      repositoryView: "working-tree",
      setup: ["playwright", "playwright", "mystery"],
      typo: true,
    },
  }).join("\n");
  assert.match(invalid, /unknown fields: typo/u);
  assert.match(invalid, /repositoryView must be full or index/u);
  assert.match(invalid, /must not contain duplicates/u);
  assert.match(invalid, /unknown requirements: mystery/u);
  assert.match(invalid, /must include node/u);
  assert.match(invalid, /playwright requires root-npm/u);
  assert.match(
    validateToolCiRequirements({
      ciRequirements: {
        repositoryView: "index",
        setup: ["node", "flutter-pub"],
      },
    }).join("\n"),
    /flutter-pub requires flutter/u,
  );
});

test("check safety is explicit, local-readonly, and non-redundant", () => {
  const splitSafety = {
    surface: "remote-write",
    checkSafety: "local-readonly",
    checks: ["node --test tool/example.test.mjs"],
  };
  assert.deepEqual(supportedToolCheckSafety, ["local-readonly"]);
  assert.deepEqual(validateToolCheckSafety(splitSafety), []);
  assert.equal(toolChecksAreLocalReadonly(splitSafety), true);
  assert.equal(
    toolChecksAreLocalReadonly({surface: "local-read", checks: ["node --check x.mjs"]}),
    true,
  );
  // Only the closed local-* surfaces count; an old safety label or a remote
  // surface does not.
  for (const tool of [{safety: "local-readonly"}, {surface: "remote-read"}, {surface: "local"}, {}]) {
    assert.equal(toolChecksAreLocalReadonly({...tool, checks: ["node --check x.mjs"]}), false, JSON.stringify(tool));
  }
  assert.equal(
    toolChecksAreLocalReadonly({...splitSafety, checkSafety: "local-readonly-typo"}),
    false,
  );
  for (const checkSafety of [
    null,
    true,
    {},
    [],
    ["local-readonly"],
    "",
    "local",
    "local-readonly-typo",
    "local-writes-generated",
    "remote-readonly",
  ]) {
    assert.match(
      validateToolCheckSafety({...splitSafety, checkSafety}).join("\n"),
      /must be one of local-readonly/u,
    );
  }
  assert.match(
    validateToolCheckSafety({...splitSafety, checks: []}).join("\n"),
    /requires non-empty executable checks/u,
  );
  assert.match(
    validateToolCheckSafety({
      surface: "local-writes-scratch",
      checkSafety: "local-readonly",
      checks: ["node --check x.mjs"],
    }).join("\n"),
    /must be omitted when surface already declares local-only behavior/u,
  );
});

test("GitHub output projection rejects unsafe or noncanonical setup claims", () => {
  const base = {
    complete: true,
    mode: "affected",
    repositoryView: "index",
    setupRequirements: ["node"],
  };
  for (const setupRequirements of [
    ["node", "node"],
    ["flutter", "node"],
    ["node", "flutter-pub"],
    ["node", "playwright"],
  ]) {
    assert.throws(
      () => formatAffectedToolGithubOutputs({...base, setupRequirements}),
      /invalid affected-tool CI requirements/u,
    );
  }
  assert.throws(
    () => formatAffectedToolGithubOutputs({...base, mode: "full"}),
    /invalid affected-tool CI requirements/u,
  );
});

test("inactive or unknown dependencies cannot be selected", () => {
  const fixture = manifest([
    {
      id: "owner",
      path: "tool/owner.mjs",
      status: "active",
      checks: ["node tool/owner.mjs"],
      alsoCheckIds: ["missing"],
    },
  ]);
  assert.throws(
    () => planAffectedToolChecks({
      changedPaths: ["tool/owner.mjs"],
      manifest: fixture,
      componentGraph: componentGraph(),
    }),
    /inactive or unknown tool id: missing/u,
  );
});

test("canonical harness full paths come only from the component graph", () => {
  assert.deepEqual(canonicalHarnessFullPaths(componentGraph()), [
    ".github/**",
    "tool/ci/**",
    "tool/harness/**",
    "tool/harness.mjs",
    "tool/repository_root_manifest.json",
    "tool/manifest/**",
    "tool/tools_manifest.json",
    "tool/lib/path_glob.mjs",
    "tool/lib/tool_impact.mjs",
    "tool/lib/repository_snapshot.mjs",
    "tool/run.mjs",
  ]);
  assert.throws(
    () => canonicalHarnessFullPaths({components: []}),
    /must declare non-empty repo\.harness/u,
  );
});

test("backend control classifications retain every graph check without the full matrix", () => {
  const paths = productionGraph.classifications.find(
    (entry) => entry.id === "backend-delivery-control",
  ).paths.include;
  for (const changedPath of paths) {
    for (const mode of ["pr", "merge_group", "main"]) {
      const plan = planAffectedToolChecks({
        changedPaths: [changedPath], manifest: productionManifest,
        componentGraph: productionGraph, mode,
      });
      assert.equal(plan.mode, "affected", `${mode}: ${changedPath}`);
      const graphPlan = planAffected({
        changedPaths: [changedPath], graph: productionGraph, mode,
      });
      for (const id of graphPlan.operations.checkIds) {
        assert.ok(plan.toolIds.includes(id), `${changedPath} omitted ${id}`);
      }
      assert.ok(plan.toolIds.includes("ci:web-hosting-delivery-package"));
      assert.ok(plan.toolIds.length < 40, `${changedPath} selected ${plan.toolIds.length}`);
      assert.deepEqual(plan.setupRequirements, ["node", "root-npm"]);
    }
  }
});

test("mixed dedicated workflow changes retain policy wiring in the affected Tools owner", () => {
  const workflows = productionGraph.classifications.filter(
    (entry) => entry.id.startsWith("dedicated-") && entry.id.endsWith("-workflow"),
  ).flatMap((entry) => entry.paths.include);
  assert.deepEqual([...workflows].sort(), [
    ".github/workflows/app-build-matrix.yml",
    ".github/workflows/capture-freshness-ci.yml",
    ".github/workflows/contracts-ci.yml",
    ".github/workflows/firestore-rules-ci.yml",
    ".github/workflows/flutter-ci.yml",
    ".github/workflows/functions-ci.yml",
    ".github/workflows/operations-ci.yml",
    ".github/workflows/react-surface-validation.yml",
    ".github/workflows/visual-integration-ci.yml",
  ]);
  for (const workflow of workflows) {
    const plan = planAffectedToolChecks({
      changedPaths: ["tool/docs/check_doc_metadata.mjs", workflow],
      manifest: productionManifest, componentGraph: productionGraph,
    });
    assert.equal(plan.mode, "affected", workflow);
    assert.ok(plan.toolIds.includes("agent:harness-v2"), workflow);
    assert.ok(plan.toolIds.includes("meta:tool-manifest"), workflow);
  }
});

test("graph checks expand dependencies and fail when a required check is unavailable", () => {
  const graph = structuredClone(productionGraph);
  graph.operationProfiles["repo-tooling"].direct.pr.checkIds = ["required"];
  const fixture = manifest([
    {id: "owner", path: "tool/owner.mjs", status: "active", checks: ["node owner"]},
    {id: "required", path: "tool/required.mjs", status: "active",
      checks: ["node required"], alsoCheckIds: ["dependency"]},
    {id: "dependency", path: "tool/dependency.mjs", status: "active",
      checks: ["node dependency"]},
  ]);
  const options = {changedPaths: ["tool/owner.mjs"], manifest: fixture, componentGraph: graph};
  assert.deepEqual(planAffectedToolChecks(options).toolIds,
    ["dependency", "guard", "owner", "required"]);
  for (const status of ["retired", "missing"]) {
    const invalid = structuredClone(fixture);
    if (status === "missing") invalid.tools = invalid.tools.filter((tool) => tool.id !== "required");
    else invalid.tools.find((tool) => tool.id === "required").status = status;
    assert.throws(() => planAffectedToolChecks({...options, manifest: invalid}),
      /inactive or unknown tool id: required/u);
  }
});

test("shared controls and unknown companions still force full backend validation", () => {
  for (const companion of [
    ".github/workflows/ci.yml", ".github/workflows/unknown.yml",
    "tool/ci/delivery_core.mjs", "tool/harness/component_graph.json",
    "package-lock.json", "unowned-input.xyz",
  ]) {
    const plan = planAffectedToolChecks({
      changedPaths: [".github/workflows/_backend-deploy.yml", companion],
      manifest: productionManifest, componentGraph: productionGraph,
    });
    assert.equal(plan.mode, "full", companion);
  }
  assert.equal(planAffectedToolChecks({
    changedPaths: [".github/workflows/_backend-deploy.yml"],
    manifest: productionManifest, componentGraph: productionGraph, mode: "nightly", full: true,
  }).mode, "full");
});

test("active check ownership rejects vacuous shell commands", () => {
  assert.equal(hasExecutableChecks({checks: ["node tool/check.mjs"]}), true);
  for (const checks of [undefined, [], [""], ["   "]]) {
    assert.equal(hasExecutableChecks({checks}), false);
  }
});

test("additional full paths cannot duplicate canonical harness authority", () => {
  const fixture = manifest([], {additionalFullPaths: ["tool/ci/**", "tool/run.mjs"]});
  assert.deepEqual(
    duplicateCanonicalFullPathOverrides({
      manifest: fixture,
      componentGraph: componentGraph(),
    }),
    ["tool/ci/**", "tool/run.mjs"],
  );
});

test("a change no Tools-lane path owns runs the mandatory checks, not the full matrix", () => {
  // #1772 (a website footer) and #1777 ran all six Tools buckets this way.
  const changedPaths = [
    "website/src/shared/site/PublicSiteChrome.tsx",
    "website/src/features/events/EventDetailPage.tsx",
  ];
  const plan = planAffectedToolChecks({changedPaths, manifest: productionManifest,
    componentGraph: productionGraph});
  assert.deepEqual(plan.toolLanePaths, []);
  assert.equal(plan.mode, "affected");
  assert.deepEqual(plan.fullReasons, []);
  for (const id of productionManifest.ciImpact.mandatoryCheckIds) {
    assert.ok(plan.toolIds.includes(id), `mandatory ${id}`);
  }
  assert.ok(plan.toolIds.length < 40, `expected a narrow plan, got ${plan.toolIds.length} checks`);

  // A Tools input that a check declares through a rule's appliesTo selects it;
  // a path no check declares stays ignored instead of escalating.
  const registry = planAffectedToolChecks({
    changedPaths: ["design/website/components.json", "docs/marketing_website_architecture.md"],
    manifest: productionManifest, componentGraph: productionGraph});
  assert.equal(registry.mode, "affected");
  assert.deepEqual(registry.unmappedPaths, []);
  assert.ok(registry.ownersByPath["design/website/components.json"]?.length > 0);
  assert.ok(registry.toolIds.includes("design:component-lexicon"), registry.toolIds.join(", "));
  assert.ok(registry.ignoredPaths.includes("design/website/components.json"));

  // An unresolved change set is unknown and still fails closed.
  const empty = planAffectedToolChecks({changedPaths: [], manifest: productionManifest,
    componentGraph: productionGraph});
  assert.equal(empty.mode, "full");
  assert.deepEqual(empty.fullReasons, ["no changed paths were resolved"]);
});

test("a check's shared Functions build splits from the work after it", () => {
  const [build] = SHARED_CHECK_PREREQUISITES;
  assert.equal(build.command, "npm --prefix functions run build");
  assert.deepEqual(splitSharedPrerequisite("npm --prefix functions run build && node --test tool/data/x.test.mjs"),
    {prerequisite: build, rest: "node --test tool/data/x.test.mjs"});
  assert.deepEqual(splitSharedPrerequisite("npm --prefix functions run build"), {prerequisite: build, rest: null});
  // Only the exact leading command counts: anything else runs as written.
  for (const command of ["node --test a.mjs", "npm --prefix functions run build:watch && node a.mjs",
    "npm --prefix functions run lint && npm --prefix functions run build", "npm --prefix functions run build; node a.mjs"]) {
    assert.deepEqual(splitSharedPrerequisite(command), {prerequisite: null, rest: command});
  }
});

test("every manifest check that starts with the Functions build keeps the rest of its command", () => {
  const manifest = loadToolsManifest();
  const split = manifest.tools.filter((tool) => tool.status === "active").flatMap((tool) => tool.checks ?? [])
    .map((command) => ({command, ...splitSharedPrerequisite(command)})).filter((row) => row.prerequisite);
  assert.ok(split.length >= 5, "the data checks that build Functions first");
  for (const row of split) {
    assert.equal(row.rest === null ? row.prerequisite.command : `${row.prerequisite.command} && ${row.rest}`,
      row.command);
  }
});

test("the shared build's fingerprint changes when an input or the output changes", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "prerequisite-"));
  try {
    const prerequisite = {command: "build", inputs: ["src", "tsconfig.json"], output: "lib"};
    fs.mkdirSync(path.join(root, "src/nested"), {recursive: true});
    fs.writeFileSync(path.join(root, "src/nested/a.ts"), "export const a = 1;\n");
    fs.writeFileSync(path.join(root, "tsconfig.json"), "{}\n");
    fs.mkdirSync(path.join(root, "lib"));
    const first = prerequisiteFingerprint(prerequisite, root);
    assert.equal(prerequisiteFingerprint(prerequisite, root), first);
    fs.writeFileSync(path.join(root, "src/nested/b.ts"), "export const b = 2;\n");
    const added = prerequisiteFingerprint(prerequisite, root);
    assert.notEqual(added, first);
    fs.writeFileSync(path.join(root, "src/nested/a.ts"), "export const a = 10;\n");
    assert.notEqual(prerequisiteFingerprint(prerequisite, root), added);
    const edited = prerequisiteFingerprint(prerequisite, root);
    fs.rmSync(path.join(root, "lib"), {recursive: true});
    assert.notEqual(prerequisiteFingerprint(prerequisite, root), edited);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});
