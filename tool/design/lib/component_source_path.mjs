import path from "node:path";
import {fileURLToPath} from "node:url";
import {contextPackageRoots, pagesPackageRoots} from "../../lib/catch_source_roots.mjs";

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../../..");

export function isComponentSourcePath(value) {
  if (typeof value !== "string" || value.includes("\\")) return false;
  if (value.split("/").some((part) => ["", ".", ".."].includes(part))) return false;
  if (/^(?:lib|packages\/catch_ui\/lib|packages\/platform\/lib|apps\/consumer\/lib|apps\/host\/lib)\/.+\.dart$/u.test(value)) {
    return true;
  }
  return value.endsWith(".dart") &&
    [...pagesPackageRoots(repoRoot), ...contextPackageRoots(repoRoot)].some((root) => value.startsWith(`${root}/`));
}
