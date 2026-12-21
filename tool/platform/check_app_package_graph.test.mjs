import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {
  appImportFindings,
  declaredPackageNamesFromPubspec,
  declaredPackageVersionsFromPubspec,
  pluginNamesFromMetadata,
  scanAppPackageGraphs,
  validateRoleGraph,
} from "./check_app_package_graph.mjs";

test("parses direct package declarations and plugin metadata", () => {
  const declaredPackages = declaredPackageNamesFromPubspec(
    "dependencies:\n  flutter:\n    sdk: flutter\n  health: ^13.3.1\ndev_dependencies:\n  test: any\n",
  );
  const pluginPackages = pluginNamesFromMetadata(
    JSON.stringify({
      plugins: {
        ios: [{name: "health"}],
        android: [{name: "razorpay_flutter"}],
      },
    }),
  );
  assert.deepEqual([...declaredPackages].sort(), ["flutter", "health"]);
  assert.deepEqual([...pluginPackages].sort(), ["health", "razorpay_flutter"]);
});

test("rejects consumer SDKs in the Host graph", () => {
  assert.deepEqual(
    validateRoleGraph({
      role: "host",
      declaredPackages: new Set(["health", "path"]),
      pluginPackages: new Set(["health"]),
    }),
    [
      "host: forbidden package 'health' is present.",
      "host: forbidden native plugin 'health' is present.",
    ],
  );
});

// The guest app dropped health access for v1; bringing it back is a product call.
test("rejects health access in the guest graph", () => {
  assert.deepEqual(
    validateRoleGraph({
      role: "consumer",
      declaredPackages: new Set(["health", "razorpay_flutter"]),
      pluginPackages: new Set(["health", "razorpay_flutter"]),
    }),
    [
      "consumer: forbidden package 'health' is present.",
      "consumer: forbidden native plugin 'health' is present.",
    ],
  );
});

test("fresh checkouts validate package boundaries without generated Flutter metadata", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-app-graphs-"));
  try {
    for (const [role, dependencies] of Object.entries({
      consumer: ["catch_pages", "razorpay_flutter"],
      host: ["catch_pages"],
    })) {
      const projectRoot = path.join(root, "apps", role);
      fs.mkdirSync(projectRoot, {recursive: true});
      fs.writeFileSync(
        path.join(projectRoot, "pubspec.yaml"),
        [
          `name: catch_${role}_app`,
          "resolution: workspace",
          "dependencies:",
          ...dependencies.map((name) => `  ${name}: any`),
          "",
        ].join("\n"),
      );
    }

    const tokenRoot = path.join(root, "packages/catch_tokens");
    fs.mkdirSync(tokenRoot, {recursive: true});
    fs.writeFileSync(path.join(tokenRoot, "pubspec.yaml"),
      "name: catch_tokens\nresolution: workspace\ndependencies:\n  flutter:\n    sdk: flutter\n");
    const uiRoot = path.join(root, "packages/catch_ui");
    fs.mkdirSync(uiRoot, {recursive: true});
    fs.writeFileSync(path.join(uiRoot, "pubspec.yaml"),
      "name: catch_ui\nresolution: workspace\ndependencies:\n  flutter:\n    sdk: flutter\n  catch_tokens: any\n  skeletonizer: 2.1.3\n");
    const kernelRoot = path.join(root, "packages/kernel");
    fs.mkdirSync(kernelRoot, {recursive: true});
    fs.writeFileSync(path.join(kernelRoot, "pubspec.yaml"),
      "name: catch_kernel\nresolution: workspace\ndependencies:\n  collection: any\n");
    const l10nRoot = path.join(root, "packages/l10n");
    fs.mkdirSync(l10nRoot, {recursive: true});
    fs.writeFileSync(path.join(l10nRoot, "pubspec.yaml"),
      "name: catch_l10n\nresolution: workspace\ndependencies:\n  flutter:\n    sdk: flutter\n  flutter_localizations:\n    sdk: flutter\n  intl: any\n");
    const platformRoot = path.join(root, "packages/platform");
    fs.mkdirSync(platformRoot, {recursive: true});
    fs.writeFileSync(path.join(platformRoot, "pubspec.yaml"),
      "name: catch_platform\nresolution: workspace\ndependencies:\n  catch_kernel: any\n  catch_l10n: any\n  flutter:\n    sdk: flutter\n");
    // The shared pages, which both apps import in place of the root package.
    const pagesRoot = path.join(root, "packages/catch_pages");
    fs.mkdirSync(pagesRoot, {recursive: true});
    fs.writeFileSync(path.join(pagesRoot, "pubspec.yaml"),
      "name: catch_pages\nresolution: workspace\ndependencies:\n  catch_platform: any\n  catch_ui: any\n  flutter:\n    sdk: flutter\n");
    const result = scanAppPackageGraphs({root});
    assert.deepEqual(result.findings, []);
    assert.equal(
      result.reports.consumer.pluginMetadataSource,
      "declared-policy-plugins",
    );
    assert.equal(result.reports.consumer.hasHealth, false);
    assert.equal(result.reports.host.hasHealth, false);
    for (const engine of ["shimmer", "skeletonizer"]) {
      fs.writeFileSync(path.join(root, "pubspec.yaml"),
        `name: catch_dating_app\nresolution: workspace\ndependencies:\n  ${engine}: any\n`);
      assert.deepEqual(scanAppPackageGraphs({root}).findings,
        [`app: loading dependency '${engine}' must stay behind catch_ui.`]);
    }
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});

