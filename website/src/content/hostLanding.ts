// Copy for the host landing (/host/), from the owner's PlaybookHosts board
// (design/source_packs/website-playbook/oneoff/PlaybookHosts.dc.html). Copy is
// the owner's: change it on the board first. Every price comes from the
// shared fee model in ./pricing.ts. Capture slot ids name entries in
// tool/marketing/capture_manifest.json.
import type {CatchFormat} from "@catch/web-ui";
import {brand} from "./brand.ts";
import {interpolateContent as fill} from "./interpolate.ts";
// The active market pack, by its file: Node smoke scripts import this module directly.
import {hostFeeExample, hostLandingFeeExamples, hostPricingFacts, hostPricingLines} from "./pricing.ts";
import {hostDemoHref, hostPlaybooksLink, hostWalkthroughHref, noShowCalculatorLink, referHref, whatsappChatCopy} from "./site.ts";

/** One moment of a followed evening: when, the screen and the words. */
export interface HostNightMoment {
  time: string;
  title: string;
  /** The capture slot the phone shows. */
  slot: string;
  body: string;
}

export interface HostNightFormat {
  format: CatchFormat;
  accent: "coral" | "pink" | "yellow" | "mint" | "magenta";
  /** The format's short name, in the night scene's picker. */
  title: string;
  /** The format tile's name, for every host who runs that kind of night. */
  tileTitle: string;
  /** The format tile's line. */
  tile: string;
  /** A photo for the format tile, when the site has one. */
  photo?: string;
  /** The format's own page for hosts (/host/<type>/), which the tile links to. */
  page: string;
  /** The tile's link, naming that page. */
  pageLink: string;
  event: string;
  moments: readonly HostNightMoment[];
}

const startTrial = "Start free trial";
const facts = hostPricingFacts;
/** How soon a host can start: free events at once, paid tickets after Razorpay's check (host/first-event.json answers the same). */
const firstEventTiming = "Free events can go live tonight. Paid tickets start once Razorpay approves you, usually in 1 to 2 working days, so start that first.";

/** Where a link on the page goes: a band on this page, or a WhatsApp chat with the message typed. */
export type HostLandingTarget = {anchor: string} | {whatsapp: string} | {href: string};

