import {catchOrganizerProfilePage, currentConsentVersion, organizerAdPage} from "../../../shared/analytics/catchMeasurement";
import {admitCatchOrganizerProfile, getMarketingConsent, marketingConsentChangedEvent, setOrganizerAdDestinations,
  trackOrganizerPageViewed} from "../../../shared/analytics/analytics";
import {openedEventInvite} from "../../../shared/eventInviteAttribution";
import {organizerPolicyForListing} from "./organizerPolicy";
import {isPublicApiEnabled} from "./selectors";
import type {HostListing, OrganizerPublicPageDocument} from "./types";

/** A page read model's tracking projection (#2063); null keeps every tag off. */
export type PageTracking = NonNullable<OrganizerPublicPageDocument["tracking"]> | null;

/** The public tracking projection for one organiser page or event page. */
export interface OrganizerTrackingSettings {
  organizerId: string;
  eventId: string | null;
  enabled: boolean;
  metaPixelId: string | null;
  googleMeasurementId: string | null;
  /** Whether Catch's own tags may cover this organiser profile (organiser page reads only). */
  profileTagsEligible?: boolean;
}

interface ProviderObserverDependencies {
  /** The tracking projection the server rendered with the page. */
  tracking?: PageTracking;
  readSettings?: (payload: {organizerId: string; eventId: string | null}) => Promise<OrganizerTrackingSettings>;
}

/** The page's own projection as settings; a page without one has no tags. */
function pageSettings(tracking: PageTracking) {
  return async (scope: {organizerId: string; eventId: string | null}): Promise<OrganizerTrackingSettings> => {
    if (!tracking) throw new Error("This page has no tracking projection.");
    return {...scope, ...tracking};
  };
}

const choice = () => {
  const consent = getMarketingConsent();
  if (consent?.version !== currentConsentVersion || consent.analytics !== true) return "none" as const;
  return consent.marketing === true ? "marketing" as const : "analytics" as const;
};

/**
 * Advertising tags on a public organiser page or event page (#2063, Option A),
 * from the public tracking projection the page read model carries (no read
 * of its own):
 *
 * - Catch's own tags cover the organiser profile only when the server
 *   classified it eligible (`profileTagsEligible`), under a current analytics
 *   or marketing choice (`admitCatchOrganizerProfile`). Organiser profiles
 *   are otherwise closed to Catch's tags.
 * - The organiser's own IDs go into the first-party transport's separate
 *   organiser set (`adTags.setOrganizer`) only under a current marketing
 *   choice and only when the projection published them (`enabled: true`):
 *   under publication policy v1 there is none, so nothing loads. A tab that
 *   opened an invitation never loads them.
 *
 * A fresh epoch fences every async response after navigation or a consent
 * change; leaving the page clears both, and the transport itself stops on any
 * ineligible route or while a private surface (the owner view) is open.
 */
export function observeOrganizerProviders(
  listing: HostListing,
  eventId: string | null = null,
  dependencies: ProviderObserverDependencies = {}
): () => void {
  const publicPath = window.location.pathname;
  const organizerRoute = !openedEventInvite() &&
    organizerAdPage(publicPath, window.location.search, window.location.hash) !== null;
  const profilePath = eventId === null ? catchOrganizerProfilePage(publicPath) : null;
  const listingPublic = isPublicApiEnabled(listing) && organizerPolicyForListing(listing).isPubliclyReadable;
  let epoch = 0;
  let stopped = false;
  const clear = () => {
    setOrganizerAdDestinations(null);
    if (profilePath) admitCatchOrganizerProfile(null);
  };
  const refresh = async () => {
    const generation = ++epoch;
    setOrganizerAdDestinations(null);
    const level = choice();
    if (stopped || !listingPublic || window.location.pathname !== publicPath || level === "none" ||
        (!profilePath && !(organizerRoute && level === "marketing"))) {
      if (profilePath) admitCatchOrganizerProfile(null);
      return;
    }
    try {
      const settings = await (dependencies.readSettings ?? pageSettings(dependencies.tracking ?? null))(
        {organizerId: listing.id, eventId});
      const now = choice();
      if (stopped || generation !== epoch || window.location.pathname !== publicPath || now === "none") return;
      if (settings.organizerId !== listing.id || settings.eventId !== eventId) return;
      if (profilePath) admitCatchOrganizerProfile(settings.profileTagsEligible === true ? profilePath : null);
      if (now !== "marketing" || !organizerRoute || settings.enabled !== true) return;
      setOrganizerAdDestinations({organizerId: settings.organizerId, eventId: settings.eventId,
        metaPixelId: settings.metaPixelId, googleMeasurementId: settings.googleMeasurementId});
      trackOrganizerPageViewed();
    } catch {
      // Provider settings are optional; a denied or missing owner is silent and keeps the profile closed.
      if (profilePath && generation === epoch) admitCatchOrganizerProfile(null);
    }
  };
  void refresh();
  window.addEventListener(marketingConsentChangedEvent, refresh);
  return () => {
    stopped = true;
    ++epoch;
    clear();
    window.removeEventListener(marketingConsentChangedEvent, refresh);
  };
}
