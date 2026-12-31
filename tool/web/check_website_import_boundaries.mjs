#!/usr/bin/env node
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import ts from "typescript";

const repoRoot = path.resolve(
  path.dirname(fileURLToPath(import.meta.url)),
  "../.."
);
const websiteSrcRoot = path.join(repoRoot, "website/src");
const websiteContentRoot = path.join(websiteSrcRoot, "content");
const functionsGeneratedRoot = path.join(repoRoot, "functions/src/platform/generated");
const allowedSourceExtensions = new Set([".ts", ".tsx"]);
const args = parseArgs(process.argv.slice(2));

if (args.help) {
  printHelp();
  process.exit(0);
}

const allowedFeatureImports = new Map([
  // A renewal reminder's open-the-app page offers the shared store badges.
  ["appMemberships", new Set(["marketing"])],
  // Proving a claim needs an account-ready profile, so the claim page reuses
  // the shared account step that follow and registration use.
  ["claims", new Set(["account", "marketing", "organizers"])],
  ["events", new Set(["account", "marketing", "organizers", "reviews", "eventMessaging"])],
  // Verified event text preferences are shared by registration and guest runtime.
  ["eventAssistance", new Set(["eventMessaging"])],
  // The guest's live page shows their matches or stage turn in place.
  ["eventRuntime", new Set(["eventMessaging", "eventMatches", "eventPhotos"])],
  // A judge signs in with the one shared sign-in sheet.
  ["eventMatches", new Set(["account"])],
  // askOutmore fills in the city the visitor chose anywhere on the site.
  ["askOutmore", new Set(["marketing"])],
  // A demo night starts through the plan-a-night tool's flow and phone step.
  ["demoNight", new Set(["account", "tryIt"])],
  // The guest list try-it tool shares the try-it tools' phone step (the one
  // sign-in sheet), cities, column choice and store badges.
  ["guestImportTryIt", new Set(["account", "marketing", "tryIt"])],
  // The discovery pages (/<city>/<format>/, /new-to-<city>/) read the city
  // catalog and chrome the city pages own, and send city alerts through the
  // site lead client (features/marketing); Explore ends with their capture.
  ["discovery", new Set(["home", "marketing"])],
  ["home", new Set(["discovery", "marketing", "organizers", "waitlist"])],
  // The agent consent page and the connected agents sign members in with the
  // one shared sign-in sheet.
  ["agents", new Set(["account"])],
  // So does the event review page an agent links to.
  ["eventReview", new Set(["account"])],
  // The host billing portal signs owners in with the one shared sign-in sheet.
  ["hostBilling", new Set(["account"])],
  // The host landing's hero hands a pasted Instagram to the page-from-link tool.
  ["host", new Set(["askOutmore", "marketing", "tryIt"])],
  // Your organizer signs hosts in with the one shared sheet, says where the
  // trial and the next bill stand as billing does, and drafts an event with
  // the sign-up's form.
  ["hostHome", new Set(["account", "hostBilling", "hostStart", "marketing", "tryIt"])],
  // The trial page's start leads with the founding places and offers Catch
  // Host with the shared store badges, QR code and link capture. Signing up
  // there uses the one phone-code step and the try-it tools' commands.
  ["hostStart", new Set(["account", "marketing", "tryIt"])],
  ["organizers", new Set(["account", "claims", "events", "marketing", "reviews"])],
  // The organizer page on the organizer's own address draws the same sections.
  ["ownDomain", new Set(["organizers"])],
  // Reports' export upload shares the try-it tools' phone step (the one
  // sign-in sheet), cities, dates, column choice and store badges, and the
  // numbers report's amount parser.
  ["pastSalesTryIt", new Set(["account", "marketing", "tryIt"])],
  // A playbook page's closing band carries Catch Host's store badges, a tool
  // form opens the page's try-it tool (the guest list and Reports' export
  // uploads are their own features), and the /refer/ form carries the
  // referral sign-in above it.
  // The walkthrough page's form is the slot picker (features/walkthroughs).
  // /host/start/'s first band is the host sign-up (features/hostStart).
  ["playbook", new Set(["askOutmore", "demoNight", "guestImportTryIt", "hostStart", "marketing", "pastSalesTryIt", "referral", "tryIt", "walkthroughs"])],
  // The not-found page ends in the guest pages' shared phone bar.
  ["notFound", new Set(["marketing"])],
  // The /refer/ form signs the referrer in with the one shared sign-in sheet.
  ["referral", new Set(["account"])],
  ["reviews", new Set(["organizers"])],
  // A try-it tool confirms the phone with the one shared sign-in sheet and
  // ends with Catch Host's store badges.
  ["tryIt", new Set(["account", "marketing"])],
  // The sample wedding shows the real link pages over made-up data.
  ["weddingSample", new Set(["householdRsvp", "programmes"])],
  // Booking a walkthrough confirms the WhatsApp number with the one shared
  // sign-in sheet, as the try-it tools do.
  ["walkthroughs", new Set(["account"])],
  ["weddings", new Set(["askOutmore"])],
]);

