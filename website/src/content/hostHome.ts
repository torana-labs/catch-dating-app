import {brand} from "./brand.ts";

const host = brand.stores.hostAppName;

/** Your organizer (/host/home/): where a signed-in host starts. Each line opens the page that does the work. */
export const hostHomeCopy = {
  title: "Your organizer",
  /** The same place as a breadcrumb over the pages it opens. */
  crumb: {href: "/host/home/", label: "Your organizer"},
  lead: "Your page, your events and what needs you next.",
  organizer: "Organizer",
  loading: "Loading your organizer…",
  failed: "Your organizer could not load. Try again.",
  unread: "This could not load",
  partFailed: "Reload the page to try again.",
  retry: "Try again",
  signedOut: {
    title: "Sign in to your organizer",
    lead: "Use the phone number you host with.",
    action: "Sign in",
  },
  none: {
    title: "You don’t run an organizer yet",
    lead: "Start your page and your first event here. It takes a phone number and a name.",
    action: "Start hosting",
    href: "/host/start/",
  },
  create: "Create event",
  created: {
    /** {name} is the new draft. */
    title: "“{name}” is saved as a private draft.",
    finish: "Finish and publish",
  },
  drafts: {
    title: "Drafts",
    empty: "No drafts. Create an event to start one.",
    status: "Finish",
    /** An unnamed event. */
    unnamed: "Untitled event",
  },
  upcoming: {
    title: "Upcoming events",
    empty: "Nothing published yet.",
  },
  /** {date} and {time}, where the event is. */
  when: "{date} at {time}",
  manage: {
    title: "Page, money and tools",
    page: "Your page",
    pagePublic: "Open it to edit the text, photos and links",
    pagePrivate: "Private. You make it public when you publish an event.",
    paid: "Getting paid",
    paidStates: {
      none: "Paid tickets start once Razorpay approves you, usually in 1 to 2 working days",
      waiting: "Razorpay hasn’t finished connecting",
      ready: "Razorpay is connected",
      unavailable: `Connect Razorpay in ${host}`,
    },
    connect: "Connect",
    opened: "Razorpay opened in a new tab. Finish there, then come back.",
    openRazorpay: "Open Razorpay",
    connectFailed: "Razorpay didn’t open. Try again.",
    bill: "Billing",
    /** {amount} of the oldest bill still to pay. */
    billDue: "{amount} to pay",
    /** {status} is billing's own line, such as "12 days left · ends 20 Jan 2027". */
    trialLeft: "Free trial: {status}",
    billNone: "Your plan and bills",
    agents: "Connected agents",
    agentsLead: "AI assistants your team connected, and what they ask you to approve",
  },
  app: {
    title: host,
    lead: "Check guests in, run the room and message your guests.",
    open: "Open in your browser",
  },
} as const;
