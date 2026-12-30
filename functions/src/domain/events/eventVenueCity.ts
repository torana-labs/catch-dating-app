import {canonicalMarkets, CanonicalMarket, marketForIdOrAlias} from
  "../../platform/locations/marketConfig";

/**
 * How far from a city's centre a venue still counts as that city. It takes in
 * a metro's suburbs and stays well short of the next listed city.
 */
const cityRadiusKm = 80;
const earthRadiusKm = 6371;

export interface EventVenueCity {
  eventCityId: string;
  eventMarketId: string;
}

/**
 * The city a mapped venue is in, when that is not the city the event already
 * carries. An event starts in its organizer's city, so a venue picked in
 * another one has to correct it. Only a city in the same country is
 * returned: another country would also change the event's currency and
 * clock, which stay the host's decision. Null keeps the event's city.
 */
export function eventCityForVenue(
  event: {eventMarketId?: string | null},
  venue: {latitude?: number | null; longitude?: number | null} |
    null | undefined
): EventVenueCity | null {
  const current = marketForIdOrAlias(event.eventMarketId);
  const {latitude, longitude} = venue ?? {};
  if (!current || typeof latitude !== "number" ||
      typeof longitude !== "number" || !Number.isFinite(latitude) ||
      !Number.isFinite(longitude)) return null;
  const nearest = nearestCity(latitude, longitude);
  if (!nearest || nearest.marketId === current.marketId ||
      nearest.countryIsoCode !== current.countryIsoCode ||
      nearest.timeZone !== current.timeZone) return null;
  return {eventCityId: nearest.cityId, eventMarketId: nearest.marketId};
}

function nearestCity(latitude: number, longitude: number):
  CanonicalMarket | null {
  let best: CanonicalMarket | null = null;
  let bestKm = cityRadiusKm;
  for (const market of canonicalMarkets) {
    if (!market.eventCreatable) continue;
    const km = distanceKm(latitude, longitude, market);
    if (km <= bestKm) {
      best = market;
      bestKm = km;
    }
  }
  return best;
}

function distanceKm(latitude: number, longitude: number,
  to: {latitude: number; longitude: number}): number {
  const radians = (degrees: number) => degrees * Math.PI / 180;
  const half = Math.sin(radians(to.latitude - latitude) / 2) ** 2 +
    Math.cos(radians(latitude)) * Math.cos(radians(to.latitude)) *
    Math.sin(radians(to.longitude - longitude) / 2) ** 2;
  return 2 * earthRadiusKm * Math.asin(Math.min(1, Math.sqrt(half)));
}