/**
 * The website's Firebase service modules, all in shared/firebase/: firebase.ts
 * (the callers' entry, which re-exports the per-domain modules), the
 * per-domain modules (runtime.ts holds the shared runtime and the
 * callable invoke), and the read-model, account-linking and config modules.
 * Only they load the browser Firebase SDK, and only the per-domain modules
 * import the generated callable types, so every callable gets the shared App
 * Check deadline, the "configured" checks and typed payloads.
 */
const firebaseServiceFiles = new Set([
  "shared/firebase/firebase.ts",
  "shared/firebase/firebaseClaimAccountLinking.ts",
  "shared/firebase/firebaseConfig.ts",
  "shared/firebase/firebaseReadModels.ts",
]);
const firebaseServiceDirectory = "shared/firebase/";

function firebaseDomainModule(relativePath) {
  return relativePath.startsWith(firebaseServiceDirectory) && !firebaseServiceFiles.has(relativePath) &&
    !relativePath.slice(firebaseServiceDirectory.length).includes("/") && !/\.test\./.test(relativePath);
}

function firebaseServiceFile(relativePath) {
  return firebaseServiceFiles.has(relativePath) || firebaseDomainModule(relativePath);
}

if (args.selfTest) {
  runSelfTest();
  process.exit(0);
}


function walkSourceFiles(directory) {
  const files = [];
  for (const entry of fs.readdirSync(directory, {withFileTypes: true})) {
    const absolutePath = path.join(directory, entry.name);
    if (entry.isDirectory()) {
      files.push(...walkSourceFiles(absolutePath));
      continue;
    }
    if (allowedSourceExtensions.has(path.extname(entry.name))) {
      files.push(absolutePath);
    }
  }
  return files;
}

function relativeToWebsiteSource(absolutePath) {
  return path.relative(websiteSrcRoot, absolutePath).split(path.sep).join("/");
}

function isInside(parent, child) {
  const relativePath = path.relative(parent, child);
  return relativePath === "" ||
    (!relativePath.startsWith("..") && !path.isAbsolute(relativePath));
}

function layerFor(relativePath) {
  const parts = relativePath.split("/");
  if (relativePath.startsWith("../app/") || relativePath === "../proxy.ts") return {name: "next-entry"};
  if (parts[0] === "server") return {name: "server"};
  if (parts[0] === "app") return {name: "app"};
  if (parts[0] === "content") return {name: "content"};
  if (parts[0] === "features") return {name: "feature", feature: parts[1] ?? ""};
  if (parts[0] === "generated") return {name: "generated"};
  if (relativePath.startsWith("shared/contracts/generated/")) return {name: "contract"};
  if (relativePath.startsWith("shared/analytics/") || firebaseServiceFile(relativePath)) return {name: "service"};
  if (parts[0] === "shared") return {name: "shared"};
  if (parts[0] === "stories") return {name: "story"};
  return {name: "root"};
}

