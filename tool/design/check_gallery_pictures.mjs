#!/usr/bin/env node
// Every kept gallery picture under test/goldens/baseline/widgetbook still has
// its gallery page. The pictures are compared on a Mac before a release, so a
// page that goes without its pictures is found there, weeks later. This reads
// the annotations, so it needs no Flutter and no Mac.
//
//   node tool/design/check_gallery_pictures.mjs --check
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {repoRoot} from "../lib/repo_paths.mjs";
import {readWidgetbookUseCases} from "./lib/widgetbook_use_cases.mjs";

export const PICTURES = "test/goldens/baseline/widgetbook";
const GALLERY_TEST = "widgetbook/test/primitive_goldens_test.dart";

/** The gallery's name for a page: its folders, its piece and its own name. */
export function pageId({path: folders, component, name, sourcePath}) {
  if (/^_?[a-z]\w*$/u.test(folders ?? "")) throw new Error(`${sourcePath}: ${name} names its folder with ${folders}, which is no text constant of that file.`);
  return [(folders ?? "").replace(/[[\]]/gu, ""), component, name].filter(Boolean).join("/");
}

/** The pages whose pictures keep a short name, as the gallery's own test lists them. */
export function shortNames(source) {
  const map = source.match(/const _referenceCases = <String, String>\{([\s\S]*?)\n\};/u)?.[1];
  if (!map) throw new Error(`${GALLERY_TEST} no longer lists _referenceCases.`);
  return new Map([...map.matchAll(/'([^']+)':\s*'([^']+)'/gu)].map(m => [m[1], m[2]]));
}

/** The start of a page's picture files: `_corpusStem` in the gallery's test. */
export function pictureStem(id, short = new Map()) {
  if (short.has(id)) return short.get(id);
  let hash = 0x811c9dc5;
  for (let i = 0; i < id.length; i++) hash = Math.imul(hash ^ id.charCodeAt(i), 0x01000193) >>> 0;
  const slug = id.toLowerCase().replace(/[^a-z0-9]+/gu, "_").replace(/^_+|_+$/gu, "");
  return `corpus/${slug.slice(-96)}_${hash.toString(16).padStart(8, "0")}`;
}

/** The pictures whose page is gone. */
export function leftoverPictures(pictures, useCases, short) {
  const stems = new Set(useCases.map(useCase => pictureStem(pageId(useCase), short)));
  return pictures.filter(file => !stems.has(file.replace(/(?:@2\.0)?(?:\.page-\d+)?\.(?:light|dark)\.png$/u, ""))).sort();
}

function main() {
  const root = path.join(repoRoot, PICTURES);
  const pictures = fs.readdirSync(root, {recursive: true}).map(file => file.split(path.sep).join("/")).filter(file => file.endsWith(".png"));
  const short = shortNames(fs.readFileSync(path.join(repoRoot, GALLERY_TEST), "utf8"));
  const left = leftoverPictures(pictures, readWidgetbookUseCases(), short);
  if (left.length) {
    console.error(`${left.length} kept picture(s) of a gallery page that is gone or has another name. Take them out:`);
    console.error(`  git rm ${left.map(file => `'${PICTURES}/${file}'`).join(" \\\n    ")}`);
    console.error("A page that only got another name keeps its pictures under the new one; the gallery's test on a Mac draws those.");
    return 1;
  }
  console.log(`All ${pictures.length} kept gallery pictures have their page.`);
  return 0;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) process.exitCode = main();