// The L0 package must never acquire app, provider, or other library dependencies.
test("token package rejects every dependency outside Flutter", () => {
  for (const dependency of ["catch_dating_app", "flutter_riverpod", "firebase_core", "collection"]) {
    assert.deepEqual(validateRoleGraph({
      role: "catch_tokens",
      declaredPackages: new Set(["flutter", dependency]),
      pluginPackages: new Set(),
    }), [`catch_tokens: dependency '${dependency}' is outside the Flutter-only token boundary.`]);
  }
  assert.deepEqual(validateRoleGraph({role: "catch_tokens", declaredPackages: new Set(), pluginPackages: new Set()}),
    ["catch_tokens: required package 'flutter' is absent."]);
});

// Every feature reads the platform package, so it may never reach back into the root.
test("platform package rejects the root package and anything it does not import", () => {
  const required = ["catch_kernel", "catch_l10n", "flutter"];
  assert.deepEqual(validateRoleGraph({role: "catch_platform", declaredPackages: new Set(required), pluginPackages: new Set()}), []);
  for (const dependency of ["catch_dating_app", "catch_consumer_app", "health"]) {
    assert.deepEqual(validateRoleGraph({role: "catch_platform", declaredPackages: new Set([...required, dependency]), pluginPackages: new Set()}),
      [`catch_platform: dependency '${dependency}' is outside the platform seam boundary.`]);
  }
});

// The platform package reads l10n, so l10n may not reach back into any of ours.
test("l10n package rejects the root package and anything beyond the localization stack", () => {
  const allowed = ["flutter", "flutter_localizations", "intl"];
  assert.deepEqual(validateRoleGraph({role: "catch_l10n", declaredPackages: new Set(allowed), pluginPackages: new Set()}), []);
  for (const dependency of ["catch_dating_app", "catch_kernel", "catch_ui", "flutter_riverpod"]) {
    assert.deepEqual(validateRoleGraph({role: "catch_l10n", declaredPackages: new Set([...allowed, dependency]), pluginPackages: new Set()}),
      [`catch_l10n: dependency '${dependency}' is outside the localization catalog boundary.`]);
  }
});

// Every package may read the kernel, so it must stay free of Flutter and of us.
test("kernel package rejects Flutter, the root package and anything it does not use", () => {
  const allowed = ["collection", "freezed_annotation", "json_annotation"];
  assert.deepEqual(validateRoleGraph({role: "catch_kernel", declaredPackages: new Set(allowed), pluginPackages: new Set()}), []);
  for (const dependency of ["flutter", "catch_dating_app", "catch_ui", "cloud_firestore", "flutter_riverpod"]) {
    assert.deepEqual(validateRoleGraph({role: "catch_kernel", declaredPackages: new Set([...allowed, dependency]), pluginPackages: new Set()}),
      [`catch_kernel: dependency '${dependency}' is outside the pure Dart kernel boundary.`]);
  }
});

