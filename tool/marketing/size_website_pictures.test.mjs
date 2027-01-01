import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import sharp from "sharp";
import {isSizedPicture, pictureSrcSet, pictureWidths, sizedPicturePath} from "../../website/src/shared/media/pictureSizes.ts";
import {sizeWebsitePictures, sizedPictures} from "./size_website_pictures.mjs";

async function publicFolder(t) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "sized-pictures-"));
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  for (const folder of ["app-screenshots", "marketing", "icons"]) fs.mkdirSync(path.join(root, "assets", folder), {recursive: true});
  const paint = (width, height, background) => sharp({create: {width, height, channels: 3, background}});
  await paint(804, 1748, "#ff5a4f").png().toFile(path.join(root, "assets/app-screenshots/guest-phone.png"));
  await paint(500, 300, "#1f6f5c").jpeg().toFile(path.join(root, "assets/marketing/table.jpg"));
  await paint(64, 64, "#000000").png().toFile(path.join(root, "assets/icons/icon.png"));
  return root;
}

test("a picture is offered at each step below its width, then at its own", () => {
  assert.deepEqual(pictureWidths(804), [320, 480, 680, 804]);
  assert.deepEqual(pictureWidths(300), [300]);
  // No copy a hair smaller than the picture itself, and none wider than twice the page.
  assert.deepEqual(pictureWidths(1448), [320, 480, 680, 960, 1448]);
  assert.equal(pictureWidths(2880).at(-1), 2400);
});

test("only the site's own pictures have copies", () => {
  assert(isSizedPicture("/assets/marketing/table.jpg"));
  for (const src of ["/assets/icons/icon.png", "/assets/app-screenshots/manifest.json", "https://photos.example/a.jpg"]) assert(!isSizedPicture(src), src);
  const pictures = {version: "abc", widths: {"/assets/marketing/table.jpg": 500}};
  assert.equal(pictureSrcSet(pictures, "/assets/marketing/table.jpg"),
    "/assets/sized/marketing/table.jpg.320.webp?v=abc 320w, /assets/sized/marketing/table.jpg.500.webp?v=abc 500w");
  // Without copies, or without a known width, the page loads the picture itself.
  assert.equal(pictureSrcSet(undefined, "/assets/marketing/table.jpg"), undefined);
  assert.equal(pictureSrcSet(pictures, "/assets/marketing/other.jpg"), undefined);
});

test("every address a page can name is a WebP of that width", async (t) => {
  const root = await publicFolder(t);
  const {copies} = await sizeWebsitePictures(root);
  const record = JSON.parse(fs.readFileSync(path.join(root, "assets/sized/sizes.json"), "utf8"));
  assert.deepEqual(record.widths, {"/assets/marketing/table.jpg": 500});
  let named = 0;
  for (const src of sizedPictures(root)) {
    const width = record.widths[src] ?? 804;
    for (const step of pictureWidths(width)) {
      const copy = await sharp(path.join(root, sizedPicturePath(src, step))).metadata();
      assert.deepEqual([copy.format, copy.width], ["webp", step], `${src} ${step}`);
      named += 1;
    }
  }
  assert.equal(named, copies);
});

test("a second run writes only what changed and removes what is gone", async (t) => {
  const root = await publicFolder(t);
  const first = await sizeWebsitePictures(root);
  assert.deepEqual(await sizeWebsitePictures(root), {...first, written: 0});
  await sharp({create: {width: 500, height: 300, channels: 3, background: "#ffffff"}}).jpeg().toFile(path.join(root, "assets/marketing/table.jpg"));
  const changed = await sizeWebsitePictures(root);
  assert.equal(changed.written, 2);
  assert.notEqual(changed.version, first.version);
  fs.rmSync(path.join(root, "assets/app-screenshots/guest-phone.png"));
  await sizeWebsitePictures(root);
  assert.equal(fs.existsSync(path.join(root, "assets/sized/app-screenshots/guest-phone.png.320.webp")), false);
});
