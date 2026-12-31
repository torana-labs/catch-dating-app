import {createContext, useContext, useEffect, useMemo, useState} from "react";
import {cityChoiceEvent, readCityChoice, rememberCityChoice} from "../model/cityChoice";
import {noFoundingPlaces, shownFoundingCity, type FoundingCity, type FoundingPlaces} from "../model/foundingPlaces";

const FoundingPlacesContext = createContext<FoundingPlaces>(noFoundingPlaces);
/** Gives a host page the counts the server read. Without it the page makes no founding offer. */
export const FoundingPlacesProvider = FoundingPlacesContext.Provider;

export interface FoundingPlacesController {
  /** The city the strip names, or null while no city has a place. */
  readonly city: FoundingCity | null;
  /** The visitor's own city, chosen or suggested by the network, while it has a place: never another city standing in. */
  readonly ownCity: FoundingCity | null;
  /** Every city with a counter, open or full, in catalog order. */
  readonly cities: readonly FoundingCity[];
  /** Shows another city's places, and remembers it for the rest of the site. */
  readonly choose: (slug: string) => void;
}

/**
 * The page's founding places. The first render names the city the network
 * suggests, as the server drew it; a city the visitor chose before, anywhere
 * on the site, takes its place once the page wakes up.
 */
export function useFoundingPlaces(): FoundingPlacesController {
  const {cities, guess} = useContext(FoundingPlacesContext);
  const [wanted, setWanted] = useState(guess);
  useEffect(() => {
    if (!cities.length) return undefined;
    setWanted(readCityChoice()?.slug ?? guess);
    const follow = (event: Event) => setWanted((event as CustomEvent<string>).detail);
    window.addEventListener(cityChoiceEvent, follow);
    return () => window.removeEventListener(cityChoiceEvent, follow);
  }, [cities, guess]);
  return useMemo(() => ({
    city: shownFoundingCity(cities, wanted),
    ownCity: cities.find((city) => city.open && city.slug === wanted) ?? null,
    cities,
    choose: (slug: string) => {
      rememberCityChoice(slug, "picked");
      setWanted(slug);
    },
  }), [cities, wanted]);
}
