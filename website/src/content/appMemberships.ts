import {brand} from "./brand.ts";

// Copy for /app/memberships, the page a prepaid membership renewal reminder
// opens when the app does not (#2717): on a laptop, or on a phone without the
// app. A member renews in the app's My memberships, so the page sends them
// there and offers the store badges.
export const appMembershipsCopy = {
  kicker: "Membership renewal",
  title: "Open the app on your phone to renew your membership.",
  lead: `Your memberships are in the ${brand.name} app. Don’t have it on your phone yet? Get it here.`,
} as const;