export const hostLandingCopy = {
  /** The page's sections, in page order, in the bar that takes the site top bar's place once it scrolls away. */
  sections: {
    label: "On this page",
    items: [
      {id: "ways", label: `Ways to use ${brand.name}`},
      {id: "night", label: "On the night"},
      {id: "pricing", label: "Pricing"},
      {id: "faq", label: "Questions"},
    ],
    start: startTrial,
  },
  hero: {
    kicker: fill("{brand} for hosts · Free for {trialDays} days · Free events stay free", {brand: brand.name, trialDays: facts.trialDays}),
    title: `Most event tools stop at the ticket. ${brand.name} runs the night.`,
    body: "Guests pay upfront, the door checks itself in, newcomers get a group, and regulars come back. One app, no spreadsheets, no chasing.",
    /** Where the ticket money goes, under the lead. */
    money: hostPricingLines.money,
    /** The page tool's card: one field, handed to the page-from-link tool (features/tryIt). */
    tryIt: {title: "Paste your Instagram and see your page", label: "Your Instagram", submit: "See my page"},
    start: startTrial,
    /** A person on WhatsApp, one tap from the headline (leak 7). */
    talk: "Talk to us on WhatsApp",
    /** Organizations ask for a walkthrough on its request page. */
    /** The line under the hero: who the walkthrough is for, then the link. */
    walkthroughLead: "Running a venue, studio or company?",
    // A non-breaking hyphen keeps "15‑minute" on one line.
    walkthrough: "Book a 15‑minute walkthrough",
    terms: hostPricingLines.terms,
  },
  ways: {
    kicker: "Find your page",
    title: "Built for whatever you bring people together for.",
    body: "Every kind of host gets a page written for their nights, with stories, pricing and questions from people like them.",
    /**
     * More formats after the five cards, and the organizations, each to its
     * own page (the board's chips under "By format" and "By organization").
     */
    chips: [
      {label: "Yoga, spin and fitness studios", href: "/host/studios/", dot: "indigo"},
      {label: "Workshops and classes", href: "/host/workshops/", dot: "yellow"},
      {label: "Book clubs, language exchanges, open mics", href: "/host/communities/", dot: "pink"},
      {label: "Cycling, treks and weekend trips", href: "/host/outdoors/", dot: "mint"},
    ] satisfies readonly {label: string; href: string; dot: "indigo" | "yellow" | "pink" | "mint"}[],
    organizationsTitle: "By organization",
    organizations: [
      {label: "Cafés, bars and breweries", href: "/host/venues/"},
      {label: "Courts, turfs and clubhouses", href: "/host/facilities/"},
      {label: "Companies, co-living and co-working", href: "/host/teams/"},
      {label: "Colleges and alumni societies", href: "/host/colleges/"},
      {label: "Creators with an audience", href: "/host/creators/"},
      {label: "Brands", href: "/host/brands/"},
      {label: "Weddings", href: "/weddings/"},
      {label: "Offsites, retreats and birthdays", href: "/programmes/"},
    ] satisfies readonly {label: string; href: string}[],
    stagesTitle: "Where you are today",
    stages: [
      {
        ground: "coral", title: "Starting something?",
        body: `Pick a format, set the price and publish your first event from ${brand.stores.hostAppName}. Your free days start at your first event.`,
        link: "Plan your first event", to: {href: "/host/first-event/"},
      },
      {
        ground: "mint", title: "Running it on WhatsApp, Forms and UPI?",
        body: "Bring your guest list across in an afternoon. Nothing changes for guests until the doors open.",
        link: "Leave the WhatsApp group behind", to: {href: "/host/switch/"},
      },
      {
        ground: "ink", title: "Several nights a week, or a team of hosts?",
        body: "Team roles and one record for every guest. A person helps you set up.",
        link: "Book a 15-minute walkthrough", to: {href: hostWalkthroughHref},
      },
    ] satisfies readonly {ground: "coral" | "mint" | "ink"; title: string; body: string; link: string; to: HostLandingTarget}[],
  },
  night: {
    kicker: "On the night",
    title: "Run the whole night from one screen.",
    lead: "Follow one evening, from the first booking to the morning after.",
    storyLabel: "{event}, moment by moment",
    pickerLabel: "Event type",
    pickerLead: "Show me a",
  },
  /** Why hosts switch: the three things only we do, then the full comparison on /pricing/. */
  switch: {
    kicker: "Why hosts switch",
    title: "What WhatsApp and ticketing apps can’t do.",
    tiles: [
      {ground: "mint", title: "Runs the night for you", body: "Pace groups, quiz teams, seating and court rotations, planned for each format."},
      {ground: "yellow", title: "A first hello for every newcomer", body: "Nobody arrives alone: first-timers get a group before they walk in."},
      {ground: "indigo", title: "Every guest remembered", body: "One record per guest across all your events, so regulars come back."},
    ] satisfies readonly {ground: "mint" | "yellow" | "indigo"; title: string; body: string}[],
    compareLead: "See how ",
    compareLink: `${brand.name} compares with Luma, District and Meetup`,
    compareHref: "/pricing/#compare",
  },
  /**
   * The free no-show tool in four fields, before the price: what empty places
   * come to in a year, from the host's own numbers (the calculator page's
   * sums, noShowCalculatorModel.ts).
   */
  noShow: {
    kicker: "Free tool",
    // A non-breaking hyphen keeps "no‑shows" on one line.
    title: "What are no‑shows costing you?",
    lead: "Put in a typical month. We’ll show what empty places come to in a year.",
    fields: {events: "Events a month", places: "Places at each event", rate: "No-shows (%)", price: "Ticket price (₹)"},
    startingNote: "The starting numbers only show how it works. Put in your own.",
    cost: "Empty places cost you",
    costNote: "a year, from {count} empty places a month",
    /** A free event has no ticket to lose; the full calculator asks what each place costs. */
    free: "Places that go empty",
    freeNote: "a year. The full calculator works out what they cost you.",
    full: "See the full calculator",
    fullHref: noShowCalculatorLink.href,
  },
  pricing: {
    kicker: "Pricing",
    title: hostPricingLines.rateTitleFree,
    /** What the one plan includes, as the band's label pills. */
    included: ["Your page", "Bookings and waitlists", "Payments", "Check-in", "Live tools for the night", "Guest records", "Messages", "Reports"],
    start: startTrial,
    /** Every included feature, the worked examples and the pricing questions live on /pricing/. */
    full: "See full pricing",
    fullHref: "/pricing/",
    /** The band's foot: organizations and busy hosts talk to a person about their setup. */
    organizations: "Running several nights a week, or buying for a company or venue?",
    talk: "Talk to us about your setup",
    talkMessage: `Hi ${brand.name}, I run several nights a week (or buy for a venue or company) and I'd like to talk about my setup.`,
    examples: hostLandingFeeExamples.map(hostFeeExample),
  },
  talk: {
    kicker: "However you like to start",
    title: "Start now, look first, or talk to a person.",
    body: "No call needed to begin. If you’d rather see it or ask first, every route ends in the same free trial.",
    paths: [
      {ground: "coral", kicker: "Ready now", title: "Start your free trial", body: `Download ${brand.stores.hostAppName}. ${firstEventTiming} No call, no application.`, link: startTrial, to: {anchor: "start"}},
      {ground: "paper", kicker: "Want to see it", title: "Try a demo night", body: "Run a whole night with sample guests, in your browser. Nothing to download, and no real guests hear about it.", link: "Try a demo night", to: {href: hostDemoHref}},
      {ground: "mint", kicker: "Want a person", title: "Talk to us on WhatsApp", body: "A real person who knows hosting. We reply on WhatsApp, usually within an hour.", link: "Open WhatsApp", to: {whatsapp: whatsappChatCopy.hostQuestionMessage}},
      {ground: "ink", kicker: "Want a meeting", title: "Book a 15-minute walkthrough", body: "For venues, studios, companies and multi-day programs. We’ll set it up with you.", link: "Book a walkthrough", to: {href: hostWalkthroughHref}},
    ] satisfies readonly {ground: "coral" | "paper" | "mint" | "ink"; kicker: string; title: string; body: string; link: string; to: HostLandingTarget}[],
  },
  /** Under the ways to start, for a host who is still thinking. */
  notReady: {lead: "Not ready yet?", link: "Read a guide to your first event", href: hostPlaybooksLink.href},
  /** Refer a host, in the terms /refer/ gives (content/playbook/pages/resources/refer.json). */
  refer: {
    kicker: "Refer a host",
    title: "Know another host? You both get time without fees.",
    lead: `They get 60 days free from their first event instead of 30. Once they pay their first ${brand.name} bill, your next month of ${brand.name} fees is free.`,
    action: "Refer a host",
    href: referHref,
  },
  faq: {
    kicker: "Questions",
    title: "A few things you might be wondering.",
    elsewhere: whatsappChatCopy.elsewhere,
    ask: whatsappChatCopy.ask,
    items: [
      {title: `Is ${brand.name} only for one kind of event?`, body: `No. Runs, racket sports, dinners, quizzes, nights out, classes, workshops and clubs all run on ${brand.name}, and each format gets its own tools for the night.`},
      {title: "What does the free trial include?", body: fill(
        "Everything, for {trialDays} days from your first event: bookings, payments, check-in, the live night and follow-up. No {brand} fee on what you sell in that time. Founding hosts get {foundingTrialDays} days.",
        {trialDays: facts.trialDays, brand: brand.name, foundingTrialDays: facts.foundingTrialDays},
      )},
      {title: "What happens when the trial ends?", body: fill(
        "{brand} keeps {rate} of ticket sales, net of refunds, and never more than {cap} a month. Free events stay free. Payment gateway fees are separate.",
        {brand: brand.name, rate: facts.rate, cap: facts.cap},
      )},
      {title: "Do I need to talk to anyone to start?", body: `No. Download ${brand.stores.hostAppName}, set up your page and publish when you are ready. If you would like a person, WhatsApp us or book a 15-minute walkthrough.`},
      {title: "Do my guests need to download an app?", body: `No. Guests book on your page and join live moments in their phone’s browser. Booking updates, your messages and the feedback request reach guests who use the ${brand.name} app.`},
      {title: "Do guests get a reminder before the event?", body: `Guests who use the ${brand.name} app get a push notification 15 minutes before the start. To remind guests on WhatsApp, connect your own WhatsApp sender.`},
      {title: "Can I bring my guest list from another tool?", body: "Yes. Import it from any tool. Nothing changes for your guests until the doors open."},
    ],
  },
  start: {
    kicker: fill("Free for {trialDays} days · founding hosts get {foundingTrialDays}", {trialDays: facts.trialDays, foundingTrialDays: facts.foundingTrialDays}),
    title: "Your next event. A stronger foundation.",
    body: `Download ${brand.stores.hostAppName} and set up your first event. ${firstEventTiming}`,
    steps: [
      {title: `Download ${brand.stores.hostAppName}`, body: "On iPhone, Android or iPad."},
      {title: "Set up your page and your first event", body: "Pick a format, set the price and publish when you’re ready."},
      {title: "Your free days start when doors open", body: fill("No {brand} fee on what you sell until {trialDays} days after your first event.", {brand: brand.name, trialDays: facts.trialDays})},
    ],
    /** The other ways in, as sentences under the steps: {whatsapp}, {walkthrough} and {weddings} are links. */
    personLine: "Prefer a person? {whatsapp} or {walkthrough}.",
    personWhatsapp: "WhatsApp us",
    personWalkthrough: "book a 15‑minute walkthrough",
    weddingsLine: "Running a wedding or a multi-day program? See {weddings}",
    weddings: `${brand.name} for weddings`,
    weddingsHref: "/weddings/",
  },
  /** The phone action bar: the free trial and a person on WhatsApp. */
  dock: {
    label: "Quick actions",
    start: startTrial,
    whatsapp: "Talk to us on WhatsApp",
  },
  footer: {
    /** The footer's help band headline, as the PlaybookHosts board words it. */
    helpTitle: "Questions about hosting? A person answers.",
    tagline: "For hosts across India. Meet people in real life, through hosts who bring them together.",
  },
} as const;

