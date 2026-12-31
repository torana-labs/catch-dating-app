/**
 * The pages a private link or a sign-in opens. Their addresses can carry a
 * credential, so the server learns only which page an address belongs to: the
 * proxy turns the address into one of these names, and
 * `app/private-page/[family]` answers with a page built before any visitor asked.
 */

/** Pages whose link follows the first part of the address: everything below it is theirs. */
const linkPages = {
  join: "event_runtime",
  booking: "event_booking",
  judge: "event_judging",
  screen: "event_screen",
  "event-update": "event_assistance",
  rehearse: "event_rehearsal",
  invite: "event_invite",
  rsvp: "household_rsvp",
  f: "public_form",
  demo: "sales_demo",
  itinerary: "programme_itinerary",
  ids: "programme_ids",
  hotel: "programme_hotel",
  trip: "programme_trip",
  runsheet: "programme_runsheet",
  hampers: "programme_hampers",
  family: "programme_family",
} as const;

/** Pages at one address. Anything else beside or below it is a public address. */
const fixedPages = {
  "/offer": "event_offer",
  "/account": "account",
  "/host/home": "host_home",
  "/host/billing": "host_billing",
  "/host/agents": "host_agents",
  "/host/drafts": "host_drafts",
  "/host/events/review": "event_review",
  "/agents/connect": "agent_connect",
  "/start/walkthrough/manage": "walkthrough_manage",
} as const;

export type PrivatePageId = typeof linkPages[keyof typeof linkPages] | typeof fixedPages[keyof typeof fixedPages];

export const privatePageIds: readonly PrivatePageId[] = [...Object.values(linkPages), ...Object.values(fixedPages)];

/** The page an address opens, or null for a public address. The rest of the address never leaves this function. */
export function privatePageForPath(pathname: string): PrivatePageId | null {
  const fixed = pathname.replace(/\/$/u, "");
  if (Object.hasOwn(fixedPages, fixed)) return fixedPages[fixed as keyof typeof fixedPages];
  const first = pathname.split("/")[1];
  return Object.hasOwn(linkPages, first) ? linkPages[first as keyof typeof linkPages] : null;
}

/** The page's name in titles and analytics. The wedding links share one: none says what its link opens. */
export type PrivatePageKey = Exclude<PrivatePageId, `programme_${string}`> | "programme_link";

export function privatePageKey(page: PrivatePageId): PrivatePageKey {
  switch (page) {
    case "programme_itinerary":
    case "programme_ids":
    case "programme_hotel":
    case "programme_trip":
    case "programme_runsheet":
    case "programme_hampers":
    case "programme_family":
      return "programme_link";
    default:
      return page;
  }
}

/** What a host the site does not own gets, whatever its path: only an organizer's own form domain may open a form there. */
export const customDomainPage = "custom_domain";
export type PrivatePageFamily = PrivatePageId | typeof customDomainPage;

const servedRoot = "/private-page";

/** Where the proxy sends a private address. It holds the page's name and nothing from the address. */
export function privatePageRewrite(family: PrivatePageFamily): string {
  return `${servedRoot}/${family}`;
}

/** Whether a request is already for a prebuilt private page. */
export function isPrivatePageRewrite(pathname: string): boolean {
  return pathname === servedRoot || pathname.startsWith(`${servedRoot}/`);
}
