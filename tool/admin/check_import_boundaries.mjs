import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";

const modulePath = fileURLToPath(import.meta.url);
const defaultRepoRoot = path.resolve(
  path.dirname(modulePath),
  "../.."
);
const allowedSourceExtensions = new Set([".ts", ".tsx"]);
/**
 * Admin reads and writes data only through callables. It must never reach
 * Firestore directly, with the browser SDK or the Admin SDK, so a page cannot
 * bypass the callables' role checks, audit logs and validation.
 */
const forbiddenFirestoreSdkPackages = [
  "firebase/firestore",
  "firebase/compat/firestore",
  "@firebase/firestore",
  "@firebase/firestore-compat",
  "firebase-admin",
];
const firestoreSdkReason =
  "Admin must not use the Firestore SDK (browser or Admin SDK); read and write through callables";
/**
 * Lists kept once in the repository and shown in Admin: which module reads
 * each. A change to one also rebuilds Admin (admin-website.yml).
 */
const sharedLists = new Map([
  ["features/marketing/model/marketingAppScreenshotLibrary.ts",
    "website/public/assets/app-screenshots/manifest.json"],
  ["features/system/model/featureStates.ts",
    "tool/firebase/feature_states.json"],
]);
const browserContractSchemaDirectories = [
  "callables",
  "callable_responses",
  "operations",
];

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

function relativeToAdminSource(adminSrcRoot, absolutePath) {
  return path.relative(adminSrcRoot, absolutePath).split(path.sep).join("/");
}

function isInside(parent, child) {
  const relativePath = path.relative(parent, child);
  return relativePath === "" ||
    (!relativePath.startsWith("..") && !path.isAbsolute(relativePath));
}

function layerFor(relativePath) {
  const parts = relativePath.split("/");
  if (parts[0] === "app") {
    return {name: "app"};
  }
  if (parts[0] === "features") {
    return {name: "feature", feature: parts[1] ?? ""};
  }
  if (parts[0] === "shared") {
    return {name: "shared"};
  }
  if (parts[0] === "generated") {
    return {name: "generated"};
  }
  return {name: "root"};
}

function importSpecifiers(source) {
  const staticImports =
    /\bimport\s+(?:type\s+)?(?:[\s\S]*?\s+from\s+)?["']([^"']+)["']/g;
  const reExports =
    /\bexport\s+(?:type\s+)?(?:\*(?:\s+as\s+\w+)?|\{[\s\S]*?\})\s*from\s+["']([^"']+)["']/g;
  const dynamicImports = /\bimport\(\s*["']([^"']+)["']\s*\)/g;
  const requires = /\brequire\(\s*["']([^"']+)["']\s*\)/g;
  const specifiers = [];
  for (const pattern of [staticImports, reExports, dynamicImports, requires]) {
    for (const match of source.matchAll(pattern)) {
      specifiers.push(match[1]);
    }
  }
  return specifiers;
}

/** True for a Firestore SDK package or any of its subpaths. */
export function isFirestoreSdkSpecifier(specifier) {
  return forbiddenFirestoreSdkPackages.some((name) =>
    specifier === name || specifier.startsWith(`${name}/`));
}

function isFeatureApiModule(sourceRelativePath) {
  const parts = sourceRelativePath.split("/");
  return parts[0] === "features" && Boolean(parts[1]) && parts[2] === "api";
}

function isCanonicalBrowserContractSchema(repoRoot, targetAbsolutePath) {
  if (!targetAbsolutePath.endsWith(".schema.json")) return false;

  let realRepoRoot;
  try {
    realRepoRoot = fs.realpathSync(repoRoot);
  } catch {
    return false;
  }

  return browserContractSchemaDirectories.some((directory) => {
    const contractRoot = path.join(repoRoot, "contracts", directory);
    if (path.dirname(targetAbsolutePath) !== contractRoot) return false;

    try {
      const realContractRoot = fs.realpathSync(contractRoot);
      const expectedRealContractRoot = path.join(
        realRepoRoot,
        "contracts",
        directory
      );
      return realContractRoot === expectedRealContractRoot &&
        fs.lstatSync(targetAbsolutePath).isFile() &&
        path.dirname(fs.realpathSync(targetAbsolutePath)) === realContractRoot;
    } catch {
      return false;
    }
  });
}

function allowedExternalImport(repoRoot, sourceRelativePath, targetAbsolutePath) {
  if (sourceRelativePath.startsWith("shared/contracts/")) {
    return isInside(
      path.join(repoRoot, "functions/src/platform/generated"),
      targetAbsolutePath
    );
  }
  const list = sharedLists.get(sourceRelativePath);
  if (list && targetAbsolutePath === path.join(repoRoot, list)) return true;
  return isFeatureApiModule(sourceRelativePath) &&
    isCanonicalBrowserContractSchema(repoRoot, targetAbsolutePath);
}

