#!/usr/bin/env node

import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";

import {contextPackagesOf, readContextMap} from "../lib/catch_source_roots.mjs";

const moduleDir = path.dirname(fileURLToPath(import.meta.url));
const defaultRoot = path.resolve(moduleDir, "../..");

export const packageGraphPolicy = Object.freeze({
  catch_kernel: {
    projectRoot: "packages/kernel",
    requiredPackages: [],
    allowedPackages: ["collection", "freezed_annotation", "json_annotation"],
    forbiddenPackages: [],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "pure Dart kernel",
  },
  // A bounded context promoted out of the root package (#1481): pure Dart
  // values over the kernel, l10n copy and the platform's generated shapes.
  // A policy with `context` applies once the context map names its package.
  catch_formats: {
    context: "formats",
    projectRoot: "packages/catch_formats",
    requiredPackages: ["catch_kernel"],
    allowedPackages: ["catch_kernel", "catch_l10n", "catch_platform", "freezed_annotation", "json_annotation", "meta"],
    forbiddenPackages: ["flutter"],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "formats context",
  },
  // Sign-in, session, app role, launch access and forced updates: domain and
  // data over Firebase Auth, Firestore and Remote Config. It draws nothing,
  // so no UI library may join it.
  catch_account: {
    context: "account",
    projectRoot: "packages/catch_account",
    requiredPackages: ["catch_kernel", "catch_platform"],
    allowedPackages: ["catch_kernel", "catch_platform", "cloud_firestore", "firebase_auth", "firebase_remote_config", "flutter", "freezed_annotation", "json_annotation", "package_info_plus", "pub_semver", "riverpod_annotation"],
    forbiddenPackages: ["catch_ui", "cupertino_ui", "material_ui"],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "account context",
  },
  // Reviews of an event after it ends: domain and data over Firestore and the
  // review callables. It draws nothing, so no UI library may join it.
  catch_reviews: {
    context: "reviews",
    projectRoot: "packages/catch_reviews",
    requiredPackages: ["catch_account", "catch_platform"],
    allowedPackages: ["catch_account", "catch_kernel", "catch_platform", "cloud_firestore", "cloud_functions", "freezed_annotation", "json_annotation", "riverpod_annotation"],
    forbiddenPackages: ["catch_ui", "cupertino_ui", "flutter", "material_ui"],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "reviews context",
  },
  // Blocking, reporting and account deletion: domain and data over Firebase
  // Auth, Firestore and the safety callables, and the block dialog in parts/,
  // which draws with Flutter's Material library and catch_ui.
  catch_safety: {
    context: "safety",
    projectRoot: "packages/catch_safety",
    requiredPackages: ["catch_account", "catch_platform", "flutter"],
    allowedPackages: ["catch_account", "catch_kernel", "catch_l10n", "catch_platform", "catch_ui", "cloud_firestore", "cloud_functions", "firebase_auth", "flutter", "material_ui", "meta", "riverpod_annotation"],
    forbiddenPackages: ["flutter_riverpod"],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "safety context",
  },
  // Guest payments, refunds, an organizer's payment account, paid memberships
  // and the organizer bill: domain and data over Firestore and the payment
  // callables, and two rows in parts/ drawn with Flutter widgets and catch_ui.
  // The provider SDK stays in the consumer app's checkout adapter.
  catch_payments: {
    context: "payments",
    projectRoot: "packages/catch_payments",
    requiredPackages: ["catch_account", "catch_platform", "flutter"],
    allowedPackages: ["catch_account", "catch_kernel", "catch_l10n", "catch_platform", "catch_ui", "cloud_firestore", "cloud_functions", "flutter", "freezed_annotation", "intl", "json_annotation", "meta", "riverpod_annotation", "url_launcher"],
    forbiddenPackages: ["flutter_riverpod", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: ["razorpay_flutter"],
    boundary: "payments context",
  },
  // Profiles, onboarding drafts and photo uploads: domain and data over
  // Firestore, Storage, the profile callables and the image picker. It draws
  // nothing, so no UI library may join it.
  catch_profiles: {
    context: "profiles",
    projectRoot: "packages/catch_profiles",
    requiredPackages: ["catch_account", "catch_platform", "flutter"],
    allowedPackages: ["catch_account", "catch_kernel", "catch_l10n", "catch_platform", "cloud_firestore", "cloud_functions", "firebase_storage", "flutter", "freezed_annotation", "image", "image_picker", "json_annotation", "meta", "riverpod_annotation"],
    forbiddenPackages: ["catch_ui", "cupertino_ui", "flutter_riverpod", "material_ui"],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "profiles context",
  },
  // Events, their drafts, host photos and live positions: domain and data
  // over Firestore, the event callables, location and the image picker, and
  // the cards, rows and posters in parts/, drawn with Material and catch_ui.
  // The Host app draws these, so the consumer app's plugins stay out.
  catch_events: {
    context: "events",
    projectRoot: "packages/catch_events",
    requiredPackages: ["catch_account", "catch_formats", "catch_platform", "catch_profiles", "flutter"],
    allowedPackages: ["catch_account", "catch_formats", "catch_kernel", "catch_l10n", "catch_platform", "catch_profiles", "catch_tokens", "catch_ui", "cloud_firestore", "cloud_functions", "collection", "flutter", "flutter_riverpod", "freezed_annotation", "geolocator", "image_picker", "intl", "json_annotation", "material_ui", "meta", "riverpod_annotation", "shared_preferences"],
    forbiddenPackages: ["health", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: ["health", "razorpay_flutter"],
    boundary: "events context",
  },
  // Messaging: chats, event chats and their directory, activity
  // notifications, conversations, the WhatsApp embedded signup and the
  // assistant thread, over Firestore and the messaging callables, with the
  // thread and switch rows in parts/, drawn with widgets and catch_ui.
  // Messaging reads audience, connections and profiles through their
  // barrels. Both apps draw these; neither app's payment or health plugin
  // belongs here.
  catch_messaging: {
    context: "messaging",
    projectRoot: "packages/catch_messaging",
    requiredPackages: ["catch_account", "catch_audience", "catch_connections", "catch_platform", "catch_profiles", "flutter"],
    allowedPackages: ["catch_account", "catch_audience", "catch_connections", "catch_platform", "catch_profiles", "catch_ui", "cloud_firestore", "cloud_functions", "flutter", "freezed_annotation", "json_annotation", "meta", "riverpod_annotation"],
    forbiddenPackages: ["health", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: ["health", "razorpay_flutter"],
    boundary: "messaging context",
  },
  // Programmes: multi-day programs, with their functions, households,
  // travel, stays, transport, crew, phone contact imports and photo
  // uploads, over Firestore, the programme callables, HTTP and the image
  // picker, and the staff rows in parts/, drawn with widgets and catch_ui.
  // Programmes reads live's event success layout through its barrel. The
  // Host app draws these, so neither app's payment or health plugin
  // belongs here.
  catch_programmes: {
    context: "programmes",
    projectRoot: "packages/catch_programmes",
    requiredPackages: ["catch_account", "catch_live", "catch_platform", "flutter"],
    allowedPackages: ["catch_account", "catch_l10n", "catch_live", "catch_platform", "catch_tokens", "catch_ui", "cloud_firestore", "cloud_functions", "crypto", "flutter", "http", "image_picker", "intl", "meta", "riverpod_annotation", "shared_preferences"],
    forbiddenPackages: ["health", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: ["health", "razorpay_flutter"],
    boundary: "programmes context",
  },
  // Live: event-day success layouts, assistance cases, checkpoints,
  // deliveries and departures, and the formats plan, over Firestore and the
  // live callables, with actions/ driving Riverpod mutations and parts/
  // drawn with widgets and catch_ui. Both apps draw these; neither app's
  // payment or health plugin belongs here.
  catch_live: {
    context: "live",
    projectRoot: "packages/catch_live",
    requiredPackages: ["catch_account", "catch_events", "catch_formats", "catch_platform", "flutter"],
    allowedPackages: ["catch_account", "catch_bookings", "catch_events", "catch_formats", "catch_kernel", "catch_l10n", "catch_organizers", "catch_platform", "catch_profiles", "catch_tokens", "catch_ui", "cloud_firestore", "cloud_functions", "collection", "flutter", "flutter_riverpod", "freezed_annotation", "intl", "json_annotation", "meta", "riverpod_annotation"],
    forbiddenPackages: ["health", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: ["health", "razorpay_flutter"],
    boundary: "live context",
  },
  // Insights: the Host's analytics, attention list, event coach, Today
  // preferences and report exports, and the consumer app's analytics read,
  // over Firestore and the analytics callables, with parts/ drawn in
  // catch_ui. Neither app's payment or health plugin belongs here.
  catch_insights: {
    context: "insights",
    projectRoot: "packages/catch_insights",
    requiredPackages: ["catch_account", "catch_bookings", "catch_events", "catch_platform", "flutter"],
    allowedPackages: ["catch_account", "catch_bookings", "catch_events", "catch_formats", "catch_kernel", "catch_l10n", "catch_platform", "catch_tokens", "catch_ui", "cloud_firestore", "cloud_functions", "flutter", "flutter_timezone", "intl", "material_ui", "meta", "riverpod_annotation", "shared_preferences"],
    forbiddenPackages: ["health", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: ["health", "razorpay_flutter"],
    boundary: "insights context",
  },
  // Audience: the Host's guest lists, CRM, tags, roster imports and exports,
  // over Firestore, the audience callables, the file picker and the archive
  // and XML readers, and the door guest row in parts/, drawn with Material
  // and catch_ui. The Host app draws these, so the consumer app's plugins
  // stay out.
  catch_audience: {
    context: "audience",
    projectRoot: "packages/catch_audience",
    requiredPackages: ["catch_account", "catch_bookings", "catch_events", "catch_platform", "flutter"],
    allowedPackages: ["archive", "catch_account", "catch_bookings", "catch_events", "catch_kernel", "catch_l10n", "catch_payments", "catch_platform", "catch_tokens", "catch_ui", "cloud_firestore", "cloud_functions", "collection", "crypto", "file_picker", "flutter", "material_ui", "riverpod_annotation", "shared_preferences", "xml"],
    forbiddenPackages: ["health", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: ["health", "razorpay_flutter"],
    boundary: "audience context",
  },
  // Bookings: participation, attendees, check-in, arrival and attendance,
  // over Firestore, the booking callables and location, and the close-out
  // row in parts/, drawn with widgets and catch_ui. Both apps draw these;
  // payments stay behind catch_payments, so the consumer app's plugins stay
  // out.
  catch_bookings: {
    context: "bookings",
    projectRoot: "packages/catch_bookings",
    requiredPackages: ["catch_account", "catch_events", "catch_payments", "catch_platform", "catch_profiles", "flutter"],
    allowedPackages: ["catch_account", "catch_events", "catch_kernel", "catch_l10n", "catch_payments", "catch_platform", "catch_profiles", "catch_tokens", "catch_ui", "cloud_firestore", "cloud_functions", "flutter", "flutter_riverpod", "freezed_annotation", "geolocator", "json_annotation", "riverpod_annotation", "shared_preferences"],
    forbiddenPackages: ["health", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: ["health", "razorpay_flutter"],
    boundary: "bookings context",
  },
  // Connections: swipes, matches and Cross Paths suggestions, invitations
  // and holds, over Firestore and the swipe callables. It is plain Dart and
  // draws nothing, so no UI library may join it.
  catch_connections: {
    context: "connections",
    projectRoot: "packages/catch_connections",
    requiredPackages: ["catch_events", "catch_platform", "catch_profiles"],
    allowedPackages: ["catch_events", "catch_kernel", "catch_platform", "catch_profiles", "cloud_firestore", "cloud_functions", "collection", "freezed_annotation", "json_annotation", "riverpod_annotation"],
    forbiddenPackages: ["catch_ui", "cupertino_ui", "flutter_riverpod", "material_ui"],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "connections context",
  },
  // Discovery: cities, event search and recommendations, saved events and
  // the profile's starting location, over Firestore and the explore
  // callables. It draws nothing, so no UI library may join it.
  catch_discovery: {
    context: "discovery",
    projectRoot: "packages/catch_discovery",
    requiredPackages: ["catch_events", "catch_platform", "catch_profiles", "flutter"],
    allowedPackages: ["catch_events", "catch_kernel", "catch_platform", "catch_profiles", "cloud_firestore", "cloud_functions", "flutter", "freezed_annotation", "json_annotation", "riverpod_annotation"],
    forbiddenPackages: ["catch_ui", "cupertino_ui", "flutter_riverpod", "material_ui"],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "discovery context",
  },
  // Host forms, their responses, applications and event offers: domain and
  // data over Firestore and the form callables, and the form rows, labels and
  // question tiles in parts/, drawn with widgets and catch_ui. The Host app
  // draws these, so the consumer app's plugins stay out.
  catch_forms: {
    context: "forms",
    projectRoot: "packages/catch_forms",
    requiredPackages: ["catch_account", "catch_events", "catch_platform", "flutter"],
    allowedPackages: ["catch_account", "catch_events", "catch_kernel", "catch_l10n", "catch_platform", "catch_ui", "cloud_firestore", "cloud_functions", "collection", "crypto", "flutter", "meta", "riverpod_annotation", "shared_preferences"],
    forbiddenPackages: ["health", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: ["health", "razorpay_flutter"],
    boundary: "forms context",
  },
  // Organizers, their team and roles, organizer pages, follows and claims:
  // domain and data over Firestore and the organizer callables, and the page
  // tile and team row in parts/, drawn with widgets and catch_ui. The Host
  // app draws these, so the consumer app's plugins stay out.
  catch_organizers: {
    context: "organizers",
    projectRoot: "packages/catch_organizers",
    requiredPackages: ["catch_account", "catch_events", "catch_formats", "catch_platform", "flutter"],
    allowedPackages: ["catch_account", "catch_events", "catch_formats", "catch_kernel", "catch_l10n", "catch_platform", "catch_ui", "cloud_firestore", "cloud_functions", "collection", "flutter", "flutter_riverpod", "freezed_annotation", "json_annotation", "meta", "riverpod_annotation", "shared_preferences"],
    forbiddenPackages: ["health", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: ["health", "razorpay_flutter"],
    boundary: "organizers context",
  },
  // The pages both apps show (#3094): event, organizer, chat, sign-in, the
  // app frame. A page composes any context with catch_ui, and no app or the
  // root package may join it.
  catch_pages: {
    projectRoot: "packages/catch_pages",
    requiredPackages: ["catch_platform", "catch_ui", "flutter"],
    allowedPackages: ["audioplayers", "catch_account", "catch_bookings", "catch_connections", "catch_discovery", "catch_events", "catch_formats", "catch_kernel", "catch_l10n", "catch_live", "catch_messaging", "catch_organizers", "catch_payments", "catch_platform", "catch_profiles", "catch_reviews", "catch_safety", "catch_tokens", "catch_ui", "cloud_functions", "firebase_auth", "firebase_core", "firebase_messaging", "firebase_storage", "flutter", "flutter_riverpod", "freezed_annotation", "go_router", "material_ui", "riverpod_annotation"],
    forbiddenPackages: ["catch_dating_app", "health", "razorpay_flutter"],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "shared pages",
  },
  catch_l10n: {
    projectRoot: "packages/l10n",
    requiredPackages: ["flutter", "flutter_localizations", "intl"],
    // material_ui carries the Material localizations that gen-l10n imports.
    allowedPackages: ["flutter", "flutter_localizations", "intl", "material_ui"],
    forbiddenPackages: [],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "localization catalog",
  },
  catch_platform: {
    projectRoot: "packages/platform",
    requiredPackages: ["catch_kernel", "catch_l10n", "flutter"],
    allowedPackages: ["catch_kernel", "catch_l10n", "catch_tokens", "catch_ui", "cloud_firestore", "cloud_functions", "collection", "connectivity_plus", "country_code_picker", "crypto", "firebase_analytics", "firebase_app_check", "firebase_auth", "firebase_core", "firebase_crashlytics", "firebase_messaging", "firebase_remote_config", "firebase_storage", "flutter", "flutter_native_splash", "flutter_reorderable_grid_view", "flutter_riverpod", "freezed_annotation", "geolocator", "go_router", "google_maps_flutter", "idb_shim", "intl", "material_ui", "mobile_scanner", "package_info_plus", "path_provider", "riverpod_annotation", "share_plus", "shared_preferences", "sqlite3", "timezone", "url_launcher"],
    forbiddenPackages: [],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "platform seam",
  },
  catch_tokens: {
    projectRoot: "packages/catch_tokens",
    requiredPackages: ["flutter"],
    // Flutter's Material library ships as material_ui, outside the SDK.
    allowedPackages: ["flutter", "material_ui"],
    forbiddenPackages: [],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "Flutter-only token",
  },
  catch_ui: {
    projectRoot: "packages/catch_ui",
    requiredPackages: ["flutter", "catch_tokens", "skeletonizer"],
    // Pure drawing packages only: skeletonizer paints loading states and
    // qr_flutter paints a ticket's code. Neither does I/O or adds a plugin.
    // Flutter's Material and Cupertino libraries ship as material_ui and
    // cupertino_ui, outside the SDK.
    allowedPackages: ["flutter", "catch_tokens", "cupertino_ui", "material_ui", "skeletonizer", "qr_flutter"],
    requiredVersions: {skeletonizer: "2.1.3"},
    forbiddenPackages: [],
    requiredPlugins: [],
    forbiddenPlugins: [],
    boundary: "presentation-only UI",
  },
  consumer: {
    projectRoot: "apps/consumer",
    requiredPackages: ["razorpay_flutter"],
    // The guest app dropped HealthKit and Health Connect for v1 (21 Dec 2026):
    // App Review rejects health access with no visible use. Bringing it back
    // is a product decision, so the graph forbids it until then.
    forbiddenPackages: ["catch_dating_app", "health", "shimmer", "skeletonizer"],
    requiredPlugins: ["razorpay_flutter"],
    forbiddenPlugins: ["health"],
  },
  host: {
    projectRoot: "apps/host",
    requiredPackages: [],
    forbiddenPackages: ["catch_dating_app", "health", "razorpay_flutter", "shimmer", "skeletonizer"],
    requiredPlugins: [],
    forbiddenPlugins: ["health", "razorpay_flutter"],
  },
});

export function declaredPackageNamesFromPubspec(source) {
  return new Set(declaredPackageVersionsFromPubspec(source).keys());
}

export function declaredPackageVersionsFromPubspec(source) {
  const versions = new Map();
  let inDependencies = false;
  for (const line of source.split(/\r?\n/u)) {
    if (line === "dependencies:") {
      inDependencies = true;
      continue;
    }
    if (inDependencies && /^\S/u.test(line) && line.trim().length > 0) break;
    const match = inDependencies
      ? line.match(/^  ([a-zA-Z0-9_]+):(?:\s+(.*))?$/u)
      : null;
    if (match) {
      const version = (match[2] ?? "").replace(/\s+#.*$/u, "").trim()
        .replace(/^(['"])(.*)\1$/u, "$2");
      versions.set(match[1], version);
    }
  }
  return versions;
}

export function pluginNamesFromMetadata(source) {
  const metadata = JSON.parse(source);
  const names = new Set();
  for (const plugins of Object.values(metadata.plugins ?? {})) {
    for (const plugin of plugins ?? []) {
      if (plugin?.name) names.add(plugin.name);
    }
  }
  return names;
}

export function validateRoleGraph({
  role,
  declaredPackages,
  declaredVersions = new Map(),
  pluginPackages,
  policy = packageGraphPolicy,
}) {
  const contract = policy[role];
  if (!contract) return [`Unknown app role '${role}'.`];
  const findings = [];
  for (const packageName of contract.requiredPackages) {
    if (!declaredPackages.has(packageName)) {
      findings.push(`${role}: required package '${packageName}' is absent.`);
    }
  }
  for (const packageName of contract.forbiddenPackages) {
    if (declaredPackages.has(packageName)) {
      findings.push(`${role}: forbidden package '${packageName}' is present.`);
    }
  }
  for (const packageName of declaredPackages) {
    if (contract.allowedPackages && !contract.allowedPackages.includes(packageName)) {
      findings.push(`${role}: dependency '${packageName}' is outside the ${contract.boundary} boundary.`);
    }
  }
  for (const [packageName, version] of Object.entries(contract.requiredVersions ?? {})) {
    if (declaredPackages.has(packageName) && declaredVersions.get(packageName) !== version) {
      findings.push(`${role}: package '${packageName}' must be pinned to '${version}'.`);
    }
  }
  for (const pluginName of contract.requiredPlugins) {
    if (!pluginPackages.has(pluginName)) {
      findings.push(`${role}: required native plugin '${pluginName}' is absent.`);
    }
  }
  for (const pluginName of contract.forbiddenPlugins) {
    if (pluginPackages.has(pluginName)) {
      findings.push(`${role}: forbidden native plugin '${pluginName}' is present.`);
    }
  }
  return findings;
}

export function scanAppPackageGraphs({
  root = defaultRoot,
  policy = packageGraphPolicy,
} = {}) {
  const findings = [];
  const reports = {};
  const promoted = new Set(contextPackagesOf(readContextMap(root)).map((entry) => entry.package));
  for (const name of promoted) {
    if (policy[name] == null) {
      findings.push(`${name}: promoted context package has no package-graph policy; add one to packageGraphPolicy.`);
    }
  }
  for (const [role, contract] of Object.entries(policy)) {
    if (contract.context != null && !promoted.has(role)) continue;
    const projectRoot = path.join(root, contract.projectRoot);
    const pubspecPath = path.join(projectRoot, "pubspec.yaml");
    const pluginsPath = path.join(projectRoot, ".flutter-plugins-dependencies");
    if (!fs.existsSync(pubspecPath)) {
      findings.push(`${role}: missing ${path.relative(root, pubspecPath)}.`);
      continue;
    }
    const pubspecSource = fs.readFileSync(pubspecPath, "utf8");
    if (!/^resolution:\s+workspace\s*$/mu.test(pubspecSource)) {
      findings.push(`${role}: pubspec must use the repository workspace lock.`);
    }
    const declaredPackages = declaredPackageNamesFromPubspec(pubspecSource);
    const declaredVersions = declaredPackageVersionsFromPubspec(pubspecSource);
    const policyPluginNames = new Set([
      ...contract.requiredPlugins,
      ...contract.forbiddenPlugins,
    ]);
    const hasGeneratedPluginMetadata = fs.existsSync(pluginsPath);
    const pluginPackages = hasGeneratedPluginMetadata
      ? pluginNamesFromMetadata(fs.readFileSync(pluginsPath, "utf8"))
      : new Set(
          [...declaredPackages].filter((packageName) =>
            policyPluginNames.has(packageName)
          ),
        );
    findings.push(
      ...validateRoleGraph({
        role,
        declaredPackages,
        declaredVersions,
        pluginPackages,
        policy,
      }),
    );
    reports[role] = {
      projectRoot: contract.projectRoot,
      declaredPackageCount: declaredPackages.size,
      pluginCount: pluginPackages.size,
      pluginMetadataSource: hasGeneratedPluginMetadata
        ? "flutter-generated"
        : "declared-policy-plugins",
      hasHealth: declaredPackages.has("health"),
      hasRazorpay: declaredPackages.has("razorpay_flutter"),
    };
  }
  const appPubspecPath = path.join(root, "pubspec.yaml");
  if (fs.existsSync(appPubspecPath)) {
    const appPackages = declaredPackageNamesFromPubspec(fs.readFileSync(appPubspecPath, "utf8"));
    for (const engine of ["shimmer", "skeletonizer"]) {
      if (appPackages.has(engine)) {
        findings.push(`app: loading dependency '${engine}' must stay behind catch_ui.`);
      }
    }
  }
  findings.push(...appImportFindings({root}));
  return {findings, reports};
}

// No shared package imports an app, and no app imports another app. The
// allowlists above keep an app out of every pubspec; this catches an import
// the workspace would resolve without one. It was the import half of
// tool/architecture/move_screens.mjs --check, kept when that tool retired.
const appDartRoots = ["lib", "test", "integration_test"];
const skippedDirectories = new Set([".dart_tool", "build", "node_modules"]);
const packageImport = /^(?:import|export)\s+['"]package:([A-Za-z_][A-Za-z0-9_]*)\//gmu;

function dartFilesUnder(dir) {
  if (!fs.existsSync(dir)) return [];
  return fs.readdirSync(dir, {withFileTypes: true}).flatMap((entry) => {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) return skippedDirectories.has(entry.name) ? [] : dartFilesUnder(full);
    return entry.name.endsWith(".dart") ? [full] : [];
  });
}

const subdirectories = (dir) => fs.existsSync(dir)
  ? fs.readdirSync(dir, {withFileTypes: true}).filter((entry) => entry.isDirectory()).map((entry) => entry.name)
  : [];

export function appImportFindings({root = defaultRoot} = {}) {
  const apps = new Map();
  for (const app of subdirectories(path.join(root, "apps"))) {
    const pubspec = path.join(root, "apps", app, "pubspec.yaml");
    const name = fs.existsSync(pubspec) ? /^name:\s*(\S+)/mu.exec(fs.readFileSync(pubspec, "utf8"))?.[1] : null;
    if (name != null) apps.set(name, app);
  }
  const scanned = [
    ...subdirectories(path.join(root, "packages")).map((dir) => ({owner: null, dir: path.join(root, "packages", dir, "lib")})),
    ...[...apps.values()].flatMap((app) => appDartRoots.map((dir) => ({owner: app, dir: path.join(root, "apps", app, dir)}))),
  ];
  const findings = [];
  for (const {owner, dir} of scanned) {
    for (const file of dartFilesUnder(dir)) {
      const relative = path.relative(root, file).split(path.sep).join("/");
      for (const match of fs.readFileSync(file, "utf8").matchAll(packageImport)) {
        const app = apps.get(match[1]);
        if (app == null || app === owner) continue;
        findings.push(owner == null
          ? `${relative} imports package:${match[1]}; the shared packages never import an app.`
          : `${relative} (apps/${owner}) imports package:${match[1]} (apps/${app}).`);
      }
    }
  }
  return findings;
}

function runCli() {
  const result = scanAppPackageGraphs();
  console.log(JSON.stringify(result, null, 2));
  if (result.findings.length > 0) process.exitCode = 1;
}

const isMain = process.argv[1]
  ? path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)
  : false;
if (isMain) runCli();
