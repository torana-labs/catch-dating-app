import * as crypto from "node:crypto";
import * as admin from "firebase-admin";
import type {OrganizerContactChannelStateDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateOrganizerContactChannelStateDocument} from
  "../../platform/generated/validators/organizerContactChannelStateDocument";

function sha256(value: crypto.BinaryLike): string {
  return crypto.createHash("sha256").update(value).digest("hex");
}

/** Organizer/contact endpoint suppression record id. */
export function organizerContactChannelStateId(
  organizerId: string,
  contactId: string
): string {
  return `occs_${sha256(`${organizerId}|${contactId}|whatsapp`)
    .slice(0, 48)}`;
}

function channelStateRef(db: FirebaseFirestore.Firestore,
  organizerId: string, contactId: string) {
  return db.collection("organizerContactChannelStates")
    .doc(organizerContactChannelStateId(organizerId, contactId));
}

/** Records an inbound WhatsApp message, and a STOP as the contact's opt-out. */
export async function recordInboundChannelState(
  db: FirebaseFirestore.Firestore,
  state: OrganizerContactChannelStateDocument | undefined,
  inbound: {
    organizerId: string;
    contactId: string;
    endpointHash: string;
    isStop: boolean;
    hasReply: boolean;
    occurredAt: FirebaseFirestore.Timestamp;
    now: FirebaseFirestore.Timestamp;
  }
): Promise<void> {
  const {organizerId, contactId, now} = inbound;
  await channelStateRef(db, organizerId, contactId).set({
    organizerId,
    contactId,
    channel: "whatsapp",
    endpointHash: inbound.endpointHash,
    suppressionStatus: inbound.isStop ? "optedOut" :
      state?.suppressionStatus ?? "none",
    suppressionSource: inbound.isStop ? "inboundStop" :
      state?.suppressionSource ?? null,
    adminSuppressed: state?.adminSuppressed ?? false,
    campaignAcceptedCount: state?.campaignAcceptedCount ?? 0,
    lastCampaignAcceptedAt: state?.lastCampaignAcceptedAt ?? null,
    lastInboundAt: inbound.occurredAt,
    lastReplyAt: inbound.hasReply ? inbound.occurredAt :
      state?.lastReplyAt ?? null,
    createdAt: state?.createdAt ?? now,
    updatedAt: now,
  }, {merge: false});
}

/**
 * Counts one accepted marketing send. Campaign and automation sends draw on
 * this one seven-day ledger per contact.
 */
export function stageMarketingSendAccepted(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  existing: OrganizerContactChannelStateDocument | undefined,
  send: {organizerId: string; contactId: string;
    endpointHash: OrganizerContactChannelStateDocument["endpointHash"] | null;
    now: FirebaseFirestore.Timestamp}
): void {
  const {organizerId, contactId, endpointHash, now} = send;
  tx.set(channelStateRef(db, organizerId, contactId), {
    organizerId,
    contactId,
    channel: "whatsapp",
    endpointHash,
    suppressionStatus: existing?.suppressionStatus ?? "none",
    suppressionSource: existing?.suppressionSource ?? null,
    adminSuppressed: existing?.adminSuppressed ?? false,
    campaignAcceptedCount: (existing?.campaignAcceptedCount ?? 0) + 1,
    lastCampaignAcceptedAt: now,
    lastInboundAt: existing?.lastInboundAt ?? null,
    lastReplyAt: existing?.lastReplyAt ?? null,
    createdAt: existing?.createdAt ?? now,
    updatedAt: now,
  }, {merge: false});
}

/** Reads the contact's channel state and counts one accepted send. */
export async function countMarketingSendAccepted(
  db: FirebaseFirestore.Firestore, organizerId: string, contactId: string,
  endpointHash: string, nowMillis: number
): Promise<void> {
  const now = admin.firestore.Timestamp.fromMillis(nowMillis);
  await db.runTransaction(async (tx) => {
    const existing = readRecordIfAny((await tx.get(
      channelStateRef(db, organizerId, contactId))),
    validateOrganizerContactChannelStateDocument);
    stageMarketingSendAccepted(tx, db, existing,
      {organizerId, contactId, endpointHash, now});
  });
}
