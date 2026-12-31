import {useState} from "react";
import {CatchAdaptiveSheet, CatchMenu, CatchOfferBar, CatchOfferBarChoice, useCatchAdaptiveSheetAnchor} from "@catch/web-ui";
import {foundingPlacesCopy} from "@content/foundingPlaces";
import {interpolateContent as fill} from "@content/interpolate";
import {hostPricingFacts} from "@content/pricing";
import {trackSiteCtaClick} from "../../../shared/site/siteTracking";
import {useFoundingPlaces} from "../controllers/useFoundingPlaces";
import type {FoundingCity} from "../model/foundingPlaces";

const copy = foundingPlacesCopy.strip;

function placesOpen({open, placesLeft}: FoundingCity) {
  if (!open) return foundingPlacesCopy.city.full;
  return placesLeft === 1 ? foundingPlacesCopy.city.openOne : fill(foundingPlacesCopy.city.open, {count: placesLeft});
}

/**
 * The founding-host strip above a host page's header: what a founding host
 * gets in the visitor's city, the places left there, and the way to one. The
 * city's name opens the other cities. It draws nothing while no city has a
 * place. `href` is left out on the page that already is the start.
 */
export function FoundingPlacesStrip({href, page}: {href?: string; page: string}) {
  const {choose, cities, city} = useFoundingPlaces();
  const [open, setOpen] = useState(false);
  const {anchor, wrap} = useCatchAdaptiveSheetAnchor();
  if (!city) return null;
  const {trialDays} = hostPricingFacts;
  const several = cities.length > 1;
  return (
    <>
      <CatchOfferBar
        action={href ? {href, label: copy.action, onPressed: () => trackSiteCtaClick(`${page}_founding_places`, href)} : undefined}
        label={copy.label}
        lead={<>{copy.lead} {several ? wrap(
          <CatchOfferBarChoice label={copy.change} onPressed={() => setOpen(!open)} open={open} value={city.label} />,
        ) : city.label}</>}
        note={fill(copy.left, {count: city.placesLeft, cap: city.cap})}
      >
        {city.trialDays > trialDays ? fill(copy.body, {days: city.trialDays, trialDays}) : fill(copy.bodyAlone, {days: city.trialDays})}
      </CatchOfferBar>
      {several ? (
        <CatchAdaptiveSheet anchor={anchor} closeLabel={copy.close} onClose={() => setOpen(false)} open={open} title={copy.cities} wide="dropdown" width={300}>
          <CatchMenu
            items={cities.map((item) => ({
              value: item.slug, label: item.label, sublabel: placesOpen(item), selected: item.slug === city.slug,
              enabled: item.open, variant: "choice" as const,
            }))}
            label={copy.cities}
            onSelected={(slug) => {
              setOpen(false);
              choose(slug);
            }}
          />
        </CatchAdaptiveSheet>
      ) : null}
    </>
  );
}
