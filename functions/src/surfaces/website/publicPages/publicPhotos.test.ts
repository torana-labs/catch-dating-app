import assert from "node:assert/strict";
import test from "node:test";
import {publicLogoUrl, publicPhotos} from "./publicPhotos";

const photo = (name: string, extra = {}) => ({
  url: `https://media.example.test/${name}.jpg`, thumbnailUrl: null, ...extra});

test("photos keep the host's order and stop at the limit", () => {
  const photos = [photo("c", {position: 2}), photo("a", {position: 0}),
    photo("last"), photo("b", {position: 1})];
  const names = (limit: number) => publicPhotos(photos, limit)
    .map(({url}) => url.split("/").pop());
  assert.deepEqual(names(8), ["a.jpg", "b.jpg", "c.jpg", "last.jpg"]);
  assert.deepEqual(names(2), ["a.jpg", "b.jpg"]);
});

test("only approved https pictures reach a page", () => {
  for (const bad of [null, "https://media.example.test/a.jpg", [], {},
    photo("a", {url: "http://media.example.test/a.jpg"}),
    photo("a", {url: "https://user:secret@media.example.test/a.jpg"}),
    photo("a", {url: `https://media.example.test/${"a".repeat(2048)}`}),
    photo("a", {moderation: {status: "pending"}}),
    photo("a", {moderation: {status: "rejected"}}),
    photo("a", {moderation: {}})]) {
    assert.deepEqual(publicPhotos([bad], 8), []);
    assert.equal(publicLogoUrl(bad), null);
  }
  assert.deepEqual(publicPhotos({}, 8), []);
});

test("a picture with an unusable thumbnail falls back to itself", () => {
  const thumbnail = "https://media.example.test/a-small.jpg";
  assert.equal(publicLogoUrl(photo("a", {thumbnailUrl: thumbnail})), thumbnail);
  assert.equal(publicLogoUrl(photo("a", {thumbnailUrl: "http://x.test/a.jpg"})),
    "https://media.example.test/a.jpg");
});
