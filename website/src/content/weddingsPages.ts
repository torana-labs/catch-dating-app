// The four pages under /weddings/: guests and RSVPs, hotels and transport,
// on the day, and privacy and guest IDs. A page says only what runs today:
// each claim was checked against functions/src/domain/programmes and the
// screens that use it. Not running, so not here: live flight status, trains,
// vendor amounts, cars for departures, ticket reading.
import type {CatchIconName} from "@catch/web-ui";
import {brand} from "./brand.ts";
import type {WeddingSampleViewId} from "./weddingsSample.ts";

export interface WeddingsDetailPoint {icon: CatchIconName; title: string; body: string}

export interface WeddingsDetailChapter {
  id: string;
  kicker: string;
  title: string;
  body: string;
  points: readonly WeddingsDetailPoint[];
  /** The programme screen beside the words, by capture slot. */
  screen?: {slot: WeddingsDetailSlot; caption: string; address?: string};
  /** The matching part of the sample wedding. */
  sample?: {view: WeddingSampleViewId; label: string};
}

export type WeddingsDetailSlot = "wedding-guests" | "wedding-rsvp" | "wedding-itinerary" | "wedding-family" | "wedding-rooms" | "wedding-driver" |
  "wedding-hotel" | "wedding-departures" | "wedding-live" | "wedding-door" | "wedding-message" | "wedding-ids";

export type WeddingsDetailPageId = "guests" | "transport" | "onTheDay" | "privacy";

export interface WeddingsDetailPageCopy {
  path: string;
  /** The page's name in links and the breadcrumb. */
  name: string;
  /** Its line in the lists of pages. */
  summary: string;
  icon: CatchIconName;
  title: string;
  lead: string;
  sample: {view: WeddingSampleViewId; label: string};
  chapters: readonly WeddingsDetailChapter[];
}

export const weddingsPagesCopy = {
  overview: `${brand.name} for weddings`,
  overviewPath: "/weddings/",
  apply: "Apply for the pilot",
  applyHref: "/weddings/#apply",
  sampleKicker: "Try it",
  sampleTitle: "Walk through a sample wedding.",
  sampleBody: "See one Friday as the planner, a guest, a driver, the hotel desk and the family. Made-up people, and nothing is saved.",
  sampleAction: "Open the sample wedding",
  moreKicker: "Look closer",
  moreTitle: "Every part of the weekend.",
  setUpTitle: "Set this up for your wedding",
  setUpLead: "Apply with a real wedding. We set it up with you, and your team rehearses before the weekend.",
} as const;

