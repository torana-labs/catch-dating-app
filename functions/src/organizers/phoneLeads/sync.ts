/* eslint-disable max-len */
import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {listingSuppressionHmacKey} from "../../listingSuppressions/registry";
import {anySourceEnabled, type PhoneLeadSource, type ShadowProfilePolicy} from "./policy";
import {normalizeEmail, normalizePhone} from "./identityKeys";
import {applyPhoneLeadChange, identityLeadId, type PhoneLeadWriter} from "./store";
import {isStaleSourceEvent, sourceVersionOf, type SourceVersion} from "../../shared/sourceVersion";

// The index is fed from the records phones and emails already arrive in, so
// no front door changes: a trigger reads the record before and after each
// write and moves that record's entries. Each trigger returns at once while
// every source is off.

type Data = FirebaseFirestore.DocumentData | undefined;

export interface IdentityObservation {
  organizerId: string;
  source: PhoneLeadSource;
  /** Identity keys (identityKeys.ts): phone:<E.164> or email:<address>. */
  keys: string[];
}

/**
 * Identity keys a sales contact relationship holds for its organizer: its
 * phone and email endpoints, verified ones as sales_crm_verified, the rest as
 * staff_entered. A phone without its country code is left out, as before.
 * @return {IdentityObservation[]} One observation per source.
 */
export function salesRelationshipKeys(data: Data): IdentityObservation[] {
  const organizerId = typeof data?.organizerId === "string" ? data.organizerId : null;
  if (!organizerId) return [];
  const endpoints: Array<Record<string, unknown>> = Array.isArray(data?.endpoints) ? data.endpoints : [];
  const keys = (verified: boolean) => [...new Set(endpoints
    .filter((item) => (item?.verificationStatus === "verified") === verified)
    .map((item) => {
      if (item?.kind === "phone") {
        const number = normalizePhone(item.value);
        return number ? `phone:${number}` : null;
      }
      if (item?.kind === "email") {
        const address = normalizeEmail(item.value);
        return address ? `email:${address}` : null;
      }
      return null;
    })
    .filter((key): key is string => key !== null))];
  return [
    {organizerId, source: "sales_crm_verified", keys: keys(true)},
    {organizerId, source: "staff_entered", keys: keys(false)},
  ];
}

/**
 * Applies the difference between two views of one record.
 * @return {Promise<number>} Lead documents written.
 */
export async function syncObservations(db: FirebaseFirestore.Firestore,
  before: IdentityObservation[], after: IdentityObservation[], now: Date,
  options: {hash?: (key: string) => Promise<string | null>;
    policy?: ShadowProfilePolicy; writer?: PhoneLeadWriter} = {}
): Promise<number> {
  const hash = options.hash ?? ((key: string) => identityLeadId(key));
  const keyOf = (item: IdentityObservation) => `${item.source}\u0000${item.organizerId}`;
  const groups = new Map<string, {organizerId: string; source: PhoneLeadSource;
    before: string[]; after: string[]}>();
  for (const [side, list] of [["before", before], ["after", after]] as const) {
    for (const item of list) {
      const group = groups.get(keyOf(item)) ??
        {organizerId: item.organizerId, source: item.source, before: [], after: []};
      for (const key of item.keys) {
        const id = await hash(key);
        if (id) group[side].push(id);
      }
      groups.set(keyOf(item), group);
    }
  }
  let writes = 0;
  for (const group of groups.values()) {
    writes += await applyPhoneLeadChange(db, {organizerId: group.organizerId,
      source: group.source, now, policy: options.policy, writer: options.writer,
      change: {add: group.after, remove: group.before.filter((id) => !group.after.includes(id))}});
  }
  return writes;
}

/**
 * The trigger path (#2472): re-reads the relationship inside the transaction
 * that writes the leads and adds the keys it holds now, not the event's.
 * The event's before keys that it no longer holds are removed. An event
 * older than the relationship's current version is skipped, so deliveries in
 * any order end at its latest phones and emails.
 * @return {Promise<number | "stale">} Lead documents written, or stale.
 */
export async function syncRelationshipFromStore(db: FirebaseFirestore.Firestore,
  relationshipId: string, before: Data, eventVersion: SourceVersion | undefined, now: Date,
  options: {hash?: (key: string) => Promise<string | null>;
    policy?: ShadowProfilePolicy} = {}): Promise<number | "stale"> {
  const ref = db.collection("salesContactRelationships").doc(relationshipId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (isStaleSourceEvent(snap, eventVersion)) return "stale";
    return syncObservations(db, salesRelationshipKeys(before),
      salesRelationshipKeys(snap.exists ? snap.data() : undefined), now,
      {...options, writer: tx});
  });
}

// Retried: lead writes are merges of the re-read relationship, so a rerun
// lands on the same entries. A failure is logged (counts only) and rethrown.
export const onSalesRelationshipPhoneLeads = onDocumentWritten({
  document: "salesContactRelationships/{relationshipId}",
  secrets: [listingSuppressionHmacKey],
  retry: true,
}, async (event) => {
  if (!anySourceEnabled()) return;
  try {
    const writes = await syncRelationshipFromStore(admin.firestore(),
      event.params.relationshipId, event.data?.before.data(),
      sourceVersionOf(event.data?.after), new Date());
    if (writes !== "stale" && writes > 0) logger.info("Phone leads updated.", {from: "sales", writes});
  } catch (error) {
    // Counts only: never a phone, an email or a lead id.
    logger.error("Phone lead update failed.", {from: "sales",
      error: error instanceof Error ? error.message : String(error)});
    throw error;
  }
});