test("UI package rejects app, state, backend and unrelated dependencies", () => {
  const allowed = ["flutter", "catch_tokens", "skeletonizer", "qr_flutter"];
  const declaredVersions = new Map([["skeletonizer", "2.1.3"]]);
  assert.deepEqual(validateRoleGraph({role: "catch_ui", declaredPackages: new Set(allowed), declaredVersions, pluginPackages: new Set()}), []);
  // Icon families are vendored as a font beside the role catalog, never a package.
  for (const dependency of ["catch_dating_app", "riverpod", "flutter_riverpod", "firebase_core", "collection", "shimmer",
    "phosphor_flutter", "lucide_icons_flutter"]) {
    assert.deepEqual(validateRoleGraph({role: "catch_ui", declaredPackages: new Set([...allowed, dependency]), declaredVersions, pluginPackages: new Set()}),
      [`catch_ui: dependency '${dependency}' is outside the presentation-only UI boundary.`]);
  }
});

test("UI loading requires the exact ratified Skeletonizer version", () => {
  for (const version of ["2.1.3", "'2.1.3'", '"2.1.3" # loading engine', "^2.1.3", "2.1.4", "any", ""]) {
    const source = `dependencies:\n  flutter:\n    sdk: flutter\n  catch_tokens: any\n  skeletonizer: ${version}\n`;
    const findings = validateRoleGraph({
      role: "catch_ui",
      declaredPackages: declaredPackageNamesFromPubspec(source),
      declaredVersions: declaredPackageVersionsFromPubspec(source),
      pluginPackages: new Set(),
    });
    assert.deepEqual(findings, ["2.1.3", "'2.1.3'", '"2.1.3" # loading engine'].includes(version)
      ? [] : ["catch_ui: package 'skeletonizer' must be pinned to '2.1.3'."]);
  }
});

test("app entrypoint packages cannot add a second loading engine or import it directly", () => {
  for (const role of ["consumer", "host"]) {
    const base = role === "consumer" ? ["razorpay_flutter"] : [];
    for (const engine of ["shimmer", "skeletonizer"]) {
      assert.deepEqual(validateRoleGraph({
        role,
        declaredPackages: new Set([...base, engine]),
        pluginPackages: new Set(base),
      }), [`${role}: forbidden package '${engine}' is present.`]);
    }
  }
});

test("a promoted context package needs a policy, and a context policy waits for its promotion", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-context-graph-"));
  try {
    const mapPath = path.join(root, "tool/architecture/context_map.json");
    fs.mkdirSync(path.dirname(mapPath), {recursive: true});
    const writeMap = (contexts) => fs.writeFileSync(mapPath,
      JSON.stringify({roots: {}, contexts}));
    const contextPolicy = {
      catch_sample: {
        context: "sample",
        projectRoot: "packages/catch_sample",
        requiredPackages: [],
        allowedPackages: [],
        forbiddenPackages: [],
        requiredPlugins: [],
        forbiddenPlugins: [],
        boundary: "sample context",
      },
    };

    writeMap([{id: "sample"}]);
    assert.deepEqual(scanAppPackageGraphs({root, policy: contextPolicy}).findings, []);

    writeMap([{id: "sample", package: "catch_sample"}]);
    assert.deepEqual(scanAppPackageGraphs({root, policy: {}}).findings, [
      "catch_sample: promoted context package has no package-graph policy; add one to packageGraphPolicy.",
    ]);
    assert.deepEqual(scanAppPackageGraphs({root, policy: contextPolicy}).findings, [
      "catch_sample: missing packages/catch_sample/pubspec.yaml.",
    ]);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});

test("no shared package imports an app, and no app imports another app", () => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-app-imports-"));
  try {
    const write = (file, text) => {
      fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
      fs.writeFileSync(path.join(root, file), text);
    };
    write("apps/host/pubspec.yaml", "name: sample_host_app\n");
    write("apps/consumer/pubspec.yaml", "name: sample_consumer_app\n");
    write("apps/host/lib/main.dart", "import 'package:sample_host_app/app.dart';\nimport 'package:catch_ui/catch_ui.dart';\n");
    write("apps/host/test/app_test.dart", "import 'package:sample_consumer_app/app.dart';\n");
    write("apps/host/build/generated.dart", "import 'package:sample_consumer_app/app.dart';\n");
    write("packages/catch_ui/lib/catch_ui.dart", "export 'package:sample_host_app/app.dart';\n");
    write("packages/catch_ui/test/ui_test.dart", "import 'package:sample_host_app/app.dart';\n");
    assert.deepEqual(appImportFindings({root}), [
      "packages/catch_ui/lib/catch_ui.dart imports package:sample_host_app; the shared packages never import an app.",
      "apps/host/test/app_test.dart (apps/host) imports package:sample_consumer_app (apps/consumer).",
    ]);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});
