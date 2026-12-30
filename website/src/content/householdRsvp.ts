import {brand} from "./brand.ts";

/** What a guest can tell the caterer, in the order it is offered. The family's page counts the same choices. */
export const foodNeedLabels = {
  vegetarian: "Vegetarian", jain: "Jain", vegan: "Vegan", halal: "Halal",
  glutenFree: "Gluten-free", nutAllergy: "Nut allergy",
} as const;

export const householdRsvpCopy = {
  brand: `${brand.name} home`, kicker: "You're invited",
  loadingTitle: "Getting your invitation",
  loading: "Loading your household's invitation…",
  unavailableTitle: "This invitation link is unavailable",
  unavailableBody: "Open the latest link from your message. It may have expired or been replaced.",
  networkTitle: "We couldn't load your invitation",
  networkBody: "Check your connection and try again.",
  refresh: "Refresh", refreshing: "Refreshing…",
  attending: "Coming", maybe: "Maybe", declined: "Can't make it",
  partySize: "Seats needed", partySizePlaceholder: "1",
  note: "Anything we should know? (optional)",
  notePlaceholder: "Access needs, other allergies…",
  foodHeading: "Food needs",
  foodNote: "Optional",
  foodBody: "Tap anything the caterer should know. Leave it blank if you eat everything.",
  foodFor: (name: string) => `Food needs for ${name}`,
  consentLabel:
    "It's OK to message this household about schedule changes and event updates.",
  submit: "Send our reply", sending: "Sending your reply…",
  saved: "Your RSVP is saved. You can update it any time before the event.",
  uncertain:
    "We couldn't confirm your RSVP. Check your connection and try again.",
  itinerary: "Add to calendar",
  dressCodeLabel: "Wear:",
  travelHeading: "Getting there",
  travelNote: "Optional",
  // The RbProgRsvp board: the dates over the title, the greeting, who is
  // coming to each function, then the footer line.
  dates: "{first} to {last}",
  greeting: "Hi {household}! Say who’s coming to each function. You can change it any time before the event.",
  replyBy: "Please reply by {day}.",
  madeWith: `Made with ${brand.name}`,
  madeWithCredit: (credit: string) => `Made with ${brand.name} · ${credit}`,
  // Onward links: the household's weekend after a reply, and its ID page
  // when the programme collects IDs for the hotels.
  onwardHeading: "Next",
  itineraryLink: "See your weekend",
  itineraryLinkBody: "Your functions, journeys and where you're staying",
  idsLink: "Add IDs for the hotel",
  idsLinkBody: "Check-in takes a minute when they're in",
  travelBlockTitle: (name: string, kindLabel: string) =>
    `${name} · ${kindLabel}`,
  travelArrival: "Arrival",
  travelDeparture: "Departure",
  travelFlight: "Flight or train number",
  travelFlightPlaceholder: "e.g. AI 610 or 12951",
  travelFrom: "From (airport/station code)",
  travelFromPlaceholder: "e.g. BOM",
  travelTo: "To (airport/station code)",
  travelToPlaceholder: "e.g. JAI",
  travelWhen: "Lands at",
  travelWhenDeparture: "Departs at",
  travelHotel: "Staying at",
  travelHotelOther: "Somewhere else",
  travelHotelChoose: "Choose a hotel",
  travelDestinationLabel: "Where exactly? (optional)",
  travelDestinationPlaceholder: "Hotel name or address",
  travelPassengers: "Travelers",
  travelLuggage: "Bags",
  travelIncomplete:
    "Add a landing time and a hotel or destination so we can plan pickups.",
};
