import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {contextPackageRoots, pagesPackageRoots} from "./catch_source_roots.mjs";

// Screens live in apps/<app>/lib/, and the pages both apps show in the pages
// package (packages/catch_pages/lib, from the context map). A check
// that reads screen code takes its roots from here, so a moved screen cannot
// fall outside it. App packages are read from disk: a new one is covered on
// arrival, and a fixture root without apps/ scans only lib/. Promoted packages that
// hold widgets stay in scope, so promoting one cannot quietly end its checks.
const appPackageSource = /^apps\/[^/]+\/lib\//u;
const promotedSourceRoots = ["packages/platform/lib"];
const defaultRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");

export function appPackageSourceRoots(root) {
  const apps = path.join(root, "apps");
  if (!fs.existsSync(apps)) return [];
  return fs.readdirSync(apps, {withFileTypes: true})
    .filter((entry) => entry.isDirectory() && fs.existsSync(path.join(apps, entry.name, "lib")))
    .map((entry) => `apps/${entry.name}/lib`)
    .sort();
}

/** The test folders (test/, integration_test/) of every app and package that exist on disk. */
export function nestedTestRoots(root) {
  return ["apps", "packages"].filter((group) => fs.existsSync(path.join(root, group)))
    .flatMap((group) => fs.readdirSync(path.join(root, group), {withFileTypes: true})
      .filter((entry) => entry.isDirectory())
      .flatMap((entry) => ["test", "integration_test"].map((folder) => `${group}/${entry.name}/${folder}`)))
    .filter((folder) => fs.existsSync(path.join(root, folder)))
    .sort();
}

// The root package's lib/ emptied when the pages moved into their package
// (#3094); a fixture repository may still hold one.
export function screenSourceRoots(root) {
  return [...["lib"].filter((source) => fs.existsSync(path.join(root, source))), ...pagesPackageRoots(root).filter((source) => fs.existsSync(path.join(root, source))),
    ...promotedSourceRoots.filter((source) => fs.existsSync(path.join(root, source))),
    ...contextPackageRoots(root).filter((source) => fs.existsSync(path.join(root, source))),
    ...appPackageSourceRoots(root)];
}

export function isAppPackageSource(relativePath) {
  return appPackageSource.test(relativePath);
}

export function isScreenSource(relativePath, root = defaultRoot) {
  return relativePath.startsWith("lib/") || isAppPackageSource(relativePath) ||
    [...pagesPackageRoots(root), ...promotedSourceRoots, ...contextPackageRoots(root)]
      .some((source) => relativePath.startsWith(`${source}/`));
}
