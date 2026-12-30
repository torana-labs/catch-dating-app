import assert from "node:assert/strict";
import test from "node:test";
import {
  PHOTO_MODERATION_RETRY_WINDOW_MS,
  shouldRetryPhotoModeration,
} from "./moderatePhotoRetry";

test("a failed photo screen retries for an hour, then gives up", () => {
  const now = Date.parse("2026-12-17T12:00:00.000Z");
  const at = (ms: number) => new Date(ms).toISOString();
  assert.equal(shouldRetryPhotoModeration(at(now - 60_000), now), true);
  assert.equal(shouldRetryPhotoModeration(
    at(now - PHOTO_MODERATION_RETRY_WINDOW_MS), now), true);
  assert.equal(shouldRetryPhotoModeration(
    at(now - PHOTO_MODERATION_RETRY_WINDOW_MS - 1), now), false);
  assert.equal(shouldRetryPhotoModeration(undefined, now), true);
});
