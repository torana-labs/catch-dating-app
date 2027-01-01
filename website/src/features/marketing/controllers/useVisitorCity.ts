import {activeFeaturedCity, websiteCities} from "@content/markets";
import {useEffect, useState} from "react";
import {cityChoiceEvent, readCityChoice} from "../model/cityChoice";

/**
 * The city a page names for its visitor: the one they chose anywhere on the
 * site, or the market's featured city, which the server's HTML shows.
 */
export function useVisitorCity(): {readonly slug: string; readonly label: string} {
  const [slug, setSlug] = useState<string>(activeFeaturedCity.slug);
  useEffect(() => {
    setSlug(readCityChoice()?.slug ?? activeFeaturedCity.slug);
    const follow = (event: Event) => setSlug((event as CustomEvent<string>).detail);
    window.addEventListener(cityChoiceEvent, follow);
    return () => window.removeEventListener(cityChoiceEvent, follow);
  }, []);
  return websiteCities.find((city) => city.slug === slug) ?? activeFeaturedCity;
}
