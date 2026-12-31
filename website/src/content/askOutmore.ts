import {brand} from "./brand.ts";
import {siteHeaderCopy} from "./site.ts";

// Ask Outmore: the assistant on the host, pricing, product and weddings pages
// (features/askOutmore). It answers from the site's own text and hands over
// to a person on WhatsApp.

/**
 * The website's switch. Turn it on only after the Function's own switch
 * (functions/src/surfaces/website/askOutmore/policy.ts) is on in production;
 * until then no page shows the button.
 */
export const askOutmoreEnabled: boolean = false;

/** Longest question the Function takes. */
export const askOutmoreMaxQuestion = 500;

export const askOutmoreCopy = {
  band: {
    kicker: `Ask ${brand.name}`,
    title: "Can’t find your answer?",
    lead: "Ask in your own words. An AI answers from this website and shows you the page. If it can’t, a person will.",
    button: `Ask ${brand.name}`,
  },
  panel: {
    title: `Ask ${brand.name}`,
    /** Said before anyone types: it is an AI, where answers come from and how long questions are kept. */
    notice: "You’re talking to an AI. It answers from this website and can get things wrong. We keep questions for 90 days to improve our pages, without your name, and we remove phone numbers and emails.",
    privacy: "Privacy policy",
    close: "Close",
    loading: "Opening…",
    field: "Your question",
    hint: "What does it cost for a weekly quiz?",
    required: "Type your question first.",
    send: "Ask",
    suggestions: "People often ask",
    you: "You asked",
    working: "Looking through our pages…",
    /** Under an answer: the pages it came from. */
    sources: "From these pages",
    /** {page} and {heading}: "Pricing: How does the cap work?". */
    source: "{page}: {heading}",
    failed: "That didn’t go through. Check your connection and try again.",
    retry: "Try again",
    /** Hosts who would rather use their own assistant (/product/ai-assistants/). */
    assistants: "Already use an AI assistant? Connect it to your events",
    assistantsHref: "/product/ai-assistants/",
  },
  handover: {
    /** Why a person takes over, by the Function's reason. */
    reasons: {
      not_in_pages: "Our pages don’t answer that, and we won’t guess. A person can tell you.",
      wants_person: "Happy to put you through to a person.",
      off_topic: `I can only help with hosting on ${brand.name}. A person can help with anything else.`,
      unavailable: "I can’t answer right now. A person can.",
      limit: "That’s as many questions as I can take for now. A person can carry on from here.",
    },
    title: "Talk to a person",
    lead: "We reply on WhatsApp, usually within an hour. Your questions go along in the message, so you won’t repeat yourself.",
    city: "Your city",
    cityHint: "Choose a city",
    format: "What you host",
    formatHint: "Choose one",
    action: "Continue on WhatsApp",
  },
  /** The WhatsApp message typed for them; they read it and send it themselves. */
  message: {
    opening: `Hi ${brand.name}, I was asking on your website.`,
    asked: "I asked: {question}",
    answered: "Your AI said: {answer}",
    city: "City: {city}",
    format: "I host: {format}",
  },
  suggestions: {
    pricing: ["What does it cost?", "When does the free trial start?", "Who pays payment gateway fees?"],
    weddings: ["How are weddings priced?", "Do guests need an app?", "Can we keep our spreadsheet?"],
    hosts: ["What does it cost?", "Do my guests need to download an app?", "Can I bring my guest list from another tool?"],
  },
} as const;

/** What a host might run, with the page each kind has: the For hosts menu's own names. */
export const askOutmoreFormats: readonly {readonly id: string; readonly label: string}[] = siteHeaderCopy.host.nav
  .flatMap((entry) => "sections" in entry ? entry.sections ?? [] : [])
  .flatMap((section) => section.links)
  .flatMap(({href, label}) => {
    const type = /^\/(?:host\/)?([a-z-]+)\/$/u.exec(href)?.[1];
    return type && (href.startsWith("/host/") || type === "weddings" || type === "programmes") &&
      !["first-event", "switch", "demo", "walkthrough"].includes(type) ? [{id: type, label}] : [];
  });