function browserFirebaseImport(specifier, sourceRelativePath) {
  return /^firebase(?:\/|$)/.test(specifier) && !firebaseServiceFile(sourceRelativePath) &&
    !/\.test\./.test(sourceRelativePath);
}

function sourceModule(source) {
  return ts.createSourceFile("boundary.tsx", source, ts.ScriptTarget.Latest, true, ts.ScriptKind.TSX);
}

function importSpecifiers(source) {
  const specifiers = [];
  const add = value => {if (value && ts.isStringLiteralLike(value)) specifiers.push(value.text);};
  function visit(node) {
    if (ts.isImportDeclaration(node) || ts.isExportDeclaration(node)) add(node.moduleSpecifier);
    if (ts.isImportEqualsDeclaration(node) && ts.isExternalModuleReference(node.moduleReference)) add(node.moduleReference.expression);
    if (ts.isImportTypeNode(node) && ts.isLiteralTypeNode(node.argument)) add(node.argument.literal);
    if (ts.isCallExpression(node) && (node.expression.kind === ts.SyntaxKind.ImportKeyword ||
        (ts.isIdentifier(node.expression) && node.expression.text === "require"))) add(node.arguments[0]);
    ts.forEachChild(node, visit);
  }
  visit(sourceModule(source));
  return specifiers;
}

function isClientModule(source) {
  for (const statement of sourceModule(source).statements) {
    if (!ts.isExpressionStatement(statement) || !ts.isStringLiteral(statement.expression)) return false;
    if (statement.expression.text === "use client") return true;
  }
  return false;
}

function privilegedImport(specifier, sourceRelativePath, sourceLayer, source) {
  return /^(firebase-admin(?:\/|$)|node:)/.test(specifier) &&
    (isClientModule(source) || !["server", "next-entry"].includes(sourceLayer.name)) &&
    !/\.test\./.test(sourceRelativePath);
}

function allowedExternalImport(sourceRelativePath, targetAbsolutePath) {
  if (layerFor(sourceRelativePath).name === "next-entry" &&
      isInside(path.join(repoRoot, "website/app"), targetAbsolutePath)) return true;
  // The guest page plays the reveal art the apps bundle: one copy for both.
  if (sourceRelativePath === "features/eventRuntime/model/eventRuntimeMotion.ts" &&
      isInside(path.join(repoRoot, "assets/motion/event_success"), targetAbsolutePath)) return true;
  // The app-capture records are bundled at build time from the one manifest
  // tool/marketing/sync_website_media.mjs writes beside the images.
  if (sourceRelativePath === "app/marketingCaptures.ts" &&
      targetAbsolutePath === path.join(repoRoot, "website/public/assets/app-screenshots/manifest.json")) return true;
  // Storybook guest pages read the demo world the app captures read; the
  // reader's test checks its derivation against the world validator.
  if (sourceRelativePath.startsWith("stories/fixtures/demoWorld.") && [
    "tool/demo/demo_seed/scenarios/host-marketing-india.json",
    "tool/demo/demo_seed/personas/india_core_sales_personas.draft.json",
    "tool/demo/lib/demo_world.mjs",
  ].some(target => targetAbsolutePath === path.join(repoRoot, target))) return true;
  // The private page test drives the Next proxy itself, which sits beside
  // website/src, to pin that receipts, offers and invitations stay unstored.
  if (sourceRelativePath === "server/privatePageCache.test.ts" &&
    targetAbsolutePath === path.join(repoRoot, "website/proxy")) return true;
  // So does the own-address test, which pins its 404, 503 and cache answers.
  if (sourceRelativePath === "server/ownDomainPage.test.ts" &&
    targetAbsolutePath === path.join(repoRoot, "website/proxy")) return true;
  // The route test asks the live site about every page in the register,
  // including its sitemap, which Next keeps in website/app.
  if (sourceRelativePath === "server/routeContract.test.ts" && [
    "design/website/routes.json", "website/app/sitemap.xml/route",
  ].some(target => targetAbsolutePath === path.join(repoRoot, target))) return true;
  // Explore's headline test checks every state's lead against the release
  // smoke's accepted leads, which run only after deploy.
  if (sourceRelativePath === "features/home/ui/sections/exploreSmokeContract.test.ts" &&
    targetAbsolutePath === path.join(repoRoot, "website/scripts/next/deployedSmoke.mjs")) return true;
  // The public page read models are Functions documents; their reader
  // validates them with the generated validators and types.
  if (sourceRelativePath === "server/repositories/publicPageRepository.ts" &&
    targetAbsolutePath === path.join(repoRoot, "tool/contracts/generated/schema_contract_validators.mjs")) return true;
  // The agent pages' stories and test list every scope and tool there is, so
  // one added to the catalog without its words fails here. Neither ships.
  if (["stories/AgentAccess.stories.tsx", "features/agents/model/agentsModel.test.ts"].includes(sourceRelativePath) &&
    targetAbsolutePath === path.join(repoRoot, "contracts/commands/catalog.json")) return true;
  return (
    sourceRelativePath === "features/organizers/model/types.ts" ||
    sourceRelativePath === "features/hostBilling/model/contracts.ts" ||
    firebaseDomainModule(sourceRelativePath) ||
    sourceRelativePath === "server/repositories/publicPageRepository.ts"
  ) && isInside(functionsGeneratedRoot, targetAbsolutePath);
}

