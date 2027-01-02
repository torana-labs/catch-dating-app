import {
  CatchAppCaptureImage,
  type CatchBandGround,
  CatchBandHeader,
  CatchCardGrid,
  CatchErrorState,
  CatchFaqSection,
  CatchFeatureTile,
  CatchHeroSection,
  CatchRoot,
  CatchScreenPreview,
  CatchSplitSection,
  CatchStack,
  CatchSurface,
} from "@catch/web-ui";
import {explorePageCopy} from "@content/explorePage";
import {useNavigate} from "react-router";
import {captureSlot, type CaptureSlots} from "../../../shared/media/captureSlot";
import type {HomeCatalog} from "../../home/model/homeTypes";
import {CitySiteChrome} from "../../home/ui/sections/cityChrome";
import {CityAlertsCapture} from "./CityAlertsCapture";
import {DiscoveryDock} from "./DiscoveryDock";
import {planGridItems} from "../model/discoveryCards";
import {newcomerPlansAnchor, useNewToCityPageController, type NewToCityPageController} from "../controllers/useNewToCityPageController";

type Page = NewToCityPageController;
// The board's first month runs through the run, quiz, supper and courts accents.
const monthGrounds: readonly CatchBandGround[] = ["coral", "yellow", "pink", "mint"];

/** The pink hero, with a real plan from the list as the board's tilted card. */
function NewToCityHero({page}: {page: Page}) {
  const {card} = page.hero;
  return (
    <CatchHeroSection
      actions={page.hero.actions}
      ground="pink"
      kicker={page.hero.kicker}
      lead={page.hero.lead}
      media={card ? (
        <CatchScreenPreview cover={card.photo ?? undefined} kind="card" label={card.label} poster={card.poster} rows={[{title: card.price}]}
          semanticsLabel={`${card.title}. ${card.subtitle}`} subtitle={card.subtitle} tilt="right" title={card.title} />
      ) : undefined}
      title={page.hero.title}
    />
  );
}

/** "What happens when you walk in alone": three tiles on the ink panel. */
function NewToCityAlone({page}: {page: Page}) {
  return (
    <CatchSurface aria-labelledby="new-to-city-alone" as="section" block="band" color="ink">
      <CatchStack gap={24}>
        <CatchBandHeader ground="ink" kicker={page.alone.kicker} kickerAccent="yellow" size="section" title={page.alone.title} titleId="new-to-city-alone" />
        <CatchStack columns={3}>
          {page.alone.items.map((item) => <CatchFeatureTile body={item.body} ground="ink" key={item.title} title={item.title} />)}
        </CatchStack>
      </CatchStack>
    </CatchSurface>
  );
}

/** "A first month in {city}": four weeks, each on its format's accent, under a centered header. */
function NewToCityMonth({page}: {page: Page}) {
  return (
    <CatchSurface aria-labelledby="new-to-city-month" as="section" block="band">
      <CatchStack gap={24}>
        <CatchBandHeader align="center" kicker={page.month.kicker} kickerAccent="indigo" size="section" title={page.month.title} titleId="new-to-city-month" />
        <CatchStack columns={4}>
          {page.month.items.map((item, index) => (
            <CatchFeatureTile body={item.body} ground={monthGrounds[index % monthGrounds.length]} key={item.label} kicker={item.label} title={item.title} />
          ))}
        </CatchStack>
      </CatchStack>
    </CatchSurface>
  );
}

/**
 * The new-to-the-city page (/new-to-<city>/, the PlaybookNewToCity board):
 * the pink hero, this week's newcomer plans, the areas plans are in, walking in alone on ink, a
 * first month, why the hosts can be trusted on the tint panel, the
 * questions, the pink WhatsApp band (in the plans' place while the city has none) beside the city's What's on page in
 * Safari, the footer and the phone action bar. It arranges
 * library parts and binds the controller (D18).
 */
function NewToCityPageSections({captures, page}: {captures: CaptureSlots; page: Page}) {
  const whatsOn = captureSlot(captures, "guest-web-whats-on");
  const {notify} = page;
  return (
    <CitySiteChrome cities={page.cities} city={page.city} discovery={page.discovery} dock={<DiscoveryDock href={page.dock.href} label={page.dock.label} message={page.notify.message} />}
      exploreHref={page.exploreHref} onChooseCity={page.chooseCity} showWhatsOn={page.showWhatsOn}>
      <NewToCityHero page={page} />
      {page.empty ? (
        // The sign-up takes the plans' place, so its picture of a full What's on page stays out.
        <CityAlertsCapture ground="paper" interests={notify.interests} kicker={notify.kicker} place={notify.place} title={notify.title} />
      ) : page.unavailable ? (
        <CatchSurface aria-label={page.plans.title} as="section" block="band" id={newcomerPlansAnchor}>
          <CatchErrorState message={explorePageCopy.unavailableBody} mode="inline" onRetry={() => window.location.reload()}
            retryLabel={explorePageCopy.retry} title={explorePageCopy.unavailable} />
        </CatchSurface>
      ) : (
        <CatchCardGrid
          actions={[{label: page.plans.seeAll.label, href: page.plans.seeAll.href, variant: "secondary"}]}
          empty={page.plans.empty}
          id={newcomerPlansAnchor}
          items={planGridItems(page.plans.cards)}
          kicker={page.plans.kicker}
          kind="plan"
          lead={page.plans.lead}
          title={page.plans.title}
        />
      )}
      {page.areas ? (
        <CatchCardGrid chips={page.areas.links} items={[]} kicker={page.areas.kicker} kind="plan" title={page.areas.title} />
      ) : null}
      <NewToCityAlone page={page} />
      <NewToCityMonth page={page} />
      <CatchSplitSection
        actions={[{label: page.trust.action, href: page.trust.actionHref, variant: "secondary"}]}
        checks={page.trust.items}
        ground="paper"
        kicker={page.trust.kicker}
        kickerAccent="mint"
        lead={page.trust.lead}
        title={page.trust.title}
      />
      <CatchFaqSection items={page.faq.items} kicker={page.faq.kicker} title={page.faq.title} />
      {page.empty ? null : (
        <CityAlertsCapture ground="pink" interests={notify.interests} kicker={notify.kicker} place={notify.place} title={notify.title}
          media={whatsOn ? <CatchAppCaptureImage {...whatsOn} caption={undefined} size="md" /> : undefined} />
      )}
    </CitySiteChrome>
  );
}

/** The route: the selected city's catalog (matchDiscoveryRoute names the city). */
export function NewToCityPage({captures = {}, catalog}: {captures?: CaptureSlots; catalog: HomeCatalog}) {
  const navigate = useNavigate();
  const page = useNewToCityPageController(catalog, (href) => navigate(href));
  return <CatchRoot theme="day"><NewToCityPageSections captures={captures} page={page} /></CatchRoot>;
}
