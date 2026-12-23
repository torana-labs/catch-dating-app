/**
 * How the guest pays for an offer, in the collection-method vocabulary every
 * payment moves onto (#2986). Cash is never an offer method: an offer always
 * asks the guest to pay before the event.
 */
export type OfferCollectionMethod =
  "providerCheckout" | "paymentLink" | "localTransfer";

const methods: readonly OfferCollectionMethod[] =
  ["providerCheckout", "paymentLink", "localTransfer"];

/**
 * Maps a stored `collectionMode` to its collection method. A personal
 * request is a per-offer override of the organizer's payment link, and
 * manual instructions are free-text local transfer details. Null or an
 * unknown mode has no method.
 */
export function collectionMethodForMode(
  mode: unknown): OfferCollectionMethod | null {
  switch (mode) {
  case "catchCheckout":
    return "providerCheckout";
  case "reusablePage":
  case "personalRequest":
    return "paymentLink";
  case "manualInstructions":
    return "localTransfer";
  default:
    return null;
  }
}

/**
 * The collection method an offer payment snapshot uses. A valid stored
 * `collectionMethod` wins; offers stored before it was written fall back to
 * their `collectionMode`.
 */
export function offerCollectionMethod(snapshot: {
  collectionMode?: unknown; collectionMethod?: unknown;
} | null | undefined): OfferCollectionMethod | null {
  if (!snapshot) return null;
  const stored = snapshot.collectionMethod;
  if (methods.includes(stored as OfferCollectionMethod)) {
    return stored as OfferCollectionMethod;
  }
  return collectionMethodForMode(snapshot.collectionMode);
}
