import {brand} from "./brand.ts";

// Coming back to what a try-it tool made (features/tryIt): the offer at the
// end of each tool, and the Your drafts page (/host/drafts/). No dating
// wording.

const host = brand.stores.hostAppName;

/** At the end of every tool that keeps something: until when, and the link to it. */
export const tryItComeBackCopy = {
  title: "Come back to it any time",
  /** {phone} is the verified number. */
  lead: "It’s on your drafts page. Open it on any phone or computer with {phone}.",
  /** {date} is the last day it is kept, such as 30 January. */
  keptUntil: "We keep it until {date}. You can keep it longer from your drafts page.",
  kept: "It’s saved to your account, and we won’t delete it.",
  send: "Send me the link on WhatsApp",
  /** Under the button while it opens the visitor's own WhatsApp. */
  selfSend: "Opens WhatsApp with the link ready to send to yourself.",
  /** What they send themselves: {link} is the drafts page. */
  selfMessage: `My private drafts on ${brand.name}: {link}`,
  sent: "Sent to {phone} on WhatsApp.",
  alreadySent: "We already sent it to {phone} on WhatsApp.",
  /** With the link sent, while the reminder is on. */
  reminder: "We’ll remind you there once, a few days before we delete it.",
  failed: "We couldn’t send it. You can send it to yourself instead.",
  open: "See your drafts",
} as const;

export const tryItDraftsPageCopy = {
  title: "Your drafts",
  lead: "What you made with our free tools. Only you can see it until you publish it.",
  loading: "Opening your drafts",
  signedOut: {
    lead: "Open what you made with our free tools. Sign in with the phone number you used.",
    action: "Sign in",
  },
  phoneNeeded: {
    lead: "Your drafts open with the phone number you used. Confirm it with a code.",
    action: "Confirm my phone number",
  },
  empty: {
    title: "No drafts for this number",
    message: "They may have been made with another number, or deleted after 30 days without use.",
    action: "Try a free tool",
  },
  failed: "We couldn’t open your drafts. Check your connection and try again.",
  retry: "Try again",
  keep: {
    /** {date} is the last day they are kept. */
    until: "Kept until {date}",
    lead: `After that we delete them, unless you keep them here or open them in ${host}.`,
    action: "Keep them for 30 more days",
    done: "Done. We’ll keep them until {date}.",
    failed: "We couldn’t do that just now. Try again in a minute.",
  },
  kept: "These are saved to your account, and we won’t delete them.",
  events: {
    title: "Events",
    /** {date} and {time} of the event. */
    when: "{date} at {time}",
    guest: "1 guest",
    guests: "{count} guests",
    status: "Private draft",
    links: "Make tracked links",
    /** The button's accessible name: {name} is the event. */
    linksFor: "Make tracked links for {name}",
    plan: "Plan the night",
    planFor: "Plan the night for {name}",
    untitled: "Untitled event",
  },
  forms: {title: "Forms", status: "Private draft", untitled: "Untitled form"},
  page: {title: "Your page", draft: "Private draft", published: "Live"},
} as const;