function isAllowedGeneratedImport(sourceRelativePath) {
  return sourceRelativePath === "features/organizers/model/data.ts";
}

function allowedCrossFeatureImport(sourceLayer, targetLayer) {
  return allowedFeatureImports.get(sourceLayer.feature)?.has(targetLayer.feature) ?? false;
}

function violationFor(sourceRelativePath, sourceLayer, targetLayer, targetRelativePath) {
  if (targetLayer.name === "server" && !["server", "next-entry"].includes(sourceLayer.name)) {
    return "browser layers must not import server modules; shared DTO types belong outside server";
  }
  if (sourceLayer.name === "server") {
    if (["service", "generated", "story", "root"].includes(targetLayer.name)) {
      return "server readers must not import browser services or build-time data";
    }
    return null;
  }
  if (sourceLayer.name === "next-entry") return null;
  if (sourceLayer.name === "story") return null;

  if (sourceLayer.name === "contract") {
    return targetLayer.name === "contract" ? null :
      "generated contracts must not import application or UI layers";
  }

  if (sourceLayer.name === "content") {
    if (targetLayer.name !== "content") {
      return "content modules must remain data-only and may only import other content modules";
    }
    return null;
  }

  if (sourceLayer.name === "shared") {
    if (targetLayer.name === "app" || targetLayer.name === "feature") {
      return "shared modules must not import app or feature modules";
    }
    if (targetLayer.name === "generated") {
      return "shared modules must not import generated website projections directly";
    }
    if (targetLayer.name === "content") {
      // This one public chrome adapter consumes the site-wide authored owner.
      // Other shared modules and all route-specific content remain forbidden.
      if ((sourceRelativePath === "shared/site/PublicSiteChrome.tsx" ||
          sourceRelativePath === "shared/site/PublicSiteChrome.test.tsx") &&
          targetRelativePath === "content/site.ts") return null;
      return "shared UI modules must not own or depend on route-specific marketing content";
    }
    return null;
  }

  if (sourceLayer.name === "feature") {
    if (targetLayer.name === "app" || targetLayer.name === "root") {
      return "feature modules must not import app-shell or uncategorized root modules";
    }
    if (targetLayer.name === "generated" && !isAllowedGeneratedImport(sourceRelativePath)) {
      return "generated organizer projections must be read through features/organizers/model/data.ts";
    }
    if (
      targetLayer.name === "feature" &&
      targetLayer.feature !== sourceLayer.feature &&
      !allowedCrossFeatureImport(sourceLayer, targetLayer)
    ) {
      return `feature '${sourceLayer.feature}' must not import feature '${targetLayer.feature}' without a scanner allowlist`;
    }
    return null;
  }

  if (sourceLayer.name === "app") {
    if (targetLayer.name === "root") {
      return "app-shell modules must not import uncategorized root modules";
    }
    return null;
  }

  if (sourceLayer.name === "service") {
    if (
      targetLayer.name === "app" ||
      targetLayer.name === "content" ||
      targetLayer.name === "feature" ||
      targetLayer.name === "shared"
    ) {
      return "root service modules must stay independent of app, content, feature, and shared UI modules";
    }
    return null;
  }

  if (sourceLayer.name === "root") {
    if (targetLayer.name !== "service") {
      return "uncategorized root modules must not import production app layers";
    }
  }

  return null;
}

