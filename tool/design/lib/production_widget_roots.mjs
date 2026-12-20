import {contextPackageRootsOf, isContextModelLayerIn, pagesRootOf, readContextMap} from "../../lib/catch_source_roots.mjs";
import path from "node:path";
import {fileURLToPath} from "node:url";

// Promoted context packages join the roots, read from tool/architecture/context_map.json,
// so promoting a context cannot drop its parts/ and actions/ out of the widget checks.
const contextMap = readContextMap(path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../../.."));

// The shared pages join from the map's pages root once it leaves lib/.
const pagesPackage = pagesRootOf(contextMap);

export const productionWidgetRoots = Object.freeze([
  "lib",
  ...(pagesPackage == null || pagesPackage.startsWith("lib") ? [] : [pagesPackage]),
  "packages/catch_ui/lib",
  "packages/platform/lib",
  ...contextPackageRootsOf(contextMap),
  "apps/consumer/lib",
  "apps/host/lib",
]);

export const productionWidgetGlobs = Object.freeze(
  productionWidgetRoots.map((root) => `${root}/**`),
);

const generatedProductionWidgetFiles = new Set([
]);

export function isProductionWidgetDartPath(value) {
  if (typeof value !== "string" || value.includes("\\")) return false;
  const segments = value.split("/");
  if (segments.includes("") || segments.includes(".") || segments.includes("..")) {
    return false;
  }
  return value.endsWith(".dart") && productionWidgetRoots.some(
    (root) => value.startsWith(`${root}/`),
  );
}

// Context domain and data layers hold no UI under the Bounded Context Contract
// (domain code cannot import Flutter), so the new-widget inventory skips them;
// context parts/ and actions/ and every screen folder stay in scope.
export function isWidgetInventoryPath(value) {
  return isProductionWidgetDartPath(value) && !isContextModelLayerIn(contextMap, value);
}

export function isGeneratedProductionWidgetDartPath(value) {
  if (!isProductionWidgetDartPath(value)) return false;
  return (
    value.endsWith(".g.dart") ||
    value.endsWith(".freezed.dart") ||
    generatedProductionWidgetFiles.has(value)
  );
}