function violationFor(sourceLayer, targetLayer) {
  if (sourceLayer.name === "shared") {
    if (targetLayer.name === "app" || targetLayer.name === "feature") {
      return "shared modules must not import app or feature modules";
    }
    return null;
  }

  if (sourceLayer.name === "feature") {
    if (targetLayer.name === "app" || targetLayer.name === "root") {
      return "feature modules must not import app-shell or root modules";
    }
    if (
      targetLayer.name === "feature" &&
      targetLayer.feature !== sourceLayer.feature
    ) {
      return `feature '${sourceLayer.feature}' must not import feature '${targetLayer.feature}'`;
    }
    return null;
  }

  if (sourceLayer.name === "app") {
    if (targetLayer.name === "root") {
      return "app-shell modules must not import root entry modules";
    }
    return null;
  }

  return null;
}

/**
 * A web-ui import that reaches past the package's public entry points. A
 * subpath the package declares in its exports (such as @catch/web-ui/phone)
 * is an entry point, as the website's boundary check also allows.
 */
function webUiDeepImport(specifier, exportsMap) {
  if (!specifier.startsWith("@catch/web-ui/")) return false;
  return !Object.hasOwn(exportsMap, `./${specifier.slice("@catch/web-ui/".length)}`);
}

function webUiPackageExports(repoRoot) {
  const manifest = path.join(repoRoot, "packages/web-ui/package.json");
  if (!fs.existsSync(manifest)) return {};
  return JSON.parse(fs.readFileSync(manifest, "utf8")).exports ?? {};
}

/**
 * Storybook bundles Admin components too, so the Firestore SDK ban covers its
 * configuration as well as admin/src.
 */
function scanStorybookFirestoreImports(repoRoot) {
  const storybookRoot = path.join(repoRoot, "admin/.storybook");
  if (!fs.existsSync(storybookRoot)) return [];
  const violations = [];
  for (const file of walkSourceFiles(storybookRoot)) {
    const source = fs.readFileSync(file, "utf8");
    for (const specifier of importSpecifiers(source)) {
      if (isFirestoreSdkSpecifier(specifier)) {
        violations.push({
          source: path.relative(path.join(repoRoot, "admin"), file).split(path.sep).join("/"),
          specifier,
          reason: firestoreSdkReason,
        });
      }
    }
  }
  return violations;
}

export function scanAdminImportBoundaries(repoRoot = defaultRepoRoot) {
  const adminSrcRoot = path.join(repoRoot, "admin/src");
  const violations = scanStorybookFirestoreImports(repoRoot);
  const webUiExports = webUiPackageExports(repoRoot);
  for (const file of walkSourceFiles(adminSrcRoot)) {
    const sourceRelativePath = relativeToAdminSource(adminSrcRoot, file);
    const sourceLayer = layerFor(sourceRelativePath);
    const source = fs.readFileSync(file, "utf8");

    for (const specifier of importSpecifiers(source)) {
      if (isFirestoreSdkSpecifier(specifier)) {
        violations.push({source: sourceRelativePath, specifier, reason: firestoreSdkReason});
        continue;
      }
      if (webUiDeepImport(specifier, webUiExports)) {
        violations.push({
          source: sourceRelativePath,
          specifier,
          reason: "shared web UI must be imported from @catch/web-ui or a subpath it exports, without deep imports",
        });
        continue;
      }
      if (!specifier.startsWith(".")) {
        continue;
      }

      const targetAbsolutePath = path.resolve(path.dirname(file), specifier);
      if (!isInside(adminSrcRoot, targetAbsolutePath)) {
        if (!allowedExternalImport(repoRoot, sourceRelativePath, targetAbsolutePath)) {
          violations.push({
            source: sourceRelativePath,
            specifier,
            reason: "relative import leaves admin/src without an explicit allowlist",
          });
        }
        continue;
      }

      const targetLayer = layerFor(
        relativeToAdminSource(adminSrcRoot, targetAbsolutePath)
      );
      const reason = violationFor(sourceLayer, targetLayer);
      if (reason !== null) {
        violations.push({source: sourceRelativePath, specifier, reason});
      }
    }
  }
  return violations;
}

if (process.argv[1] && path.resolve(process.argv[1]) === modulePath) {
  const violations = scanAdminImportBoundaries();
  if (violations.length > 0) {
    console.error("Admin import boundary violations:");
    for (const violation of violations) {
      console.error(
        `- ${violation.source} imports ${violation.specifier}: ${violation.reason}`
      );
    }
    process.exitCode = 1;
  } else {
    console.log("Admin import boundaries passed.");
  }
}
