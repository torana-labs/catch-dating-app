/** Pages opened from a private link. Analytics and error reports both stay off them. */
export function isPrivateEventUpdatePath(path: string): boolean {
  return path.startsWith("/demo/") ||
    path.startsWith("/event-update/") ||
    path.startsWith("/booking/") ||
    ["/itinerary/", "/ids/", "/hotel/", "/trip/", "/runsheet/", "/hampers/", "/family/"].some((root) => path.startsWith(root)) ||
    path === "/offer" || path === "/offer/" ||
    path === "/account" || path === "/account/" ||
    path === "/host/billing" || path === "/host/billing/" ||
    path === "/host/agents" || path === "/host/agents/" ||
    // The consent page's address names a pending agent connection.
    path === "/agents/connect" || path === "/agents/connect/" ||
    // A walkthrough booking's manage link names the booking and carries its token.
    path === "/start/walkthrough/manage" || path === "/start/walkthrough/manage/" ||
    // Listing requests carry names and contact details: no analytics or replay.
    path.startsWith("/listings/request");
}
