import fs from "node:fs";
import path from "node:path";

// Where each bounded context's Dart source lives. tool/architecture/context_map.json is
// the one source: a context sits under roots.contexts (lib/contexts/<id>/) until
// it names a package, and then in packages/<package>/lib/. Every tool that
// scans Catch source adds contextPackageRoots() to its roots, and every tool that
// reads a context's layer asks placeContextPath(), so promoting a context into
// its own package cannot quietly drop it out of a check. The catch_ui_lints
// mirror, packages/catch_ui_lints/lib/src/source_roots.g.dart, is generated
// from the same map (tool/architecture/generate_source_roots.mjs).

export const contextMapPath = "tool/architecture/context_map.json";
export const contextLayers = Object.freeze(["domain", "data", "actions", "parts"]);

// Readers that cannot call this module: static config, shell, and Dart tools
// that map package URIs by hand. A context promotion must update each of them;
// promote_context_package.mjs --verify fails while one does not name the new
// package. A reader with layers reads only those layers of a context, so it is
// held only to a context that has one.
export const manualSourceRootReaders = Object.freeze([
  {path: "nx.json", reason: "static input globs; --apply adds the package to the contracts inputs"},
  {path: "tool/nx/lanes.mjs", reason: "scan prefixes mirror nx.json; --apply adds the package"},
  {path: "tool/widget_cleanup_scan.sh", layers: ["parts", "actions"], reason: "rg roots inlined in shell; context packages' parts/ come from the map"},
  {path: "tool/check_catch_ui_lints.sh", reason: "probe fixtures name lib/contexts paths; add probes by hand (docs/app_architecture.md, Phase 6)"},
  {path: "packages/catch_ui_lints/lib/src/catch_ui_rules.dart", layers: ["parts"], reason: "parts rule matches /lib/contexts/<id>/parts/ and each context package's parts/ through the mirror"},
  {path: "tool/architecture/check_ui_composition_contracts.dart", layers: ["parts", "actions"], reason: "fixed root list and prefix test; context packages come from the lint mirror"},
  {path: "tool/design/lib/component_naming.mjs", layers: ["parts"], reason: "app-shared widgets are context parts, placed through the map"},
  {path: "tool/architecture/provider_graph.dart", layers: ["data", "actions"], reason: "scans and resolves context packages through the lint mirror"},
  {path: "widgetbook/test/support/triage_inventory.dart", layers: ["parts", "actions"], reason: "maps package URIs to lib folders by hand; context packages come from the map"},
  {path: "tool/copy/check_mobile_copy_ownership.dart", reason: "domain folder prefixes per context"},
  {path: "tool/contracts/generate_schema_contracts.mjs", layers: ["data/generated"], reason: "writes generated Dart into each owning context's data/generated; --apply rewrites its target path"},
  {path: "tool/harness/lib/flutter_contract_outputs.mjs", layers: ["data/generated"], reason: "walks each context's data/generated in an archived tree, promoted packages from the map"},
  {path: "tool/harness/lib/flutter_test_inputs.dart", layers: ["data/generated"], reason: "matches each context's data/generated, promoted packages from the lint mirror"},
  {path: "tool/test/flutter_coverage_report.mjs", reason: "folds package paths into lib/ and labels by lib/ folder"},
  {path: "tool/ci/flutter_package_scope.mjs", layers: ["data/generated"], reason: "generated-contract targets include each promoted package from the map; pubspec closures cover the rest"},
  {path: "tool/ci/check_flutter_workspace_analysis.mjs", reason: "per-package analyze commands are listed"},
  {path: ".github/workflows/flutter-ci.yml", reason: "--coverage-package names the measured packages; --apply adds the package"},
  {path: "tool/platform/check_app_package_graph.mjs", reason: "pins each package's allowed dependencies; write its policy by hand (docs/app_architecture.md, Phase 6)"},
  {path: ".github/workflows/host-website.yml", reason: "push paths list the packages the Host build depends on; --apply adds the package"},
]);

const cache = new Map();

// The layout before any context is promoted, for a tree without the map.
const unpromotedContextMap = Object.freeze({roots: Object.freeze({contexts: "lib/contexts/"}), contexts: Object.freeze([])});

/** The parsed context map at [root], reread when the file changes. */
export function readContextMap(root) {
  const file = path.join(root, contextMapPath);
  if (!fs.existsSync(file)) return unpromotedContextMap;
  const modified = fs.statSync(file).mtimeMs;
  const cached = cache.get(file);
  if (cached != null && cached.modified === modified) return cached.map;
  const map = JSON.parse(fs.readFileSync(file, "utf8"));
  cache.set(file, {modified, map});
  return map;
}

/** {id, package} for every context that names its package, in map order. */
export function contextPackagesOf(map) {
  return (map?.contexts ?? [])
    .filter((context) => typeof context.package === "string")
    .map((context) => ({id: context.id, package: context.package}));
}

/** packages/<package>/lib for every promoted context; empty while none is. */
export function contextPackageRootsOf(map) {
  return contextPackagesOf(map).map((entry) => `packages/${entry.package}/lib`);
}

export function contextPackageRoots(root) {
  return contextPackageRootsOf(readContextMap(root));
}

/** The repository folder (ending in /) that holds context [id]'s source. */
export function contextRootOf(map, id) {
  const promoted = contextPackagesOf(map).find((entry) => entry.id === id);
  if (promoted != null) return `packages/${promoted.package}/lib/`;
  return `${map.roots.contexts}${id}/`;
}

/**
 * Where a repository-relative path sits inside a context: {context, layer, rest},
 * where layer is the folder under the context root (domain, data, actions,
 * parts, or a top-level file's name) and rest is the path below the root.
 * Null for a path outside every context root. Reads both shapes:
 * lib/contexts/<id>/... and packages/<package>/lib/....
 */
export function placeContextPathIn(map, relativePath) {
  if (map == null) return null;
  const contexts = map.roots?.contexts;
  if (typeof contexts === "string" && relativePath.startsWith(contexts)) {
    const [context, ...below] = relativePath.slice(contexts.length).split("/");
    if (context === "" || below.length === 0) return null;
    return {context, layer: below.length > 1 ? below[0] : null, rest: below.join("/")};
  }
  for (const entry of contextPackagesOf(map)) {
    const prefix = `packages/${entry.package}/lib/`;
    if (!relativePath.startsWith(prefix)) continue;
    const below = relativePath.slice(prefix.length).split("/");
    return {context: entry.id, layer: below.length > 1 ? below[0] : null, rest: below.join("/")};
  }
  return null;
}

export function placeContextPath(root, relativePath) {
  return placeContextPathIn(readContextMap(root), relativePath);
}

/** Whether [relativePath] is in a context's domain/ or data/ layer. */
export function isContextModelLayerIn(map, relativePath) {
  const place = placeContextPathIn(map, relativePath);
  return place != null && (place.layer === "domain" || place.layer === "data");
}

/** package:<uri> prefixes that resolve into a context root, with their folders. */
export function contextPackageUriRootsOf(map) {
  return contextPackagesOf(map).map((entry) => ({
    uri: `package:${entry.package}/`,
    root: `packages/${entry.package}/lib/`,
  }));
}