export const weddingsDetailPages: Record<WeddingsDetailPageId, WeddingsDetailPageCopy> = {
  guests: {
    path: "/weddings/guests/",
    name: "Guests and RSVPs",
    summary: "The list, a reply for every function, and each family’s own weekend.",
    icon: "people",
    title: "One link per household. A reply for every function.",
    lead: "Bring the guest list you have. Each family says who is coming to what, on a page in your colors, with no app and no login.",
    sample: {view: "guest-reply", label: "Reply as a guest"},
    chapters: [
      {id: "list", kicker: "The list", title: "Start from the list you already have.",
        body: "Upload the family’s spreadsheet, choose people from your phone’s contacts, or paste names. You see what will change before anything is saved.",
        points: [
          {icon: "forms", title: "Excel or CSV", body: "Columns are matched for you, and you can change any of them."},
          {icon: "people", title: "Phone contacts", body: `Pick the people you want in ${brand.stores.hostAppName} on your phone, up to 100 at a time.`},
          {icon: "checklist", title: "What needs a look", body: "Duplicates, missing names, and hotels it doesn’t know, before they reach the list."},
        ],
        screen: {slot: "wedding-guests", caption: "Planner · the guest list", address: "/weddings/aditi-and-kabir/guests"}},
      {id: "replies", kicker: "Replies", title: "Each person, each function.",
        body: "Invite everyone to the reception and close family to the haldi. A household sees only what it is invited to, and answers for everyone at once.",
        points: [
          {icon: "check", title: "Coming, maybe or can’t make it", body: "With seats, and a note for anything you should know, such as access needs."},
          {icon: "celebrate", title: "Food needs for the caterer", body: "Vegetarian, Jain, vegan, halal, gluten-free and nut allergy."},
          {icon: "arrivals", title: "Flights and bags", body: "They add how they are arriving and leaving, and which hotel they are at."},
          {icon: "protected", title: "Messages only with a yes", body: "Each household says whether you may message it on WhatsApp."},
        ],
        screen: {slot: "wedding-rsvp", caption: "Guest · the reply link"},
        sample: {view: "guest-reply", label: "Reply as a guest"}},
      {id: "weekend", kicker: "Their weekend", title: "Then the same link becomes their plan.",
        body: "Their flights, their hotel, and the functions they said yes to, day by day, with the place and what to wear.",
        points: [
          {icon: "addToCalendar", title: "In their own calendar", body: "One tap adds every function the household is invited to, with its place and time."},
          {icon: "celebrate", title: "In your colors", body: "Choose one of five colors and add your credit line. They are on every page your guests, hotels and vendors open."},
        ],
        screen: {slot: "wedding-itinerary", caption: "Guest · their weekend"},
        sample: {view: "guest", label: "See a guest’s weekend"}},
      {id: "family", kicker: "The family", title: "Numbers for the family, whenever they ask.",
        body: "A view-only link with who is coming to what, food needs for the caterer, rooms given out, and how many households have still to reply. No names, phone numbers or room numbers.",
        points: [],
        screen: {slot: "wedding-family", caption: "The family · view only"},
        sample: {view: "family", label: "See it as the family"}},
    ],
  },
  transport: {
    path: "/weddings/hotels-and-transport/",
    name: "Hotels and transport",
    summary: "Arrivals, cars, drivers, rooms, hotel desks and the journey home.",
    icon: "route",
    title: "Who lands when, in which car, to which room.",
    lead: "Arrivals, cars and rooms sit on one plan, so the driver knows who to wait for and the hotel knows who is on the way.",
    sample: {view: "planner", label: "Follow Friday’s arrivals"},
    chapters: [
      {id: "arrivals", kicker: "Arrivals", title: "Plan the cars from the landing times.",
        body: "Landing times come from your guests’ replies and your team. When a time changes, change it once and the plan follows.",
        points: [
          {icon: "arrivals", title: "Every arrival, by day", body: "The busiest day is split into two-hour bands, so you can see how many cars you need and when."},
          {icon: "route", title: "Suggested cars", body: "Grouped by landing time and hotel. Your team decides what leaves."},
          {icon: "checklist", title: "Every car on record", body: "The plate, the vehicle, the vendor, who is in it and when it left."},
        ],
        sample: {view: "planner", label: "Follow Friday’s arrivals"}},
      {id: "drivers", kicker: "Drivers", title: "A trip link, not another phone call.",
        body: "Once a car is on its way, share its trip. The driver sees where to go, who is on board and how many bags, with directions. The link opens in a browser and lasts a day.",
        points: [{icon: "protected", title: "Names, not numbers", body: "A driver never sees a guest’s phone number."}],
        screen: {slot: "wedding-driver", caption: "Driver · one trip"},
        sample: {view: "driver", label: "See it as the driver"}},
      {id: "rooms", kicker: "Rooms", title: "Fill each hotel without giving a room away twice.",
        body: "Add the rooms you hold at each hotel, then place your guests. A room or a block that is full for those nights is refused, so nobody arrives to a taken room.",
        points: [{icon: "hotel", title: "Several hotels, one plan", body: "See what is held, what is given out and who still needs a room."}],
        screen: {slot: "wedding-rooms", caption: "Planner · rooms", address: "/weddings/aditi-and-kabir/rooms"}},
      {id: "desk", kicker: "Hotel desks", title: "The front desk sees the car before it arrives.",
        body: "Each hotel gets a link to its own guests: the rooming list, the cars on their way with who is in them, and the IDs you have accepted.",
        points: [
          {icon: "download", title: "The rooming list as a file", body: "Rooms, guests, dates and whether each ID is in. No ID numbers."},
          {icon: "protected", title: "Only its own guests", body: "One hotel never sees another hotel’s list."},
        ],
        screen: {slot: "wedding-hotel", caption: "Hotel desk · a web link", address: "/w/lakeview-haveli/rooming"},
        sample: {view: "hotel", label: "See it as the hotel desk"}},
      {id: "departures", kicker: "Departures", title: "The journey home, day by day.",
        body: "Departures are listed by day with the time each family should leave the hotel, three hours before their flight. Your team at the hotel desk sees the same list.",
        points: [],
        screen: {slot: "wedding-departures", caption: "Hotel lobby · departures"}},
      {id: "vendors", kicker: "Car vendors", title: "A run sheet for each car vendor.",
        body: "Share a view-only link with the functions, their times and places, and that vendor’s own trips. No guest names.",
        points: [{icon: "receipt", title: "Check their trips against yours", body: "Paste the trips on a vendor’s bill to find any that were never made, were billed twice or are missing."}],
        sample: {view: "vendor", label: "See the vendor’s run sheet"}},
    ],
  },
  onTheDay: {
    path: "/weddings/on-the-day/",
    name: "On the day",
    summary: "Your team’s jobs, the doors, the live board and the messages.",
    icon: "live",
    title: "Everyone knows their job. You see the whole weekend.",
    lead: "Greeters, dispatch, hotel desks and door staff each work from their own screen. What they do shows on your board.",
    sample: {view: "planner", label: "See the planner’s Friday"},
    chapters: [
      {id: "team", kicker: "Your team", title: "Give each person a job, by phone number.",
        body: `They sign in to ${brand.stores.hostAppName} with that number and see the screens for their job. Access ends the day after the wedding. An invitation lasts up to 14 days, and you can end it at any time.`,
        points: [
          {icon: "arrivals", title: "At the airport", body: "Greeters see who is landing. Dispatch sends the cars."},
          {icon: "hotel", title: "At the hotels", body: "Cars on the way, rooms and departures."},
          {icon: "checkIn", title: "At each function", body: "Door staff check guests in. Function leads see who is still to come."},
        ]},
      {id: "door", kicker: "The door", title: "Check-in that keeps working without signal.",
        body: "Open the list before you lose signal. Check-ins are kept on the phone and sent when it reconnects.",
        points: [
          {icon: "checkIn", title: "One list per function", body: "Party sizes, people who didn’t come and people who weren’t on the list."},
          {icon: "arrivals", title: "The same at the airport", body: "Greeters and dispatch can keep working offline too."},
        ],
        screen: {slot: "wedding-door", caption: "Door staff · the Sangeet"}},
      {id: "board", kicker: "The live board", title: "One board for the whole weekend.",
        body: "Arrivals, cars and check-ins in one place, with an alert when your team marks a journey as disrupted.",
        points: [],
        screen: {slot: "wedding-live", caption: "Planner · the live board", address: "/weddings/aditi-and-kabir/live"},
        sample: {view: "planner", label: "See the planner’s Friday"}},
      {id: "messages", kicker: "Messages", title: "Reminders that move when the schedule moves.",
        body: "Tie a WhatsApp message to a function, a flight or a date and approve it once. If the Sangeet moves, its reminder moves too. We connect the wedding’s own WhatsApp number with you during setup.",
        points: [
          {icon: "send", title: "Reply reminders", body: "They go only to households with someone still to answer."},
          {icon: "event", title: "Quiet at night", body: "Nothing goes between 9 pm and 8 am, except to say a car is ready."},
        ],
        screen: {slot: "wedding-message", caption: "Planner · a planned message"}},
      {id: "hampers", kicker: "Welcome hampers", title: "Room by room, with a photo.",
        body: "Porters open a link for their hotel, mark each hamper placed and add a photo. You open the same link to see what is left.",
        points: []},
      {id: "after", kicker: "Afterwards", title: "What happened, kept in one place.",
        body: "Who replied and who came, for each function, as a file you can open in a spreadsheet.",
        points: [{icon: "addPhoto", title: "A photo album for each function", body: "Your team adds photos during the weekend. The albums are private to your team."}]},
    ],
  },
  privacy: {
    path: "/weddings/privacy/",
    name: "Privacy and guest IDs",
    summary: "IDs deleted three days after checkout, and who sees what until then.",
    icon: "protected",
    title: "IDs are deleted three days after checkout.",
    lead: "Hotels in India record an ID for every adult guest. Here is who can open them, when they go, and what everyone else at the wedding can see.",
    sample: {view: "guest-ids", label: "See how a guest sends an ID"},
    chapters: [
      {id: "ids", kicker: "Guest IDs", title: "Sent on a private link, checked by your team.",
        body: "Each household adds its IDs from its own link. Your team accepts each one or asks for a clearer photo, and only accepted IDs reach the hotel.",
        points: [
          {icon: "protected", title: "A masked Aadhaar is fine", body: "Aadhaar, passport, driving license or voter ID. We never ask a guest to type the number."},
          {icon: "people", title: "Who on your team", body: "You, your coordinators and the people handling guest replies. Nobody else on the team can open them."},
          {icon: "hotel", title: "Which hotel", body: "Only the one the guest is staying at. Each time its link is opened, we record it, and you can see when."},
        ],
        screen: {slot: "wedding-ids", caption: "Guest · IDs for the hotel"},
        sample: {view: "guest-ids", label: "See how a guest sends an ID"}},
      {id: "deleted", kicker: "Deletion", title: "Gone without anyone having to remember.",
        body: "A clean-up runs every night. Three days after a guest’s last checkout, the next one deletes their photos and the record of the ID.",
        points: [
          {icon: "event", title: "It follows the checkout", body: "If a guest stays longer, the three days start from the later date."},
          {icon: "check", title: "No checkout on record", body: "Then the three days start when the wedding ends."},
        ]},
      {id: "links", kicker: "Links", title: "Each link shows one job, then ends.",
        body: "Nobody needs an account to open one, so each shows only what that person needs.",
        points: [
          {icon: "route", title: "A driver, for one day", body: "One trip: names, party sizes, bags and where to go."},
          {icon: "hotel", title: "A hotel desk, until the day after the wedding", body: "Its own guests, rooms and accepted IDs, for 14 days at most."},
          {icon: "receipt", title: "A car vendor, until the day after the wedding", body: "Functions and their own trips, for 14 days at most. No guest names."},
          {icon: "celebrate", title: "Porters, for two days", body: "Rooms and how many guests are in each."},
          {icon: "people", title: "The family, until the day after the wedding", body: "Numbers only. No names, phone numbers or room numbers."},
        ],
        sample: {view: "family", label: "See it as the family"}},
      {id: "messages", kicker: "Messages", title: "Only households that said yes.",
        body: "Each household chooses whether you may message it, on the same page as its reply. Guests are never added to anyone’s marketing list.",
        points: []},
    ],
  },
};

export const weddingsDetailOrder: readonly WeddingsDetailPageId[] = ["guests", "transport", "onTheDay", "privacy"];
