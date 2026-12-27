import {
  foundingHostOffersCollection,
  foundingOfferStatus,
  organizerMarketValue,
  placesLeft,
} from "../payments/foundingHosts/foundingHostOffer";
import {marketForIdOrAlias} from "../../platform/locations/marketConfig";
import {validateFoundingHostOfferDocument} from
  "../../platform/generated/validators/foundingHostOfferDocument";

/**
 * Whether the founding offer still has places in the organizer's market at
 * an instant. Copy that names the founding offer is used only while it does:
 * no market, no offer, or an offer that is sold out or closed all say no.
 * The count lives on foundingHostOffers/{marketId}; nothing copies it.
 * @param {FirebaseFirestore.Transaction} tx Transaction to read in.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {Record<string, unknown>|undefined} organizer Organizer document.
 * @param {string} now The instant to judge, ISO.
 * @return {Promise<boolean>} Whether places are left.
 */
export async function foundingPlacesOpen(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  organizer: Record<string, unknown> | undefined,
  now: string): Promise<boolean> {
  const market = organizer ?
    marketForIdOrAlias(organizerMarketValue(organizer)) : null;
  if (!market) return false;
  const offer = (await tx.get(db.collection(foundingHostOffersCollection)
    .doc(market.marketId))).data();
  if (!offer || !validateFoundingHostOfferDocument(offer) ||
      offer.marketId !== market.marketId) {
    return false;
  }
  return foundingOfferStatus(offer, Date.parse(now)) === "open";
}

export interface FoundingPlaces {
  marketId: string;
  city: string;
  status: "open" | "soldOut" | "closed";
  placesLeft: number;
}

/** Where the founding offer runs and what is left. A city not here has none. */
export async function foundingPlacesByCity(db: FirebaseFirestore.Firestore,
  now: string): Promise<FoundingPlaces[]> {
  const found = await db.collection(foundingHostOffersCollection)
    .limit(200).get();
  return found.docs.flatMap((doc) => {
    const offer = doc.data();
    const market = marketForIdOrAlias(doc.id);
    if (!market || !validateFoundingHostOfferDocument(offer)) return [];
    const status = foundingOfferStatus(offer, Date.parse(now));
    return [{marketId: market.marketId, city: market.cityLabel, status,
      placesLeft: status === "open" ? placesLeft(offer) : 0}];
  }).sort((a, b) => a.city.localeCompare(b.city));
}
