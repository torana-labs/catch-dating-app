import fs from "node:fs";
import path from "node:path";

// Where each bounded context's Dart source lives. tool/architecture/context_map.json is
// the one source: every context names its package and lives in
// packages/<package>/lib/. Every tool that
// scans Catch source adds contextPackageRoots() to its roots, and every tool that
// reads a context's layer asks placeContextPath(), so promoting a context into
// its own package cannot quietly drop it out of a check. The catch_ui_lints
// mirror, packages/catch_ui_lints/lib/src/source_roots.g.dart, is generated
// from the same map (tool/architecture/generate_source_roots.mjs).

export const contextMapPath = "tool/architecture/context_map.json";
export const contextLayers = Object.freeze(["domain", "data", "actions", "parts"]);

// Where contexts lived before each became a package (#1481). It must stay
// empty: tool/architecture/check_context_map.mjs fails any file under it.
// The guard and the record of the seventeen moves are its only readers.
export const retiredContextsRoot = "lib/contexts/";

// The root package's library folder. Once the shared pages left it for
// packages/catch_pages/ (#3094) it held no code, and no app depends on the
// root package: check_context_map.mjs fails any file under it.
export const retiredRootLib = "lib/";
export const retiredPagesRoot = "lib/pages/";

// Readers that cannot call this module: static config, shell, and Dart tools
// that map package URIs by hand. A context promotion must update each of them;
// promote_context_package.mjs --verify fails while one does not name the new
// package. A reader with layers reads only those layers of a context, so it is
// held only to a context that has one.
export const manualSourceRootReaders = Object.freeze([
  {path: "nx.json", reason: "static input globs; --apply adds the package to the contracts inputs"},
  {path: "tool/nx/lanes.mjs", reason: "scan prefixes mirror nx.json; --apply adds the package"},
  {path: "tool/widget_cleanup_scan.sh", layers: ["parts", "actions"], reason: "rg roots inlined in shell; context packages' parts/ come from the map"},
  {path: "tool/check_catch_ui_lints.sh", reason: "probe fixtures name context package paths; add probes by hand (docs/app_architecture.md, Adding a context)"},
  {path: "packages/catch_ui_lints/lib/src/catch_ui_rules.dart", layers: ["parts"], reason: "parts rule matches each context package's parts/ through the mirror"},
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
  {path: "tool/platform/check_app_package_graph.mjs", reason: "pins each package's allowed dependencies; the scaffolder writes a starter policy to widen by hand"},
  {path: ".github/workflows/host-website.yml", reason: "push paths list the packages the Host build depends on; --apply adds the package"},
]);

const cache = new Map();

// A tree without the map has no contexts to place.
const emptyContextMap = Object.freeze({roots: Object.freeze({}), contexts: Object.freeze([])});

/** The parsed context map at [root], reread when the file changes. */
export function readContextMap(root) {
  const file = path.join(root, contextMapPath);
  if (!fs.existsSync(file)) return emptyContextMap;
  const modified = fs.statSync(file).mtimeMs;
  const cached = cache.get(file);
  if (cached != null && cached.modified === modified) return cached.map;
  const map = JSON.parse(fs.readFileSync(file, "utf8"));
  cache.set(file, {modified, map});
  return map;
}

/**
 * The shared pages' folder (packages/catch_pages/lib since #3094), from the
 * map's pages root and without its trailing slash. Null for a tree without a
 * map, such as a fixture.
 */
export function pagesRootOf(map) {
  const root = map?.roots?.pages;
  return typeof root === "string" ? root.replace(/\/$/u, "") : null;
}

export function pagesRoot(root) {
  return pagesRootOf(readContextMap(root));
}

/**
 * The shared pages' folder when it is a package of its own, not under lib/.
 * A reader that lists "lib" adds these, so the pages stay in its scope.
 */
export function pagesPackageRoots(root) {
  const pages = pagesRoot(root);
  return pages == null || pages === "lib" || pages.startsWith("lib/") ? [] : [pages];
}

/** {id, package} for every context, in map order. */
export function contextPackagesOf(map) {
  return (map?.contexts ?? [])
    .filter((context) => typeof context.package === "string")
    .map((context) => ({id: context.id, package: context.package}));
}

/** packages/<package>/lib for every context. */
export function contextPackageRootsOf(map) {
  return contextPackagesOf(map).map((entry) => `packages/${entry.package}/lib`);
}

export function contextPackageRoots(root) {
  return contextPackageRootsOf(readContextMap(root));
}

/** The repository folder (ending in /) that holds context [id]'s source. */
export function contextRootOf(map, id) {
  const entry = contextPackagesOf(map).find((candidate) => candidate.id === id);
  if (entry == null) throw new Error(`${id} is not a declared context with a package.`);
  return `packages/${entry.package}/lib/`;
}

/**
 * Where a repository-relative path sits inside a context: {context, layer, rest},
 * where layer is the folder under the context root (domain, data, actions,
 * parts, or a top-level file's name) and rest is the path below the root.
 * Null for a path outside every context package's lib/.
 */
export function placeContextPathIn(map, relativePath) {
  if (map == null) return null;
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
