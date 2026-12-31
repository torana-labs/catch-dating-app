import {activityMeta, type ActivityMeta} from "@content/marketing";
import {eventDetailPath} from "../../events/model/eventDetailModel";
import type {HostListing, HostListingCatchEvent} from "./types";

export function activityForListing(
  listing: Pick<HostListing, "category" | "formats"> & Partial<Pick<HostListing, "catchEvents" | "externalEvents">>
): ActivityMeta {
  const text = [
    listing.category,
    ...listing.formats,
    ...(listing.catchEvents ?? []).map((event) => event.activityKind),
    ...(listing.externalEvents ?? []).map((event) => event.activityKind),
  ].join(" ").toLowerCase();
  if (text.includes("dinner") || text.includes("table")) return activityMeta.dinner;
  if (text.includes("mixer") || text.includes("singles")) return activityMeta.singlesMixer;
  if (text.includes("run")) return activityMeta.socialRun;
  if (text.includes("quiz") || text.includes("trivia")) return activityMeta.pubQuiz;
  if (text.includes("padel") || text.includes("pickle") || text.includes("tennis") || text.includes("racket")) {
    return activityMeta.racket;
  }
  return activityMeta.open;
}

export function activityForKind(kind: string): ActivityMeta {
  const normalized = kind.replace(/[^a-z0-9]+/gi, "").toLowerCase();
  if (normalized === "socialrun") return activityMeta.socialRun;
  if (normalized === "singlesmixer") return activityMeta.singlesMixer;
  if (normalized === "pubquiz") return activityMeta.pubQuiz;
  if (normalized === "running") return activityMeta.running;
  if (normalized === "dinner") return activityMeta.dinner;
  if (normalized === "racket" || normalized === "tennis" || normalized === "padel" || normalized === "pickleball") {
    return activityMeta.racket;
  }
  return activityMeta.open;
}

export function eventDeepLinkForListing(
  _listing: HostListing,
  event: HostListingCatchEvent
) {
  return eventDetailPath(event.id);
}
