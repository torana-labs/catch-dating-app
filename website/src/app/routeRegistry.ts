
export type MarketingRouteId =
  | "sales_demo"
  | "home"
  | "visitor_discovery"
  | "cities"
  | "host"
  | "host_home"
  | "host_billing"
  | "host_agents"
  | "host_drafts"
  | "event_review"
  | "agent_connect"
  | "walkthrough_manage"
  | "app_memberships"
  | "membership_checkout"
  | "link_unavailable"
  | "weddings"
  | "weddings_apply"
  | "weddings_guests"
  | "weddings_transport"
  | "weddings_on_the_day"
  | "weddings_privacy"
  | "weddings_sample"
  | "organizer_search"
  | "organizer_listing"
  | "event_detail"
  | "event_runtime"
  | "event_assistance"
  | "event_offer"
  | "account"
  | "event_booking"
  | "event_rehearsal"
  | "event_judging"
  | "event_screen"
  | "event_invite"
  | "household_rsvp"
  | "programme_itinerary"
  | "programme_ids"
  | "programme_hotel"
  | "programme_trip"
  | "programme_runsheet"
  | "programme_hampers"
  | "programme_family"
  | "public_form"
  | "claim"
  | "claim_lookup"
  | "listing_request"
  | "listing_policy"
  | "takedown_policy"
  | "privacy"
  | "terms"
  | "help"
  | "account_deletion"
  | "refunds"
  | "contact"
  | "not_found";

export interface MarketingRouteDefinition {
  id: MarketingRouteId;
  path: string;
}

export const marketingRouteDefinitions = [
  {id: "sales_demo", path: "/demo/:invitationId"},
  {id: "home", path: "/"},
  {id: "visitor_discovery", path: "/explore/"},
  {id: "cities", path: "/cities/"},
  {id: "host", path: "/host/"},
  {id: "host_home", path: "/host/home/"},
  {id: "host_billing", path: "/host/billing/"},
  {id: "host_agents", path: "/host/agents/"},
  {id: "host_drafts", path: "/host/drafts/"},
  {id: "event_review", path: "/host/events/review/"},
  {id: "agent_connect", path: "/agents/connect/"},
  {id: "walkthrough_manage", path: "/start/walkthrough/manage/"},
  {id: "app_memberships", path: "/app/memberships"},
  {id: "membership_checkout", path: "/membership/checkout"},
  {id: "link_unavailable", path: "/link-unavailable/"},
  {id: "weddings", path: "/weddings/"},
  {id: "weddings_apply", path: "/weddings/apply/"},
  {id: "weddings_guests", path: "/weddings/guests/"},
  {id: "weddings_transport", path: "/weddings/hotels-and-transport/"},
  {id: "weddings_on_the_day", path: "/weddings/on-the-day/"},
  {id: "weddings_privacy", path: "/weddings/privacy/"},
  {id: "weddings_sample", path: "/weddings/sample/"},

  {id: "organizer_search", path: "/organizers"},
  {id: "organizer_listing", path: "/organizers/*"},
  {id: "event_detail", path: "/events/:eventId"},
  {id: "event_runtime", path: "/join/:publicRuntimeId"},
  {id: "event_offer", path: "/offer"},
  {id: "account", path: "/account"},
  {id: "event_booking", path: "/booking/:eventId"},
  {id: "event_assistance", path: "/event-update/:linkId"},
  {id: "event_rehearsal", path: "/rehearse/:publicRehearsalId"},
  {id: "event_judging", path: "/judge/:eventId"},
  {id: "event_screen", path: "/screen/:eventId/:token"},
  {id: "event_invite", path: "/invite/:inviteToken"},
  {id: "household_rsvp", path: "/rsvp/:householdToken"},
  {id: "programme_itinerary", path: "/itinerary/:householdToken"},
  {id: "programme_ids", path: "/ids/:householdToken"},
  {id: "programme_hotel", path: "/hotel/:linkToken"},
  {id: "programme_trip", path: "/trip/:linkToken"},
  {id: "programme_runsheet", path: "/runsheet/:linkToken"},
  {id: "programme_hampers", path: "/hampers/:linkToken"},
  {id: "programme_family", path: "/family/:linkToken"},
  {id: "public_form", path: "/f/:publicFormId"},
  {id: "claim", path: "/claim"},
  {id: "claim_lookup", path: "/claim/:listing"},
  {id: "listing_request", path: "/listings/request/"},
  {id: "listing_policy", path: "/listings/policy/"},
  {id: "takedown_policy", path: "/listings/notice-and-takedown/"},
  {id: "privacy", path: "/privacy/*"},
  {id: "terms", path: "/terms/*"},
  {id: "help", path: "/help/*"},
  {id: "account_deletion", path: "/delete-account/*"},
  {id: "refunds", path: "/refunds/*"},
  {id: "contact", path: "/contact/*"},
  {id: "not_found", path: "*"},
] as const satisfies readonly MarketingRouteDefinition[];

export const marketingRoutePaths = marketingRouteDefinitions.reduce(
  (paths, route) => ({
    ...paths,
    [route.id]: route.path,
  }),
  {} as Record<MarketingRouteId, string>
);
