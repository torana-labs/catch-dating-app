import {CatchButton, CatchRoot, CatchSectionTopBar, CatchStack, CatchSurface, CatchText} from "@catch/web-ui";
import {weddingsCopy as copy} from "@content/weddings";
import type {CaptureSlots} from "../../../shared/media/captureSlot";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {AskOutmoreBand} from "../../askOutmore/ui/AskOutmoreBand";
import {WeddingsBands} from "./sections/weddingsBands";
import {useWeddingsLandingController} from "../controllers/useWeddingsController";
import {startWeddingsApplication} from "../api/weddingsSubmit";
import type {WeddingsStart} from "../model/weddingsModel";

/** The host footer, named for weddings, with the product's line. */
function Foot() {
  return <PublicSiteFooter tagline={copy.foot.body} variant="host" wordmark={copy.foot.title} />;
}

/**
 * Catch for weddings (/weddings/), band for band as the RbWebWeddings board on
 * the white ground in the nights-out format: the site top bar, then the
 * page's sections in the bar that takes its place once you scroll, the board's bands and the foot band. Programme
 * screens are capture slots (`captures`, src/app/marketingCaptures.ts); every
 * example is fictional.
 */
export function WeddingsPage({captures, start = startWeddingsApplication}: {captures: CaptureSlots; start?: WeddingsStart}) {
  const landing = useWeddingsLandingController({start});
  return (
    <CatchRoot format="nightsOut" theme="day">
      <PublicSiteHeader variant="host" />
      <CatchSectionTopBar action={<CatchButton href="#apply" label={copy.sections.apply} size="sm" />} label={copy.sections.label} sections={copy.sections.items} />
      <WebsitePageMain id="top">
        <WeddingsBands captures={captures} landing={landing} />
        <AskOutmoreBand path="/weddings/" />
      </WebsitePageMain>
      <Foot />
    </CatchRoot>
  );
}
