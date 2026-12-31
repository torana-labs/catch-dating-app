import type {OrganizerPageEvent, OrganizerPageRecord} from "../../features/organizers/model/organizerPage";
import type {HostListing} from "../../features/organizers/model/types";
import {brand} from "@content/brand";
import policyListings from "./syntheticHostListings.json";

/**
 * The run club's page the `organizer-web-page` capture shows. It stands alone:
 * the page stories' fixtures read the generated organizer listings, which a
 * web capture can't (docs/marketing_app_media_pipeline.md). The club, its
 * people and its places are fictional.
 */
export const bioLinkReadAt = Date.parse("2026-10-30T09:00:00+05:30");

const run = {
  activityKind: "socialRun", timezone: "Asia/Kolkata", summary: "", endTime: null,
} as const;

const next: OrganizerPageEvent = {
  source: "catch", eventId: "lantern-sunday", path: "/events/lantern-sunday/",
  event: {...run, id: "lantern-sunday", role: "host", title: "Sunday Social Run", location: "Lantern Lane jetty, Bandra West",
    startTime: "2026-11-01T06:30:00+05:30", date: "2026-11-01", timeline: "upcoming", capacityLimit: 60, bookedCount: 41,
    checkedInCount: 0, waitlistedCount: 0, registrationAccess: "open", registrationMode: "free",
    publicRegistrationEnabled: true, priceLabel: "Free"},
  booking: {kind: "catch", path: "/events/lantern-sunday/", registrationAccess: "open", spotsLeft: 19},
};

const elsewhere: OrganizerPageEvent = {
  source: "external", eventId: "lantern-night", path: "/events/lantern-night/",
  event: {...run, id: "lantern-night", title: "Lantern Night: Sunset Edition", availability: "read_only_external",
    startTime: "2026-11-14T17:30:00+05:30", date: "2026-11-14", location: "Worli Sea Face", priceLabel: "₹799",
    sourceLabel: "Luma", sourceHref: "https://luma.com/lantern-night", externalLinkCount: 1, dedupeKey: "lantern-night"},
  booking: {kind: "external", url: "https://luma.com/lantern-night", label: "Luma"},
};

const policy = policyListings[0] as HostListing;

const page: Omit<OrganizerPageRecord, "capabilities"> = {
  organizerId: "lantern-lane-runners",
  path: "/organizers/lantern-lane-runners/",
  identity: {
    name: "Lantern Lane Runners", headline: "Sunday runs by the sea, then coffee.",
    description: "Around fifty runners most Sundays, in pace groups from 5:30 to 7:30 per km. Walkers are welcome on the 3K loop, and every run ends with coffee by the jetty.",
    category: "Run club", city: "Mumbai", citySlug: "mumbai", region: "Maharashtra", country: "India",
    logo: {mode: "monogram", text: "LL", status: "ready"}, formats: ["Social runs", "Lantern Night"],
    verified: true, indexing: "index, follow",
    photos: [{url: "/assets/events/social-run-music-hero-960.jpg", thumbnailUrl: null}],
  },
  links: [
    {id: "whatsapp", label: "Join the WhatsApp community", subtitle: "Plans and pace groups", url: "https://chat.whatsapp.com/lantern-lane",
      icon: null, pinned: false, showUntil: null},
    {id: "strava", label: "Strava club", subtitle: "Every run, logged", url: "https://www.strava.com/clubs/lantern-lane",
      icon: null, pinned: false, showUntil: null},
    {id: "shop", label: "Club tees and caps", subtitle: null, url: "https://shop.example.com/lantern-lane",
      icon: "shop", pinned: false, showUntil: null},
  ],
  notes: [],
  upcomingEvents: [next, elsewhere],
  pastMoments: [],
  reviewSummary: {readState: "enabled", rating: null, count: 0, verifiedCount: 0,
    distribution: {"1": 0, "2": 0, "3": 0, "4": 0, "5": 0}},
  latestReviews: [],
  followerCount: 2140,
  claim: {state: "verified", claimable: false, href: "/claim/lantern-lane-runners/", label: "Claimed"},
  profile: {listingVariant: "appCreatedOrganizer", facts: [], sources: [], host: {name: "Kabir Rao", role: "Founder", avatarUrl: null}},
  womenLed: false,
  tracking: null,
};

/** The listing the page routes and tracks with; its id matches the page's. */
export const bioLinkListing: HostListing = {
  ...policy, id: page.organizerId, listingVariant: "appCreatedOrganizer", name: page.identity.name,
  slug: "lantern-lane-runners", path: page.path, legacyPaths: [], city: "Mumbai", citySlug: "mumbai",
  headline: page.identity.headline, description: page.identity.description, facts: [], sources: [],
  sourceSummary: `Lantern Lane Runners runs its events on ${brand.name}.`,
};

export const bioLinkPage: OrganizerPageRecord = {...page, capabilities: policy.capabilities};
