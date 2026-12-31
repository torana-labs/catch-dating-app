#!/usr/bin/env node
// Saves smaller, modern copies of the website's pictures for the browser to
// choose from: every PNG and JPG in the folders website/src/shared/media/
// pictureSizes.ts names, as WebP at the widths it names. `npm run build:next`
// runs this first, so the copies always match the captures in the checkout,
// the verified ones the release imports included. Nothing here is committed:
// website/public/assets/sized/ is build output.
import crypto from "node:crypto";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {fileURLToPath} from "node:url";
import sharp from "sharp";
import {isSizedPicture, pictureWidths, sizedPictureFolders, sizedPicturePath} from "../../website/src/shared/media/pictureSizes.ts";

const defaultPublicRoot = fileURLToPath(new URL("../../website/public/", import.meta.url));
// smartSubsample keeps small colored text sharp: these are mostly screenshots.
const webp = {quality: 80, smartSubsample: true, effort: 4};
const recipe = JSON.stringify({webp, sharp: sharp.versions.webp, version: 1});
const digest = (value) => crypto.createHash("sha256").update(value).digest("hex");

/** Every picture that gets copies, as page paths, in a stable order. */
export function sizedPictures(publicRoot = defaultPublicRoot) {
  return sizedPictureFolders.flatMap((folder) => {
    const root = path.join(publicRoot, "assets", folder);
    if (!fs.existsSync(root)) return [];
    return fs.readdirSync(root, {recursive: true, encoding: "utf8"})
      .map((file) => `/assets/${folder}/${file.split(path.sep).join("/")}`).filter(isSizedPicture);
  }).sort();
}

/** Writes every copy that is missing or out of date, removes the rest, and records what the pages need to name them. */
export async function sizeWebsitePictures(publicRoot = defaultPublicRoot) {
  const recordPath = path.join(publicRoot, "assets/sized/sizes.json");
  const earlier = fs.existsSync(recordPath) ? JSON.parse(fs.readFileSync(recordPath, "utf8")).sources ?? {} : {};
  const file = (page) => path.join(publicRoot, page);
  const pictures = sizedPictures(publicRoot);
  const sources = {}, widths = {}, kept = new Set([recordPath]);
  let written = 0;
  const queue = [...pictures];
  const work = async () => {
    for (let page = queue.shift(); page; page = queue.shift()) {
      const bytes = fs.readFileSync(file(page));
      const {width} = await sharp(bytes).metadata();
      const source = digest(`${recipe}\n${digest(bytes)}`);
      const copies = pictureWidths(width).map((step) => ({step, target: file(sizedPicturePath(page, step))}));
      copies.forEach(({target}) => kept.add(target));
      if (earlier[page] !== source || copies.some(({target}) => !fs.existsSync(target))) {
        fs.mkdirSync(path.dirname(copies[0].target), {recursive: true});
        for (const {step, target} of copies) await sharp(bytes).resize({width: step}).webp(webp).toFile(target);
        written += copies.length;
      }
      sources[page] = source;
      if (!page.startsWith("/assets/app-screenshots/")) widths[page] = width;
    }
  };
  await Promise.all(Array.from({length: Math.min(os.availableParallelism(), 8)}, work));
  const sized = path.join(publicRoot, "assets/sized");
  fs.mkdirSync(sized, {recursive: true});
  for (const entry of fs.readdirSync(sized, {recursive: true, withFileTypes: true})) {
    const target = path.join(entry.parentPath, entry.name);
    if (entry.isFile() && !kept.has(target)) fs.rmSync(target);
  }
  const ordered = (record) => Object.fromEntries(Object.entries(record).sort(([a], [b]) => a.localeCompare(b, "en")));
  const record = {version: digest(JSON.stringify(ordered(sources))).slice(0, 12), widths: ordered(widths), sources: ordered(sources)};
  fs.writeFileSync(recordPath, `${JSON.stringify(record, null, 2)}\n`);
  return {pictures: pictures.length, copies: kept.size - 1, written, version: record.version};
}

if (process.argv[1] && fs.realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const {pictures, copies, written} = await sizeWebsitePictures();
  console.log(`Sized ${pictures} website pictures: ${copies} WebP copies, ${written} written now.`);
}
