import {brand} from "./brand.ts";

export const marketingConsentPreferencesCopy = {
  /**
   * The banner's one line. It says what the optional cookies are for, and only
   * what the statement under Details already says: they measure the site and
   * the ads that bring people to it. They do not choose what anyone sees on
   * the site, so the line never says so.
   */
  summary: "Allow cookies so we can see what’s working on this site and which of our ads bring people here.",
  /** The line on a phone, where the banner is one line and one row of choices. */
  shortSummary: "Allow cookies to measure this site and our ads?",
  details: "Details",
  body: `Choose essential only, site analytics, or analytics and marketing measurement for ${brand.name}. Site analytics lets Google Analytics and Microsoft Clarity record the pages you visit, what you click, how far you scroll and your booking steps, using a random identifier and cookies (Google's last up to 30 days, Clarity's up to a year). Clarity also replays how pages are used, with anything typed into forms hidden. Marketing measurement also lets Google Ads and Meta tags record the ad that brought you, the pages and booking steps you reach, and accepted bookings and organizer enquiries, and keeps campaign and ad-click details for up to 30 days (Meta's own cookies can last up to 90 days). These tags never receive application answers. Organizer pages may run the organizer's own Meta and Google tags if you accept marketing cookies. Separately, bookings, sign-ups and host setups can be shared with Google and Meta in hashed form whatever you choose here; our privacy policy explains this and how to opt out. You can change or withdraw your choice at any time.`,
  /** The one filled button: the "accepted" choice. */
  allowMarketing: "Allow analytics and marketing",
  /** The same button on a phone, beside Reject and Customize. */
  allowMarketingShort: "Allow",
  /** One tap, same size as Allow: the "essential" choice. */
  reject: "Reject",
  customize: "Customize",
  customizeTitle: "Choose cookies",
  essential: "Essential cookies keep the site working and remember this choice. They are always on.",
  analyticsLabel: "Site analytics",
  analyticsDescription: "Google Analytics and Microsoft Clarity record the pages you visit, what you click and your booking steps.",
  marketingLabel: "Marketing measurement",
  marketingDescription: "Google Ads and Meta record the ad that brought you and the bookings and inquiries that follow. Includes site analytics.",
  save: "Save choices",
  back: "Back",
  /** The choice in force, shown when "Privacy choices" reopens the banner. */
  current: {
    essential: "Your choice now: essential cookies only.",
    analytics: "Your choice now: site analytics.",
    accepted: "Your choice now: analytics and marketing.",
  },
  preferences: "Privacy choices",
} as const;
