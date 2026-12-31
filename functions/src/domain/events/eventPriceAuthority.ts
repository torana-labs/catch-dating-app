import type {OrganizerDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {assertOrganizerCan} from
  "../../platform/access/organizerManagerAuthority";
import {canonicalJson} from "../formats/eventSetupPreferences/resolve";

/** An event's price, with any price rules beside it. */
export interface EventPrice {
  basePriceInPaise: number;
  cohortAdjustmentsInPaise?: unknown;
  demandPricingRules?: readonly unknown[];
  fillPricing?: unknown;
}

const rules = (price: EventPrice): string => canonicalJson([
  Object.entries((price.cohortAdjustmentsInPaise ?? {}) as object)
    .filter(([, value]) => value !== 0 && value != null).sort(),
  price.demandPricingRules ?? [],
  price.fillPricing ?? null,
]);

/**
 * Setting a price takes "money". A host who only has "events" may still make
 * a free event, use the organizer's usual price, or leave a price as it is.
 */
export function assertCanSetEventPrice(params: {
  organizer: OrganizerDocument;
  actorUid: string;
  next: EventPrice;
  /** The price the event already has; null for a new event. */
  current: EventPrice | null;
  /** The organizer's usual price, from its event defaults. */
  usualPriceMinor?: number | null;
}): void {
  const {next, current} = params;
  const same = (price: EventPrice) => rules(next) === rules(price) &&
    next.basePriceInPaise === price.basePriceInPaise;
  if (current ? same(current) : same({basePriceInPaise: 0})) return;
  if ((!current || current.basePriceInPaise === 0) &&
      typeof params.usualPriceMinor === "number" &&
      same({basePriceInPaise: params.usualPriceMinor})) return;
  assertOrganizerCan(params.organizer, params.actorUid, "money");
}
