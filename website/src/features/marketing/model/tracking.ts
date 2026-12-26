import {
  marketingCtaClickParameters,
  trackMarketingEvent,
} from "../../../shared/analytics/analytics";

export function trackCtaClick(label: string, href: string) {
  trackMarketingEvent("cta_click", marketingCtaClickParameters(label, href));
}