const violations = [];
const nextRoot = path.join(repoRoot, "website/app");
const proxyPath = path.join(repoRoot, "website/proxy.ts");
for (const file of [...walkSourceFiles(websiteSrcRoot),
  ...(fs.existsSync(nextRoot) ? walkSourceFiles(nextRoot) : []),
  ...(fs.existsSync(proxyPath) ? [proxyPath] : [])]) {
  const sourceRelativePath = relativeToWebsiteSource(file);
  const sourceLayer = layerFor(sourceRelativePath);
  const source = fs.readFileSync(file, "utf8");

  const contentSourceReason = contentSourceViolation(
    sourceRelativePath,
    sourceLayer,
    source
  );
  if (contentSourceReason !== null) {
    violations.push({
      source: sourceRelativePath,
      specifier: "<module source>",
      reason: contentSourceReason,
    });
  }

  for (const specifier of importSpecifiers(source)) {
    if (privilegedImport(specifier, sourceRelativePath, sourceLayer, source)) {
      violations.push({source: sourceRelativePath, specifier,
        reason: "privileged runtime packages must remain in server modules"});
    }
    if (browserFirebaseImport(specifier, sourceRelativePath)) {
      violations.push({source: sourceRelativePath, specifier,
        reason: "the browser Firebase SDK loads only in the Firebase service modules; call firebase.ts instead"});
    }
    if (webUiDeepImport(specifier)) {
      violations.push({
        source: sourceRelativePath,
        specifier,
        reason: "shared web UI must be imported from @catch/web-ui or an entry its package.json exports, without deep imports",
      });
      continue;
    }
    const aliasedTarget = contentAliasTarget(specifier);
    if (!specifier.startsWith(".") && aliasedTarget === null) continue;

    const targetAbsolutePath = aliasedTarget ?? path.resolve(path.dirname(file), specifier);
    if (!isInside(websiteSrcRoot, targetAbsolutePath)) {
      if (!allowedExternalImport(sourceRelativePath, targetAbsolutePath)) {
        violations.push({
          source: sourceRelativePath,
          specifier,
          reason: "relative import leaves website/src without an explicit allowlist",
        });
      }
      continue;
    }

    const targetRelativePath = relativeToWebsiteSource(resolveModulePath(targetAbsolutePath));
    const targetLayer = layerFor(targetRelativePath);
    const clientImportsServer = isClientModule(source) && targetLayer.name === "server";
    const reason = clientImportsServer ? "client components must not import server modules" :
      violationFor(sourceRelativePath, sourceLayer, targetLayer, targetRelativePath);
    if (reason !== null) {
      violations.push({source: sourceRelativePath, specifier, reason});
    }
  }
}

function contentSourceViolation(sourceRelativePath, sourceLayer, source) {
  if (sourceLayer.name !== "content") return null;
  if (sourceRelativePath.endsWith(".tsx")) {
    return "content modules must not own JSX; render content in feature or shared UI adapters";
  }
  if (/\bimport\.meta\.env\b/.test(source)) {
    return "content modules must not read import.meta.env; feature adapters own environment values";
  }
  return null;
}

