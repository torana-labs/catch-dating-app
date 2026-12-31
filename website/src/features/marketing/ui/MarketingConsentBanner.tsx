import {websiteCopy} from "@content/generated";
import {marketingConsentPreferencesCopy as copy} from "../../../content/marketingConsent";
import {CatchConsentBanner} from "@catch/web-ui";
import {useEffect, useState} from "react";
import {
  getMarketingConsent,
  marketingConsentChangedEvent,
  marketingConsentOpenEvent,
  setMarketingConsent,
  shouldShowMarketingConsentBanner,
  type MarketingConsent,
} from "../../../shared/analytics/analytics";

type Choice = MarketingConsent["choice"];

/** Customize's ticks for a stored choice, and the choice a set of ticks makes. */
const ticksFor = (choice: Choice | undefined): string[] =>
  choice === "accepted" ? ["analytics", "marketing"] : choice === "analytics" ? ["analytics"] : [];
const choiceFor = (ticks: readonly string[]): Choice =>
  ticks.includes("marketing") ? "accepted" : ticks.includes("analytics") ? "analytics" : "essential";

/**
 * The consent banner. It shows until a current choice exists; afterwards the
 * footer's "Privacy choices" (shared/site `PublicSiteFooter`) reopens it
 * through `marketingConsentOpenEvent`, so no control floats over the page.
 *
 * Allow is the one filled button and Reject sits under it at the same size,
 * outlined: one tap either way, on the first layer. On a phone the two sit
 * side by side with Customize, under one short line, and Details moves under
 * Customize; both forms record the same choices. This replaces the earlier
 * owner decision (#1709) that drew every choice with the same weight; the
 * owner reversed it on 22 Dec 2026. Customize ticks analytics and marketing
 * one at a time. Marketing measurement includes site analytics, because the
 * stored choice has no marketing-only state.
 */
export function MarketingConsentBanner({serverRendered = false}: {serverRendered?: boolean} = {}) {
  // Public SSR stays viewer-independent. Match that first client render, then
  // reconcile browser storage without delaying the initial consent content.
  const [consent, setConsent] = useState(() => serverRendered ? null : getMarketingConsent());
  const [editing, setEditing] = useState(false);
  const [reopened, setReopened] = useState(false);

  useEffect(() => {
    const changed = () => setConsent(getMarketingConsent());
    const open = () => {setReopened(true); setEditing(true);};
    changed();
    window.addEventListener(marketingConsentChangedEvent, changed);
    window.addEventListener(marketingConsentOpenEvent, open);
    return () => {
      window.removeEventListener(marketingConsentChangedEvent, changed);
      window.removeEventListener(marketingConsentOpenEvent, open);
    };
  }, []);
  const showing = editing || shouldShowMarketingConsentBanner(consent);

  const choose = (choice: Choice) => {
    setConsent(setMarketingConsent(choice));
    setEditing(false);
    setReopened(false);
  };
  if (!showing) return null;

  // A choice in force (reopened from the footer) is named, and Customize opens
  // on it; before a first choice nothing is ticked. Reopened, the banner takes
  // focus so keyboard and screen-reader users land on the choices.
  const current = shouldShowMarketingConsentBanner(consent) ? undefined : consent?.choice;
  return (
    <CatchConsentBanner
      allow={{label: copy.allowMarketing, shortLabel: copy.allowMarketingShort, onPressed: () => choose("accepted")}}
      customize={{
        label: copy.customize,
        title: copy.customizeTitle,
        essential: copy.essential,
        categories: [
          {id: "analytics", label: copy.analyticsLabel, description: copy.analyticsDescription},
          {id: "marketing", label: copy.marketingLabel, description: copy.marketingDescription, includes: "analytics"},
        ],
        selected: ticksFor(current),
        saveLabel: copy.save,
        backLabel: copy.back,
        onSave: (ticks) => choose(choiceFor(ticks)),
      }}
      details={copy.body}
      detailsLabel={copy.details}
      label={websiteCopy["marketingconsentbanner_0328"]}
      reject={{label: copy.reject, onPressed: () => choose("essential")}}
      shortSummary={copy.shortSummary}
      status={current ? copy.current[current] : undefined}
      summary={copy.summary}
      takeFocus={reopened}
    />
  );
}
