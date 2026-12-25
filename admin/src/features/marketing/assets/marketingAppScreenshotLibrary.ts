import screenshotManifest from "../../../../../website/public/assets/app-screenshots/manifest.json";
import type {MarketingAppFeatureMedia} from "../../../shared/types/adminTypes";

const captures = screenshotManifest.captures.map((capture) => ({
  id: capture.id,
  audience: capture.audience,
  surface: capture.surface,
  status: "active",
  assetState: "website_synced" as const,
  device: capture.device,
  fixtureKey: "",
  captureId: capture.id,
  routeIds: [],
  sourcePath: `artifacts/marketing/app-screenshots/${capture.id}.png`,
  websitePath: `website/public${capture.webPath}`,
  placeholderPath: "",
  webPath: capture.webPath,
  alt: capture.alt,
  caption: capture.caption,
  walkthroughStep: capture.walkthroughStep,
}));

const count = (audience: string) => captures.filter((capture) => capture.audience === audience).length;

/** The app screenshots the website publishes, which Admin is built with. */
export const appScreenshotLibrary: MarketingAppFeatureMedia = {
  schemaVersion: 1,
  status: "ready",
  generatedAt: screenshotManifest.updated,
  sourceDocs: {
    pipelineDoc: "docs/marketing_app_media_pipeline.md",
    captureManifest: "tool/marketing/capture_manifest.json",
    designContext: "tool/marketing/app_screenshots_design_context.json",
    websiteManifest: "website/public/assets/app-screenshots/manifest.json",
  },
  summary: {
    totalCaptures: captures.length,
    activeCaptures: captures.length,
    memberCaptures: count("guest"),
    hostCaptures: count("host"),
    pendingCaptures: 0,
    pausedCaptures: 0,
  },
  commands: {
    listCaptures: "node tool/marketing/export_app_screenshots.mjs --list",
    updateScreenshots: "node tool/marketing/export_app_screenshots.mjs --update",
    checkScreenshots: "node tool/marketing/export_app_screenshots.mjs --check",
    updateDesignContext: "node tool/marketing/export_app_screenshots.mjs --update-design-json",
    checkDesignContext: "node tool/marketing/export_app_screenshots.mjs --check-design-json",
    syncWebsiteMedia: "node tool/marketing/sync_website_media.mjs --update",
    checkWebsiteMedia: "node tool/marketing/sync_website_media.mjs --check",
  },
  captures,
};
