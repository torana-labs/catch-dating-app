import {websiteCopy} from "@content/generated";
import {marketingConsentPreferencesCopy as copy} from "../../content/marketingConsent";
import {CatchConsentBanner} from "@catch/web-ui";
import {useEffect, useState} from "react";
import {
  getMarketingConsent,
  marketingConsentChangedEvent,
  marketingConsentOpenEvent,
  setMarketingConsent,
  shouldShowMarketingConsentBanner,
} from "../../analytics";

/**
 * The consent banner. It shows until a current choice exists; afterwards the
 * footer's "Privacy choices" (shared/site `PrivacyChoicesButton`) reopens it
 * through `marketingConsentOpenEvent`, so no control floats over the page.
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

  const choose = (choice: "accepted" | "analytics" | "essential") => {
    setConsent(setMarketingConsent(choice));
    setEditing(false);
    setReopened(false);
  };
  if (!showing) return null;

  // Reopened from the footer, the banner takes focus so keyboard and
  // screen-reader users land on the choices. Equal weight, least to most
  // data: no choice is promoted over another (owner decision).
  return (
    <CatchConsentBanner
      choices={[
        {label: websiteCopy["marketingconsentbanner_0330"], onPressed: () => choose("essential")},
        {label: copy.allowAnalytics, onPressed: () => choose("analytics")},
        {label: copy.allowMarketing, onPressed: () => choose("accepted")},
      ]}
      details={copy.body}
      detailsLabel={copy.details}
      label={websiteCopy["marketingconsentbanner_0328"]}
      summary={copy.summary}
      takeFocus={reopened}
    />
  );
}