if (violations.length > 0) {
  console.error("Website import boundary violations:");
  for (const violation of violations) {
    console.error(
      `- ${violation.source} imports ${violation.specifier}: ${violation.reason}`
    );
  }
  process.exitCode = 1;
} else {
  console.log("Website import boundaries passed.");
}

function resolveModulePath(absolutePath) {
  if (path.extname(absolutePath)) return absolutePath;
  for (const extension of [".ts", ".tsx", ".json"]) {
    const candidate = `${absolutePath}${extension}`;
    if (fs.existsSync(candidate)) return candidate;
  }
  for (const extension of [".ts", ".tsx"]) {
    const candidate = path.join(absolutePath, `index${extension}`);
    if (fs.existsSync(candidate)) return candidate;
  }
  return absolutePath;
}

function contentAliasTarget(specifier) {
  if (specifier === "@content") return websiteContentRoot;
  if (!specifier.startsWith("@content/")) return null;
  return path.join(websiteContentRoot, specifier.slice("@content/".length));
}

function parseArgs(argv) {
  const parsed = {help: false, selfTest: false};
  for (const arg of argv) {
    if (arg === "--help" || arg === "-h") parsed.help = true;
    else if (arg === "--self-test") parsed.selfTest = true;
    else if (arg === "--check" || arg === "--summary") {
      // Default scan mode; accepted for consistency with repo checkers.
    } else {
      console.error(`Unknown argument: ${arg}`);
      process.exit(64);
    }
  }
  return parsed;
}

function printHelp() {
  console.log(`Usage: node tool/web/check_website_import_boundaries.mjs [--check] [--self-test]

Checks marketing website import boundaries, including content imports, JSX
ownership, and environment-access boundaries.
`);
}

/** A subpath @catch/web-ui's package.json exports is public API, not a deep import. */
function webUiDeepImport(specifier, exportsMap = webUiPackageExports()) {
  if (!specifier.startsWith("@catch/web-ui/")) return false;
  return !Object.hasOwn(exportsMap, `./${specifier.slice("@catch/web-ui/".length)}`);
}

function webUiPackageExports() {
  return JSON.parse(fs.readFileSync(path.join(repoRoot, "packages/web-ui/package.json"), "utf8")).exports ?? {};
}

