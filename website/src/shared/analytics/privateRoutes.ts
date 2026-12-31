/** Pages opened from a private link. Analytics and error reports both stay off them. */
export function isPrivateEventUpdatePath(path: string): boolean {
  return path.startsWith("/demo/") ||
    path.startsWith("/event-update/") ||
    path.startsWith("/booking/") ||
    ["/itinerary/", "/ids/", "/hotel/", "/trip/", "/runsheet/", "/hampers/", "/family/"].some((root) => path.startsWith(root)) ||
    path === "/offer" || path === "/offer/" ||
    path === "/account" || path === "/account/" ||
    path === "/host/home" || path === "/host/home/" ||
    path === "/host/billing" || path === "/host/billing/" ||
    path === "/host/agents" || path === "/host/agents/" ||
    path === "/host/drafts" || path === "/host/drafts/" ||
    // The review page's address names a private draft.
    path === "/host/events/review" || path === "/host/events/review/" ||
    // The consent page's address names a pending agent connection.
    path === "/agents/connect" || path === "/agents/connect/" ||
    // A walkthrough booking's manage link names the booking and carries its token.
    path === "/start/walkthrough/manage" || path === "/start/walkthrough/manage/" ||
    // A membership renewal reminder's link names the membership (?m=).
    path === "/app/memberships" || path === "/app/memberships/" ||
    // A membership payment's return address names the checkout.
    path === "/membership/checkout" || path === "/membership/checkout/" ||
    // Someone who followed a personal link that did not open.
    path === "/link-unavailable" || path === "/link-unavailable/" ||
    // Listing requests carry names and contact details: no analytics or replay.
    path.startsWith("/listings/request");
}
