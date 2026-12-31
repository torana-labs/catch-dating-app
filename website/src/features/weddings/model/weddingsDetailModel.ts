import {weddingsDetailOrder, weddingsDetailPages, type WeddingsDetailPageId} from "@content/weddingsPages";
import {weddingSamplePath, type WeddingSampleViewId} from "@content/weddingsSample";

/** The detail page an address opens, or null for the overview and everything else. */
export function weddingsDetailPageFor(path: string): WeddingsDetailPageId | null {
  return weddingsDetailOrder.find((id) => weddingsDetailPages[id].path === path) ?? null;
}

/** The sample wedding, opened at one view. */
export function sampleHref(view: WeddingSampleViewId): string {
  return `${weddingSamplePath}#${view}`;
}
