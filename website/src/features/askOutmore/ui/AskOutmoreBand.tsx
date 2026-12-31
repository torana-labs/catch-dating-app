import {CatchAdaptiveSheet, CatchBandHeader, CatchButton, CatchLoadingIndicator, CatchStack, CatchSurface} from "@catch/web-ui";
import {lazy, Suspense, useState} from "react";
import {askOutmoreCopy, askOutmoreEnabled} from "@content/askOutmore";
import {slugForTracking, trackSiteCtaClick} from "../../../shared/site/siteTracking";

// The conversation, its form and its Function client: fetched on the first press, never with the page.
const AskOutmorePanel = lazy(() => import("./AskOutmorePanel").then((module) => ({default: module.AskOutmorePanel})));

/**
 * The Ask Outmore band on host, pricing, product and weddings pages, after
 * their questions. It draws nothing while the feature is off
 * (content/askOutmore.ts). The conversation stays while the page is open,
 * so closing the sheet loses nothing.
 */
export function AskOutmoreBand({path, enabled = askOutmoreEnabled}: {
  /** The page it is on, as its canonical path. */
  path: string;
  enabled?: boolean;
}) {
  const [open, setOpen] = useState(false);
  if (!enabled) return null;
  const {band, panel} = askOutmoreCopy;
  const press = () => {
    trackSiteCtaClick(`ask_outmore_open_${slugForTracking(path)}`, path);
    setOpen(true);
  };
  return (
    <CatchSurface aria-labelledby="ask-outmore-title" as="section" block="band" id="ask">
      <CatchStack gap={24}>
        <CatchBandHeader align="center" kicker={band.kicker} kickerAccent="indigo" lead={band.lead} title={band.title} titleId="ask-outmore-title" />
        <CatchStack align="center"><CatchButton label={band.button} onPressed={press} size="lg" /></CatchStack>
        <CatchAdaptiveSheet closeLabel={panel.close} onClose={() => setOpen(false)} open={open} title={panel.title} wide="dialog">
          <Suspense fallback={<CatchLoadingIndicator label={panel.loading} />}><AskOutmorePanel path={path} /></Suspense>
        </CatchAdaptiveSheet>
      </CatchStack>
    </CatchSurface>
  );
}
