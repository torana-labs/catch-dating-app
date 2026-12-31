import {CatchButton, CatchCtaSection, CatchRoot, CatchStack, CatchSurface, CatchText, type CatchSurfaceProps} from "@catch/web-ui";
import {weddingsCopy} from "@content/weddings";
import {weddingsDetailPages, weddingsPagesCopy as copy, type WeddingsDetailChapter, type WeddingsDetailPageId} from "@content/weddingsPages";
import type {CaptureSlots} from "../../../shared/media/captureSlot";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {sampleHref} from "../model/weddingsDetailModel";
import {BrowserShot, PhoneShot, Points, weddingScreens, type Screens} from "./sections/weddingsParts";
import {WeddingsMorePages} from "./sections/WeddingsMorePages";

/** The chapters' grounds, in turn, so each reads as its own band. */
const grounds: readonly CatchSurfaceProps["color"][] = [undefined, "tile"];

/** One chapter: its words and points beside its screen, or the points take the second column when it has none. */
function Chapter({chapter, index, screens}: {chapter: WeddingsDetailChapter; index: number; screens: Screens}) {
  const titleId = `weddings-${chapter.id}-title`;
  const {screen, sample} = chapter;
  const points = chapter.points.length > 0 ? <Points points={chapter.points} /> : null;
  return (
    <CatchSurface aria-labelledby={titleId} as="section" block="band" color={grounds[index % grounds.length]} id={chapter.id}>
      <CatchStack align={screen ? "center" : "start"} collapseBelow="expanded" direction="row" equal gap={48}>
        <CatchStack gap={20}>
          <CatchText tone="info" variant="label-kicker">{chapter.kicker}</CatchText>
          <CatchText as="h2" id={titleId} variant="display-lg">{chapter.title}</CatchText>
          <CatchText variant="body-lead">{chapter.body}</CatchText>
          {screen ? points : null}
          {sample ? (
            <CatchStack align="start"><CatchButton href={sampleHref(sample.view)} label={sample.label} trailingIcon="forward" variant="secondary" /></CatchStack>
          ) : null}
        </CatchStack>
        {screen ? screen.address ?
          <BrowserShot address={screen.address} caption={screen.caption} screens={screens} slot={screen.slot} /> :
          <PhoneShot screen={{slot: screen.slot, caption: screen.caption}} screens={screens} /> : points}
      </CatchStack>
    </CatchSurface>
  );
}

/**
 * A page under Catch for weddings (/weddings/guests/, /weddings/hotels-and-transport/,
 * /weddings/on-the-day/, /weddings/privacy/): the head, its chapters, the other
 * pages with the sample wedding, and the call to set a wedding up. The words
 * are weddingsPages.ts's, and claim only what runs.
 */
export function WeddingsDetailPage({page: id, captures}: {page: WeddingsDetailPageId; captures: CaptureSlots}) {
  const page = weddingsDetailPages[id];
  const screens = weddingScreens(captures);
  return (
    <CatchRoot format="nightsOut" theme="day">
      <PublicSiteHeader breadcrumbs={{links: [{label: copy.overview, href: copy.overviewPath}], current: page.name}} variant="host" />
      <WebsitePageMain id="top">
        <CatchSurface aria-labelledby="weddings-detail-title" as="section" block="band" color="dinner">
          <CatchStack gap={20}>
            <CatchText variant="label-kicker">{page.name}</CatchText>
            <CatchText as="h1" id="weddings-detail-title" variant="display-hero">{page.title}</CatchText>
            <CatchText variant="body-lead">{page.lead}</CatchText>
            <CatchStack direction="row" gap={8} wrap>
              <CatchButton href={copy.applyHref} label={copy.apply} />
              <CatchButton href={sampleHref(page.sample.view)} label={page.sample.label} variant="secondary" />
            </CatchStack>
          </CatchStack>
        </CatchSurface>
        {page.chapters.map((chapter, index) => <Chapter chapter={chapter} index={index} key={chapter.id} screens={screens} />)}
        <WeddingsMorePages current={id} />
        <CatchCtaSection actions={[{label: copy.setUpTitle, href: copy.applyHref}]} ground="indigo" lead={copy.setUpLead} title={copy.setUpTitle} />
      </WebsitePageMain>
      <PublicSiteFooter tagline={weddingsCopy.foot.body} variant="host" wordmark={weddingsCopy.foot.title} />
    </CatchRoot>
  );
}
