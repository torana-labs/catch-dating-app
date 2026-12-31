import {brand} from "./brand.ts";
import {eventReviewCopy} from "./eventReview.ts";

const host = brand.stores.hostAppName;

/** The formats a host picks from at sign-up, most common first, by the activity each one saves. */
export const hostStartFormats = [
  "socialRun", "dinner", "pubQuiz", "pickleball", "padel", "badminton", "tennis", "barCrawl", "singlesMixer",
  "yoga", "spinClass", "strengthTraining", "running", "walking", "cycling", "openActivity",
] as const satisfies readonly (keyof typeof eventReviewCopy.activities)[];
export type HostStartFormat = (typeof hostStartFormats)[number];

export const hostStartFormatLabel = (format: HostStartFormat): string =>
  format === "openActivity" ? hostStartCopy.details.otherFormat : eventReviewCopy.activities[format];

/**
 * Signing up to host in the browser (/host/start/) and drafting an event
 * there or on Your organizer: the words of features/hostStart.
 */
export const hostStartCopy = {
  card: {
    kicker: "No download needed",
    title: "Start in your browser",
    lead: "Set up your page and your first event right here.",
    /** Phones, where the store buttons come first: opens the form. */
    open: "Start in this browser",
    home: "Already hosting with us?",
    homeLink: "Go to your organizer",
  },
  app: {
    open: "Open in your browser",
    signInLead: "Already have an account?",
    signIn: "Sign in",
  },
  contact: {
    phone: "Your phone number",
    phoneHint: "98765 43210",
    send: "Text me a code",
    /** {phone} is the number as typed. */
    codeLabel: "Six-digit code sent to {phone}",
    codeTitle: "Enter the code",
    codeLead: "We texted a six-digit code to {phone}.",
    verify: "Continue",
    change: "Change number",
    resend: "Resend code",
    resendIn: "Resend in {seconds} s",
  },
  checking: "Opening your account…",
  details: {
    title: "What do you host?",
    lead: "This starts your page. Only you can see it until you publish it.",
    /** {name} is the page the account already has. */
    existing: "Your page is {name}. What will you host next?",
    brand: "Your brand or club name",
    brandHint: "Driftwood Bay Runners",
    brandRequired: "Enter your brand or club name.",
    city: "City",
    cityHint: "Choose a city",
    cityHelp: "Not listed? Choose the nearest one.",
    cityRequired: "Choose your city.",
    format: "Format",
    formatHint: "Choose a format",
    formatRequired: "Choose what you host.",
    otherFormat: "Something else",
    submit: "Create my page",
    next: "Continue",
  },
  several: {
    title: "You run more than one organizer",
    lead: "Choose one to start its next event.",
  },
  payments: {
    title: "Start with getting paid",
    lead: "Free events can go live tonight. Paid tickets start once Razorpay approves you, usually in 1 to 2 working days, so start that first.",
    connect: "Connect Razorpay",
    connecting: "Opening Razorpay…",
    /** The button once the browser kept its new tab closed. */
    open: "Open Razorpay",
    opened: "Razorpay opened in a new tab. Finish there, and carry on here while it checks your details.",
    ready: "Razorpay is connected. You can sell tickets.",
    waiting: "Razorpay hasn’t finished connecting. You can carry on, or start again.",
    unavailable: `Razorpay can’t be connected here right now. Connect it in ${host}, under Getting paid.`,
    failed: "Razorpay didn’t open. Try again, or carry on and connect it later.",
    noAccount: "No Razorpay account yet? You can make one there.",
    next: "Next: your first event",
    skip: "My events are free for now",
  },
  event: {
    title: "Your first event",
    another: "Your next event",
    lead: "A name, a day and a time make a private draft. You set the price and places next.",
    format: "Format",
    name: "Event name",
    nameHint: "Sunday Social Run",
    nameRequired: "Give your event a name.",
    date: "Date",
    dateRequired: "Choose a date.",
    datePast: "Choose a time that hasn’t passed.",
    time: "Start time",
    timeRequired: "Choose a start time.",
    place: "Place (optional)",
    placeHint: "Brindle Café",
    submit: "Save my draft",
    useLink: "Bring it from a link instead",
    link: "Link to your event",
    linkHint: "tickets.example/sunday-supper",
    linkLead: "Paste a public event page. We’ll read its name, date and time into a private draft.",
    linkSubmit: "Read my event",
    type: "Type it in instead",
    cancel: "Not now",
  },
  done: {
    title: "Your draft is saved",
    status: "Private draft",
    /** {date} and {time} as the host gave them. */
    when: "{date} at {time}",
    lead: "Set the price, places and exact address, then publish it when you’re ready.",
    review: "Finish and publish",
    home: "Go to your organizer",
    appTitle: `Get ${host} for the night itself`,
    /** {phone} is the number the host signed in with. */
    appLead: "Check guests in, run the room and see who came. Sign in with {phone}, and your page and event are there.",
    /** Under an event read from a link: its workspace is tidied up if nothing more is done with it. */
    keep: `Publish it, or sign in to ${host} with this number within 30 days, to keep it.`,
  },
  problem: {
    retry: "Try again",
    startOver: "Start again",
  },
  /** Why a step stopped, by the command client's problems (shared/api/tryItCommands.ts); the rest read as failed. */
  problems: {
    sign_in: "Confirm your phone number with a code to carry on.",
    rate_limited: "That’s a lot of tries in a short time. Wait a few minutes, then try again.",
    market_not_open: `${brand.name} isn’t open for hosts in that city yet. Choose another city.`,
    multiple_organizers: "You run more than one organizer. Go to your organizer to start an event for one of them.",
    app_check: "Your browser blocked the check that keeps sign-up safe. Turn off content blockers for this site, or try another browser.",
    not_configured: "Sign-up isn’t available on this version of the site.",
    offline: `We couldn’t reach ${brand.name}. Check your connection and try again.`,
    failed: "Something went wrong on our side. Try again in a minute.",
  },
} as const;

/** The page where the host sets the rest of a draft and publishes it. */
export const draftReviewHref = (eventId: string) => `/host/events/review/?eventId=${encodeURIComponent(eventId)}`;
/** Your organizer, on one of the organizers an account runs. */
export const hostHomeHref = (organizerId?: string) =>
  organizerId ? `/host/home/?organizerId=${encodeURIComponent(organizerId)}` : "/host/home/";