function runSelfTest() {
  assert.equal(webUiDeepImport("@catch/web-ui"), false);
  assert.equal(webUiDeepImport("@catch/web-ui/artwork", {".": {}, "./artwork": {}}), false);
  assert.equal(webUiDeepImport("@catch/web-ui/src/components/CatchText", {".": {}, "./artwork": {}}), true);
  // Analytics services may share pure contracts, never UI or feature state.
  assert.deepEqual(layerFor("shared/analytics/adContext.ts"), {name: "service"});
  assert.deepEqual(layerFor("shared/contracts/generated/managePublicEventCheckoutCallablePayload.ts"), {name: "contract"});
  assert.equal(violationFor("shared/analytics/adContext.ts", {name: "service"}, {name: "contract"}), null);
  assert.equal(violationFor("shared/analytics/adContext.ts", {name: "service"}, {name: "service"}), null);
  for (const layer of ["app", "feature", "shared", "content"]) {
    assert.match(violationFor("shared/analytics/adContext.ts", {name: "service"}, {name: layer}), /must stay independent/);
  }
  for (const layer of ["app", "feature", "shared", "content", "service", "server"]) {
    assert.ok(violationFor("shared/contracts/generated/test.ts", {name: "contract"}, {name: layer}));
  }
  assert.match(violationFor("features/home/model/exploreModel.ts", {name: "feature", feature: "home"}, {name: "feature", feature: "events"}, "features/events/ui/GuestEventEntry.tsx"), /without a scanner allowlist/);
  const imports = importSpecifiers(`
    // export * from "ignored-comment";
    const example = 'import("ignored-string")';
    import type {PublicDto} from "../server/dto";
    export {read} from "../server/catalog";
    export * from "firebase-admin/firestore";
    export * as admin from "firebase-admin/app";
    const lazy = import /* comment */ ("node:fs");
    const required = require("node:crypto");
    import filesystem = require("node:path");
    type Reader = import("../server/reader").Reader;
  `);
  assert.deepEqual(imports, ["../server/dto", "../server/catalog", "firebase-admin/firestore",
    "firebase-admin/app", "node:fs", "node:crypto", "node:path", "../server/reader"]);
  for (const source of ['"use client"; export * from "firebase-admin/app";', '/* boundary */ "use client"\nimport "node:fs";']) {
    assert.equal(isClientModule(source), true);
    assert.equal(privilegedImport(importSpecifiers(source)[0], "../app/client.tsx", {name: "next-entry"}, source), true);
  }
  assert.equal(isClientModule('// "use client";\nconst text = "use client";'), false);

  // Only the Firebase service modules load the browser SDK; tests may mock it.
  for (const file of firebaseServiceFiles) {
    assert.deepEqual(layerFor(file), {name: "service"});
    assert.equal(browserFirebaseImport("firebase/functions", file), false);
  }
  assert.equal(browserFirebaseImport("firebase/functions", "shared/firebase/runtime.ts"), false);
  assert.equal(browserFirebaseImport("firebase/app", "shared/firebase/nested/deep.ts"), true);
  assert.deepEqual(layerFor("shared/firebase/forms.ts"), {name: "service"});
  assert.equal(allowedExternalImport("shared/firebase/forms.ts",
    path.join(repoRoot, "functions/src/platform/generated/getPublicOrganizerFormCallablePayload.ts")), true);
  assert.equal(allowedExternalImport("shared/firebase/firebase.ts",
    path.join(repoRoot, "functions/src/platform/generated/getPublicOrganizerFormCallablePayload.ts")), false);
  assert.equal(browserFirebaseImport("firebase/functions", "features/organizers/model/ownerViewBackends.ts"), true);
  assert.equal(browserFirebaseImport("firebase", "features/account/controllers/useAccount.ts"), true);
  assert.equal(browserFirebaseImport("firebase/auth", "shared/auth/claimAccountLinking.test.ts"), false);
  assert.equal(browserFirebaseImport("firebase-admin/firestore", "server/repositories/organizerRepository.ts"), false);

  assert.equal(allowedExternalImport("features/eventRuntime/model/eventRuntimeMotion.ts",
    path.join(repoRoot, "assets/motion/event_success/pulse.json")), true);
  assert.equal(allowedExternalImport("features/eventRuntime/ui/EventRuntimePage.tsx",
    path.join(repoRoot, "assets/motion/event_success/pulse.json")), false);
  assert.deepEqual(layerFor("server/publicCatalog.ts"), {name: "server"});
  assert.deepEqual(layerFor("../app/page.tsx"), {name: "next-entry"});
  for (const layer of ["app", "feature", "shared", "content", "service", "story"]) {
    assert.match(violationFor("test.ts", {name: layer}, {name: "server"}), /must not import server/);
  }
  assert.equal(violationFor("../app/page.tsx", {name: "next-entry"}, {name: "server"}), null);
  assert.equal(violationFor("server/publicCatalog.ts", {name: "server"}, {name: "feature"}), null);
  assert.match(violationFor("server/publicCatalog.ts", {name: "server"}, {name: "generated"}), /build-time data/);
  assert.equal(allowedExternalImport("server/publicCatalog.ts",
    path.join(repoRoot, "website/scripts/next/organizerProjection.mjs")), false);
  assert.equal(allowedExternalImport("app/leak.ts",
    path.join(repoRoot, "website/scripts/next/organizerProjection.mjs")), false);
  assert.equal(allowedExternalImport("server/repositories/publicPageRepository.ts",
    path.join(repoRoot, "functions/src/platform/generated/organizerPublicPageDocument.ts")), true);
  assert.equal(allowedExternalImport("server/repositories/publicPageRepository.ts",
    path.join(repoRoot, "functions/src/surfaces/website/publicPages/pageModel.ts")), false);
  assert.equal(allowedExternalImport("features/hostBilling/model/contracts.ts",
    path.join(repoRoot, "functions/src/platform/generated/listOrganizerBillsCallableResponse.ts")), true);
  assert.equal(allowedExternalImport("features/hostBilling/model/hostBillingModel.ts",
    path.join(repoRoot, "functions/src/platform/generated/listOrganizerBillsCallableResponse.ts")), false);
  assert.equal(allowedExternalImport("server/repositories/organizerRepository.ts",
    path.join(repoRoot, "functions/src/platform/generated/organizerPublicPageDocument.ts")), false);
  const siteMap = path.join(repoRoot, "website/app/sitemap.xml/route");
  assert.equal(allowedExternalImport("server/routeContract.test.ts", siteMap), true);
  assert.equal(allowedExternalImport("server/publicRoute.ts", siteMap), false);
  const commandCatalog = path.join(repoRoot, "contracts/commands/catalog.json");
  assert.equal(allowedExternalImport("features/agents/model/agentsModel.test.ts", commandCatalog), true);
  assert.equal(allowedExternalImport("features/agents/model/agentsModel.ts", commandCatalog), false);
  assert.equal(allowedExternalImport("stories/fixtures/demoWorld.ts",
    path.join(repoRoot, "tool/demo/demo_seed/scenarios/host-marketing-india.json")), true);
  assert.equal(allowedExternalImport("stories/EventOffer.stories.tsx",
    path.join(repoRoot, "tool/demo/demo_seed/scenarios/host-marketing-india.json")), false);
  assert.deepEqual(layerFor("content/meta.json"), {name: "content"});
  assert.equal(
    violationFor(
      "content/home.ts",
      {name: "content"},
      {name: "feature", feature: "home"}
    ),
    "content modules must remain data-only and may only import other content modules"
  );
  assert.equal(
    violationFor("content/home.ts", {name: "content"}, {name: "content"}),
    null
  );
  assert.equal(
    violationFor(
      "features/home/ui/HomePage.tsx",
      {name: "feature", feature: "home"},
      {name: "content"}
    ),
    null
  );
  assert.equal(
    violationFor("shared/ui/Card.tsx", {name: "shared"}, {name: "content"}),
    "shared UI modules must not own or depend on route-specific marketing content"
  );
  for (const source of ["shared/site/PublicSiteChrome.tsx", "shared/site/PublicSiteChrome.test.tsx"]) {
    assert.equal(violationFor(source, {name: "shared"}, {name: "content"}, "content/site.ts"), null);
    for (const target of ["content/host.ts", "content/generated.ts", "content/legal.json", "content/marketingOrganization.ts"]) {
      assert.equal(violationFor(source, {name: "shared"}, {name: "content"}, target),
        "shared UI modules must not own or depend on route-specific marketing content");
    }
  }
  assert.equal(violationFor("shared/ui/Card.tsx", {name: "shared"}, {name: "content"}, "content/site.ts"),
    "shared UI modules must not own or depend on route-specific marketing content");
  assert.equal(
    contentAliasTarget("@content/markets"),
    path.join(websiteContentRoot, "markets")
  );
  assert.equal(contentAliasTarget("react"), null);
  assert.equal(
    contentSourceViolation(
      "content/site.ts",
      {name: "content"},
      'export const href = import.meta.env.VITE_CONSUMER_APP_URL;'
    ),
    "content modules must not read import.meta.env; feature adapters own environment values"
  );
  assert.equal(
    contentSourceViolation(
      "content/HomeCopy.tsx",
      {name: "content"},
      "export const copy = <span>Copy</span>;"
    ),
    "content modules must not own JSX; render content in feature or shared UI adapters"
  );
  assert.equal(
    contentSourceViolation(
      "content/metaContract.ts",
      {name: "content"},
      "export function validate() { return true; }"
    ),
    null
  );
  console.log("Website import boundary checker self-test passed.");
}
