import {brand} from "./brand.ts";

// askOutmore: the assistant on the host, pricing, product and weddings pages
// (features/askOutmore). It answers from the site's own text and hands over
// to a person on WhatsApp. Only the button's words are here: the conversation's
// are in ./askOutmorePanel.ts, which loads on the first press.

/**
 * The website's switch. Turn it on only after the Function's own switch
 * (functions/src/domain/sales/askOutmore/policy.ts) is on in production;
 * until then no page shows the button.
 */
export const askOutmoreEnabled: boolean = false;

export const askOutmoreCopy = {
  band: {
    kicker: `Ask ${brand.name}`,
    title: "Can’t find your answer?",
    lead: "Ask in your own words. An AI answers from this website and shows you the page. If it can’t, a person will.",
    button: `Ask ${brand.name}`,
    /** The sheet the button opens. */
    sheet: `Ask ${brand.name}`,
    close: "Close",
    loading: "Opening…",
  },
} as const;
