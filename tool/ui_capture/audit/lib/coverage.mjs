// Coverage of the app's routes by the capture catalog (both halves count:
// a shared page mounted in the Host router may be captured by the guest half): which routes have no
// capture, and for each captured route whether an empty, an error and a
// loading state capture exists. Report only; it never edits the catalog.
import fs from "node:fs";
import path from "node:path";
import {extractCallBlocks} from "../../../lib/dart_call_blocks.mjs";
import {repoRoot} from "../../../lib/repo_paths.mjs";
import {readCaptureCoverage} from "../../../design/lib/screen_registries.mjs";
import {captureCatalogs, catalogSourcePaths} from "../../lib/capture_catalog_sources.mjs";
import {
  buildInventory,
  extractGoRouterConfigurationBlock,
  extractRuntimeRouteEntries,
  extractRuntimeRouteGraph,
} from "../../check_route_inventory.mjs";

/** App id (its folder under apps/) to its name, router file and catalog half. */
export const APPS = {
  host: {name: "Host", router: "apps/host/lib/routing/host_router.dart", catalog: "host"},
  consumer: {name: "Guest app", router: "apps/consumer/lib/routing/consumer_router.dart", catalog: "guest"},
};

/**
 * A state capture is recognized by its id, since catalog entries carry no
 * state field: `empty`, `error`/`fail`, and `loading`/`skeleton`.
 */
export const STATE_PATTERNS = {
  empty: /empty/u,
  error: /error|fail/u,
  loading: /loading|skeleton/u,
};

/** `{id, routeIds, catalog}` for every entry in both catalog halves. */
export function readCatalogEntries(root = repoRoot) {
  const entries = [];
  for (const catalog of captureCatalogs) entries.push(...readCatalogHalf(catalog, root));
  return entries;
}

function readCatalogHalf(catalog, root) {
  const entries = [];
  for (const file of catalogSourcePaths(catalog, root)) {
    const source = fs.readFileSync(path.join(root, file), "utf8");
    for (const block of extractCallBlocks(source, "ScreenCaptureEntry")) {
      const id = block.match(/\bid:\s*'([^']+)'/u)?.[1];
      if (!id) continue;
      const list = block.match(/\brouteIds:\s*const\s*<String>\s*\[([\s\S]*?)\]/u)?.[1] ?? "";
      entries.push({id, catalog: catalog.id, routeIds: [...list.matchAll(/'([^']+)'/gu)].map(m => m[1])});
    }
  }
  return entries;
}

/** The routes one app's router mounts, with their contract paths. */
export function readAppRoutes(app, root = repoRoot) {
  const inventory = buildInventory({repoRoot: root});
  const source = fs.readFileSync(path.join(root, APPS[app].router), "utf8");
  const block = extractGoRouterConfigurationBlock(source, APPS[app].router);
  const graph = extractRuntimeRouteGraph(source, block);
  const byId = new Map(inventory.routes.map(r => [r.id, r]));
  const seen = new Set();
  const routes = [];
  for (const r of extractRuntimeRouteEntries(graph.text, inventory.routes)) {
    if (seen.has(r.id)) continue;
    seen.add(r.id);
    routes.push({id: r.id, path: byId.get(r.id)?.path ?? r.path, renderKind: r.renderKind, gated: byId.get(r.id)?.gated ?? false});
  }
  return routes;
}

/**
 * The captured route an alias route draws, or null. An alias policy names its
 * `canonicalRouteId`: a redirect's target, or the route that builds the same
 * screen. Chains are followed; a chain that loops or ends uncaptured is null.
 */
function aliasTarget(routeId, policyById, capturesByRoute) {
  const seen = new Set([routeId]);
  let p = policyById.get(routeId);
  while (p?.status === "alias" && p.canonicalRouteId && !seen.has(p.canonicalRouteId)) {
    if (capturesByRoute.get(p.canonicalRouteId)?.size) return p.canonicalRouteId;
    seen.add(p.canonicalRouteId);
    p = policyById.get(p.canonicalRouteId);
  }
  return null;
}

/**
 * Pure: joins routes, the coverage policy and catalog entries. A route with no
 * capture of its own whose alias target is captured carries `coveredBy` and is
 * counted as covered, not uncaptured.
 */
export function computeCoverage({routes, policy, entries, catalog, rendered = new Set()}) {
  const own = new Set(entries.filter(e => e.catalog === catalog).map(e => e.id));
  const policyById = new Map((policy ?? []).map(p => [p.routeId, p]));
  const capturesByRoute = new Map();
  const add = (routeId, id) => {
    if (!capturesByRoute.has(routeId)) capturesByRoute.set(routeId, new Set());
    capturesByRoute.get(routeId).add(id);
  };
  for (const e of entries) for (const r of e.routeIds) add(r, e.id);
  const entryIds = new Set(entries.map(e => e.id));
  for (const p of policy ?? []) for (const id of p.captureIds ?? []) if (entryIds.has(id)) add(p.routeId, id);

  const rows = routes.map(route => {
    const p = policyById.get(route.id);
    const captures = [...(capturesByRoute.get(route.id) ?? [])].sort();
    const states = Object.fromEntries(Object.entries(STATE_PATTERNS).map(([k, re]) => [k, captures.filter(id => re.test(id))]));
    return {
      id: route.id,
      path: route.path,
      redirect: route.renderKind === "redirect",
      policy: p?.status ?? "missing",
      priority: p?.priority ?? null,
      canonicalRouteId: p?.canonicalRouteId ?? null,
      coveredBy: captures.length ? null : aliasTarget(route.id, policyById, capturesByRoute),
      captures,
      otherCatalog: captures.filter(id => !own.has(id)),
      rendered: captures.filter(id => rendered.has(id)),
      states,
      missingStates: captures.length ? Object.keys(STATE_PATTERNS).filter(k => !states[k].length) : [],
    };
  });
  const uncaptured = rows.filter(r => !r.captures.length && !r.coveredBy);
  const captured = rows.filter(r => r.captures.length);
  return {
    statePatterns: Object.fromEntries(Object.entries(STATE_PATTERNS).map(([k, re]) => [k, re.source])),
    routes: rows,
    totals: {
      routes: rows.length,
      captured: captured.length,
      covered: rows.filter(r => r.coveredBy).length,
      uncaptured: uncaptured.length,
      uncapturedScreens: uncaptured.filter(r => !r.redirect && r.policy !== "alias").length,
      missingEmpty: captured.filter(r => r.missingStates.includes("empty")).length,
      missingError: captured.filter(r => r.missingStates.includes("error")).length,
      missingLoading: captured.filter(r => r.missingStates.includes("loading")).length,
      allStates: captured.filter(r => !r.missingStates.length).length,
    },
  };
}

/** Coverage for `app`, read from the live source. */
export function appCoverage(app, {rendered, root = repoRoot} = {}) {
  return computeCoverage({
    routes: readAppRoutes(app, root),
    policy: readCaptureCoverage(root).routes,
    entries: readCatalogEntries(root),
    catalog: APPS[app].catalog,
    rendered,
  });
}
