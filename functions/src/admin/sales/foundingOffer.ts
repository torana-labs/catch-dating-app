import {
  foundingHostOffersCollection,
  foundingOfferStatus,
  organizerMarketValue,
} from "../../foundingHosts/foundingHostOffer";
import {marketForIdOrAlias} from "../../locations/marketConfig";
import {validateFoundingHostOfferDocument} from
  "../../shared/generated/validators/foundingHostOfferDocument";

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
