import {brand} from "./brand.ts";

// Copy for /app/memberships, the page a prepaid membership renewal reminder
// opens when the app does not (#2717): on a laptop, or on a phone without the
// app. A member renews in the app's My memberships, so the page sends them
// there and offers the store badges.
export const appMembershipsCopy = {
  kicker: "Membership renewal",
  title: "Open the app on your phone to renew your membership.",
  lead: `Your memberships are in the ${brand.name} app.`,
} as const;

// Copy for /membership/checkout, the page a payment provider returns a member
// to. The provider can return someone who paid, stopped or failed, so it
// promises nothing; the app checks the payment when it opens.
export const membershipCheckoutCopy = {
  kicker: "Membership payment",
  title: `Go back to the ${brand.name} app to see your membership.`,
  lead: "If you paid, it can take a few minutes to show. You don’t need to pay again.",
} as const;