/**
 * The five formats the page follows, in the board's order: the tile in the
 * ways band and the night scene's journey for each.
 */
export const hostNightFormats: readonly HostNightFormat[] = [
  {
    format: "run", accent: "coral", title: "Run clubs", tileTitle: "Run and walk clubs", tile: "Pace pods, a first hello, free runs stay free.", photo: "/assets/events/social-run-music-hero-960.jpg",
    page: "/host/run-clubs/", pageLink: "For run clubs",
    event: "Sunday Social Run",
    moments: [
      {time: "Thursday", title: "Pace groups, set before Sunday", slot: "host-formats-pods", body: `Runners give their pace before the run. ${brand.name} builds pods at a similar pace, and you can move anyone before the run.`},
      {time: "6:20 AM", title: "Check in, then pocket the phone", slot: "host-door-run", body: `Runners check in at the meeting point and see their pod once. While the run is on, ${brand.name} sends them nothing.`},
      {time: "6:30 AM", title: "A first hello at the start line", slot: "guest-first-hello", body: "Each pod gets one question to answer together before they set off, so the first kilometer already has a conversation in it."},
      {time: "7:15 AM", title: "Nobody left on the road", slot: "host-groups-back-run", body: "At the finish, you or your sweep mark each runner back. Anyone not marked stays on your list until you close the run."},
      {time: "Sunday evening", title: "The next run, already easier", slot: "host-report-run", body: `Finishers get the photos and, on the ${brand.name} app, a feedback prompt. Your report shows who came for the first time and who came back.`},
    ],
  },
  {
    format: "courts", accent: "mint", title: "Pickleball", tileTitle: "Racket sports", tile: "Pickleball, padel, tennis and badminton, rotated by level.",
    page: "/host/racket-sports/", pageLink: "For racket sports",
    event: "Pickleball Social",
    moments: [
      {time: "Friday", title: "Levels in, courts planned", slot: "host-formats-courts-setup", body: `Players give their level before the session. ${brand.name} plans the rounds on your courts so everyone gets about the same time on court.`},
      {time: "4:45 PM", title: "Check in, then play", slot: "host-live-phone-facilities", body: "Players check in at the door. Anyone arriving late joins the next round."},
      {time: "5:00 PM", title: "A new partner every round", slot: "host-formats-courts", body: "Between games, phones show the next court and partner. Nobody plays with the same partner twice until the rotation runs out."},
      {time: "5:40 PM", title: "Court time, counted", slot: "host-formats-courts", body: "You see every player’s minutes on court and on the bench. Anyone sitting out is pointed to the common area to mix."},
      {time: "That evening", title: "Standings, when you’re ready", slot: "host-report-courts", body: "Record each round’s results, and reveal the final standings at the end."},
    ],
  },
  {
    format: "dinner", accent: "pink", title: "Dinners", tileTitle: "Supper clubs", tile: "Applications, seating and payment before the table is set.", photo: "/assets/marketing/home-dinner.jpg",
    page: "/host/supper-clubs/", pageLink: "For supper clubs",
    event: "Long Table Supper",
    moments: [
      {time: "Tuesday", title: "Tables planned from who’s coming", slot: "host-rules-supper", body: `${brand.name} suggests tables from your guest list, keeping friends who booked together side by side, and you adjust with a tap.`},
      {time: "8:00 PM", title: "One look at the phone, then dinner", slot: "host-door-supper", body: "Guests check in and see their seat once. After that, nothing at dinner needs a phone."},
      {time: "8:20 PM", title: "The whole room at a glance", slot: "host-seating-supper", body: "The seating map shows who’s where. Seat a late arrival or move someone with a tap, and table sizes and anyone you’ve kept apart still hold."},
      {time: "9:10 PM", title: "A new seat for dessert", slot: "host-live-phone-supper-clubs", body: `Between courses, ${brand.name} can re-seat the room so everyone meets a few more people. Conversation cards are there if you want them.`},
      {time: "Next morning", title: "Hear how it went", slot: "host-report-supper", body: `Guests on the ${brand.name} app get a feedback prompt, and can say privately who they talked to. You see the totals, never who named whom.`},
    ],
  },
  {
    format: "games", accent: "yellow", title: "Games and quizzes", tileTitle: "Quiz and game nights", tile: "Teams, rounds and live scores that fill Tuesday.",
    page: "/host/quiz-nights/", pageLink: "For quiz nights",
    event: "Tuesday Trivia Night",
    moments: [
      {time: "7:00 PM", title: "Fair teams before the first question", slot: "host-rules-quiz", body: `${brand.name} builds teams of five from who’s coming: friends who booked together stay together, and people on their own are spread across teams.`},
      {time: "7:30 PM", title: "A team for everyone at the door", slot: "host-door-arriving", body: "Guests check in and see their team and table on their phone."},
      {time: "8:40 PM", title: "Mix the teams between rounds", slot: "host-formats-mix", body: "If you want, people move to new tables between rounds so everyone meets someone new. Guests hear about it only at the change."},
      {time: "9:00 PM", title: "Scores in, standings hidden", slot: "host-live-scores", body: "You enter each round’s scores. The standings stay hidden until you reveal them, so the last round still matters."},
      {time: "9:40 PM", title: "The reveal", slot: "host-live-scores", body: "Start a countdown, and the final standings appear on every guest’s phone at once."},
    ],
  },
  {
    format: "nightsOut", accent: "magenta", title: "Pub crawls", tileTitle: "Nights out", tile: "Crawls and socials, with a link for every promoter.",
    page: "/host/nightlife/", pageLink: "For nightlife",
    event: "Friday Bandra Pub Crawl",
    moments: [
      {time: "Thursday", title: "Plan the route", slot: "host-formats-crawl", body: "Set the stops, and give your helpers a lead or sweep role for the night."},
      {time: "7:30 PM", title: "A first hello at the first bar", slot: "host-door-crawl", body: "Guests check in and get one icebreaker to do with someone in the group, so people are mixing before the first move."},
      {time: "8:42 PM", title: "Move between venues", slot: "host-formats-crawl-move", body: "When the group leaves a stop, your lead confirms who left and where you’re heading next."},
      {time: "10:30 PM", title: "Late arrivals find the group", slot: "host-formats-crawl-move", body: "Someone arriving late is pointed to the stop you’ve confirmed you’re at, not the first one."},
      {time: "11:15 PM", title: "The end-of-night sweep", slot: "host-crawl-sweep", body: "At the last stop, mark everyone accounted for. Anyone not marked stays on your list before you close the night."},
    ],
  },
];
