import {useState} from "react";
import {CatchAdaptiveSheet, CatchButton, CatchMenu, CatchStack, CatchSurface, CatchText} from "@catch/web-ui";
import {foundingPlacesCopy} from "@content/foundingPlaces";
import {interpolateContent as fill} from "@content/interpolate";
import {trackSiteCtaClick} from "../../../shared/site/siteTracking";
import {useFoundingPlaces} from "../controllers/useFoundingPlaces";
import type {FoundingCity} from "../model/foundingPlaces";

const copy = foundingPlacesCopy.strip;

function placesOpen({open, placesLeft}: FoundingCity) {
  if (!open) return foundingPlacesCopy.city.full;
  return placesLeft === 1 ? foundingPlacesCopy.city.openOne : fill(foundingPlacesCopy.city.open, {count: placesLeft});
}

/**
 * The founding-host strip above a host page's header: how many places are
 * open in the visitor's city, what they give, another city's places, and the
 * way to one. It draws nothing while no city has a place. `href` is left out
 * on the page that already is the start.
 */
export function FoundingPlacesStrip({href, page}: {href?: string; page: string}) {
  const {choose, cities, city} = useFoundingPlaces();
  const [open, setOpen] = useState(false);
  if (!city) return null;
  return (
    <CatchSurface aria-label={copy.label} as="aside" block="band" color="ink" padding="sm">
      <CatchStack align="center" direction="row" gap={12} justify="between" wrap>
        <CatchText as="p" variant="body-small">
          <CatchText as="span" variant="label-action">
            {city.placesLeft === 1 ? fill(copy.leadOne, {city: city.label}) : fill(copy.lead, {count: city.placesLeft, city: city.label})}
          </CatchText>
          {" "}{fill(copy.body, {days: city.trialDays})}
        </CatchText>
        <CatchStack align="center" direction="row" gap={12}>
          {cities.length > 1 ? (
            <CatchAdaptiveSheet align="end" closeLabel={copy.close} onClose={() => setOpen(false)} open={open} title={copy.cities}
              trigger={<CatchButton label={copy.change} onPressed={() => setOpen(!open)} size="sm" trailingIcon="expand" variant="ghost" />}
              wide="dropdown" width={300}>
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
          {href ? (
            <CatchButton href={href} label={copy.action} onPressed={() => trackSiteCtaClick(`${page}_founding_places`, href)} size="sm" />
          ) : null}
        </CatchStack>
      </CatchStack>
    </CatchSurface>
  );
}
