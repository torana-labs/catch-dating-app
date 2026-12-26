import {expect, it} from "vitest";
import type {MarketingAppScreenshotCapture} from "../../../shared/types/adminTypes";
import {appScreenshotPreviewUrl} from "./marketingAppScreenshotAssets";

const capture = (patch: Partial<MarketingAppScreenshotCapture>) =>
  ({captureId: null, placeholderPath: "", websitePath: "", ...patch}) as MarketingAppScreenshotCapture;

it("finds the published screenshot a capture names", () => {
  const url = appScreenshotPreviewUrl(capture({websitePath: "website/public/assets/app-screenshots/host-team.png"}));
  expect(url).toContain("host-team");
});

it("falls back to the placeholder, and to nothing when neither file exists", () => {
  expect(appScreenshotPreviewUrl(capture({
    websitePath: "website/public/assets/app-screenshots/not-made-yet.png",
    placeholderPath: "website/public/assets/app-screenshots/host-team.png",
  }))).toContain("host-team");
  expect(appScreenshotPreviewUrl(capture({}))).toBeNull();
});
