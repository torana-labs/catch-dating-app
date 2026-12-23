/* eslint-disable max-len */
import type {Firestore} from "firebase-admin/firestore";
import {marketForIdOrAlias} from "../locations/marketConfig";

// The organizers a new record is compared with: every organizer kept, in
// every city, whether or not its page is published. A listing in QA or draft,
// or an organizer created in the app with no page, is still the same
// organizer when a nomination or a Sales import names it again. The same
// Instagram account or link is the same organizer whichever city either
// record names, so the read is not limited to one city; the matcher weighs
// the city instead. The read is one bounded query that projects only the
// identity fields the matcher reads; contact, ownership and host fields never
// leave Firestore. Supply intake and Sales import matching both read it here.

export const ORGANIZER_INVENTORY_LIMIT = 1_000;

/** The organizer document fields the matcher reads (see organizerReferenceFromDocument). */
export const ORGANIZER_INVENTORY_FIELDS = ["name", "instagramHandle", "publicPage.slug", "publicPage.citySlug",
  "publicSources", "location", "archived", "status"] as const;

/** An organizer already kept, in the shape the organizer matcher reads. */
export interface OrganizerReference {
  organizerId: string;
  name: string | null;
  slug: string | null;
  markets: string[];
  instagramHandle: string | null;
  links: string[];
}

export interface OrganizerInventory {
  organizers: OrganizerReference[];
  /** The city the read was limited to; always null now that every city is read. */
  citySlug: string | null;
  limit: number;
  /** True when the cap was reached, so some organizers were not compared. */
  truncated: boolean;
}

/** The bounded, identity-only read for any trusted caller. */
export async function readOrganizerInventory(db: Firestore,
  toReference: (organizerId: string, document: unknown) => OrganizerReference,
  limit = ORGANIZER_INVENTORY_LIMIT): Promise<OrganizerInventory> {
  // One past the cap tells a complete read from a truncated one.
  const snapshot = await db.collection("organizers").select(...ORGANIZER_INVENTORY_FIELDS).limit(limit + 1).get();
  const docs = snapshot.docs.slice(0, limit).filter((doc) => !retired(doc.data()));
  return {
    organizers: docs.map((doc) => organizerReference(doc.id, doc.data(), toReference)),
    citySlug: null,
    limit,
    truncated: snapshot.docs.length > limit,
  };
}

/** One organizer document as the matcher compares it. */
export function organizerReference(organizerId: string, document: Record<string, unknown>,
  toReference: (organizerId: string, document: unknown) => OrganizerReference): OrganizerReference {
  return withCanonicalMarket(toReference(organizerId, document), document);
}

/** A retired organizer is never matched. */
export function retired(data: Record<string, unknown>): boolean {
  return data.archived === true || data.status === "archived";
}

/**
 * Pages name a city ("delhi"), records a market id ("in-dl-delhi-ncr") and
 * requests a market slug ("delhi-ncr"). The reference carries the market slug
 * the request uses, so the same city is never read as a different one.
 */
function withCanonicalMarket(reference: OrganizerReference, data: Record<string, unknown>): OrganizerReference {
  const page = data.publicPage as {citySlug?: unknown} | undefined;
  const market = [data.location, page?.citySlug].map((value) => typeof value === "string" ? marketForIdOrAlias(value) : null)
    .find((candidate) => candidate !== null);
  return market ? {...reference, markets: [market.slug]} : reference;
}
