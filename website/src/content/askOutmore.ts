import {brand} from "./brand.ts";

// askOutmore: the assistant on the host, pricing, product and weddings pages
// (features/askOutmore). It answers from the site's own text and hands over
// to a person on WhatsApp. Only the button's words are here: the conversation's
// are in ./askOutmorePanel.ts, which loads on the first press.

/**
 * The website's switch, on by the owner's decision of 31 Dec 2026. Release the
 * Function (functions/src/domain/sales/askOutmore/policy.ts) before the
 * website; while this is false no page shows the button.
 */
export const askOutmoreEnabled: boolean = true;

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
