/* firestore-index: organizerCampaignRecipients (
  organizerId:ASCENDING,
  endpointHash:ASCENDING,
  acceptedAt:DESCENDING
)
  firestore-index: organizerCampaigns (
  status:ASCENDING,
  leaseExpiresAt:ASCENDING
)
  firestore-index: organizerCampaigns (
  status:ASCENDING,
  updatedAt:ASCENDING
) */
import * as admin from "firebase-admin";
import * as crypto from "node:crypto";
import * as logger from "firebase-functions/logger";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import type {
  OrganizerCampaignDocument,
  OrganizerCampaignRecipientDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {OrganizerCampaignActionCallablePayload} from
  "../../platform/generated/organizerCampaignActionCallablePayload";
import type {OrganizerCampaignCallableResponse} from
  "../../platform/generated/organizerCampaignCallableResponse";
import {
  validateOrganizerCampaignActionCallablePayload,
} from "../../platform/generated/validators/organizerCampaignActionInput";
import {requireOrganizerManager} from "../../platform/access/organizerManagerAuthority";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {
  getOrganizerCampaignReportHandler,
} from "./organizerCampaigns";
import {
  CampaignDeliveryWorker,
  campaignMessageIdFor,
  campaignMessageType,
  campaignRouteId,
  markRecipientFailed,
} from "./campaignDeliveryWorker";
import {assertOutboundContentAllowed} from
  "./communications/outboundContentPolicy";
import {metaWhatsappAppId, metaWhatsappAppSecret, metaWhatsappConfigId} from
  "./organizerMessagingSetup";
import {
  MetaWhatsappProvider,
  OrganizerTokenStore,
  metaWhatsappGraphVersion,
} from "../../platform/delivery/organizerWhatsappProvider";
import type {ReadProgramGuestPhone} from "./programAudience";
import {quietUntil} from "../../platform/messaging/quietHours";
import {errorFacts} from "../../platform/callables/errorFacts";

const campaignLeaseMillis = 3 * 60 * 1000;
const dispatchPageSize = 100;
/** How far one run reads past people who are asleep: 2,000 rows. */
const maxPendingPages = 20;
const recoveryPageSize = 100;

export interface DispatcherDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  tokenStore: OrganizerTokenStore;
  provider: () => MetaWhatsappProvider;
  /** Programmes: a programme guest's current phone. */
  readProgramGuestPhone: ReadProgramGuestPhone;
  now: () => FirebaseFirestore.Timestamp;
}

export const campaignDispatchPlatformDeps:
Omit<DispatcherDeps, "readProgramGuestPhone"> = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  tokenStore: new OrganizerTokenStore(),
  provider: () =>
    new MetaWhatsappProvider({
      appId: metaWhatsappAppId.value(),
      appSecret: metaWhatsappAppSecret.value(),
      configId: metaWhatsappConfigId.value(),
      graphVersion: metaWhatsappGraphVersion.value(),
    }),
  now: () => admin.firestore.Timestamp.now(),
};

export async function dispatchOrganizerCampaignHandler(
  request: CallableRequest<unknown>,
  deps: DispatcherDeps,
): Promise<OrganizerCampaignCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<OrganizerCampaignActionCallablePayload>(
    request,
    validateOrganizerCampaignActionCallablePayload,
    normalizePayload,
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "dispatchOrganizerCampaign");
  await requireOrganizerManager({
    db,
    organizerId: data.organizerId,
    actorUid,
    need: "messages",
  });
  await dispatchCampaign({
    db,
    organizerId: data.organizerId,
    campaignId: data.campaignId,
    expectedRevision: data.expectedRevision ?? null,
    deps,
  });
  return getOrganizerCampaignReportHandler(request, deps);
}

/**
 * Campaign orchestration: claim the campaign lease, then drive each frozen
 * recipient row through the shared delivery core. Per-recipient authority
 * rechecks, single-executor claims, provider ambiguity, and receipt
 * reconciliation all live in `CampaignDeliveryWorker` / the outbox — this
 * function only owns campaign-level scheduling and report finalization.
 */
export async function dispatchCampaign(params: {
  db: FirebaseFirestore.Firestore;
  organizerId: string;
  campaignId: string;
  expectedRevision: number | null;
  deps: DispatcherDeps;
}): Promise<void> {
  const leaseOwner = `campaign-${crypto.randomUUID()}`;
  const campaignRef = params.db
    .collection("organizerCampaigns")
    .doc(params.campaignId);
  const now = params.deps.now();
  await params.db.runTransaction(async (tx) => {
    const snapshot = await tx.get(campaignRef);
    const campaign = snapshot.data() as OrganizerCampaignDocument | undefined;
    if (!campaign || campaign.organizerId !== params.organizerId) {
      throw new HttpsError("not-found",
        "We couldn't find that campaign. It may have been removed.");
    }
    assertOutboundContentAllowed(
      Object.values(campaign.templateVariables),
      "A WhatsApp template value contains language that cannot be delivered.",
    );
    if (
      params.expectedRevision !== null &&
      campaign.revision !== params.expectedRevision
    ) {
      throw new HttpsError(
        "aborted",
        "Campaign changed. Refresh before sending.",
      );
    }
    // "blocked" re-enters here deliberately: it is the state a campaign
    // lands in when rows are still pending/sending after a pass, and a
    // re-run is exactly how interrupted or unknown-outcome rows converge.
    if (
      !["approved", "scheduled", "resolving", "sending", "blocked"].includes(
        campaign.status,
      )
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Campaign is not approved for delivery.",
      );
    }
    if (
      campaign.scheduledAt &&
      campaign.scheduledAt.toMillis() > now.toMillis()
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Campaign is scheduled for a future time.",
      );
    }
    if (
      campaign.leaseExpiresAt &&
      campaign.leaseExpiresAt.toMillis() > now.toMillis()
    ) {
      return;
    }
    tx.update(campaignRef, {
      status: "resolving",
      dispatchedAt: campaign.dispatchedAt ?? now,
      leaseOwner,
      leaseExpiresAt: admin.firestore.Timestamp.fromMillis(
        now.toMillis() + campaignLeaseMillis,
      ),
      updatedAt: now,
      revision: campaign.revision + 1,
    });
  });
  const campaignSnap = await campaignRef.get();
  const campaign = campaignSnap.data() as
    | OrganizerCampaignDocument
    | undefined;
  if (!campaign || campaign.leaseOwner !== leaseOwner) return;
  const worker = new CampaignDeliveryWorker(
    params.db,
    params.deps.provider(),
    params.deps.tokenStore,
    params.deps.readProgramGuestPhone,
    () => params.deps.now().toMillis(),
  );
  const refreshLease = () =>
    campaignRef.update({
      leaseExpiresAt: admin.firestore.Timestamp.fromMillis(
        params.deps.now().toMillis() + campaignLeaseMillis,
      ),
      updatedAt: params.deps.now(),
    });
  // At night a person keeps their pending row until their own morning.
  const night: NightHold = {people: 0, until: null};
  const asleep = (recipient: OrganizerCampaignRecipientDocument) => {
    const until = quietUntil(campaignMessageType(campaignRouteId(campaign)),
      {phoneE164: recipient.endpointE164}, params.deps.now().toMillis());
    if (until === null) return false;
    night.people += 1;
    night.until = Math.min(until, night.until ?? until);
    return true;
  };
  // One run sends to a page of people, and reads past those asleep to find
  // them. Whoever it doesn't reach is left for the next run.
  let sent = 0;
  let after: string | null = null;
  for (let page = 0; page < maxPendingPages && sent < dispatchPageSize;
    page += 1) {
    let query = params.db
      .collection("organizerCampaignRecipients")
      .where("campaignId", "==", params.campaignId)
      .where("status", "==", "pending")
      .orderBy(admin.firestore.FieldPath.documentId())
      .limit(dispatchPageSize);
    if (after) query = query.startAfter(after);
    const recipients = (await query.get()).docs;
    for (const recipientDoc of recipients) {
      if (sent === dispatchPageSize) break;
      if (asleep(recipientDoc.data() as OrganizerCampaignRecipientDocument)) {
        continue;
      }
      sent += 1;
      await enqueueAndDispatch(worker, campaign,
        params.campaignId, recipientDoc.id)
        .catch((error) => {
          logger.error("Organizer campaign recipient dispatch failed", {
            organizerId: params.organizerId,
            campaignId: params.campaignId,
            recipientId: recipientDoc.id,
            error: errorFacts(error),
          });
        });
      await refreshLease();
    }
    if (recipients.length < dispatchPageSize) break;
    after = recipients[recipients.length - 1].id;
  }
  // Recovery: rows claimed by an interrupted executor sit `sending` with an
  // expired lease. The outbox record decides whether evidence, a retry, or
  // a terminal failure applies — never a blind resend.
  const stalled = await params.db
    .collection("organizerCampaignRecipients")
    .where("campaignId", "==", params.campaignId)
    .where("status", "==", "sending")
    .orderBy(admin.firestore.FieldPath.documentId())
    .limit(recoveryPageSize)
    .get();
  for (const recipientDoc of stalled.docs) {
    const recipient = recipientDoc.data() as
      OrganizerCampaignRecipientDocument;
    if (
      recipient.leaseExpiresAt &&
      recipient.leaseExpiresAt.toMillis() > params.deps.now().toMillis()
    ) {
      continue;
    }
    const messageId = campaignMessageIdFor(
      params.organizerId, params.campaignId, recipientDoc.id);
    const record = await worker.get(messageId);
    if (!record) {
      // A `sending` row with no outbox record predates the durable path;
      // nothing can prove whether the provider was reached — fail closed.
      await markRecipientFailed(params.db, params.campaignId,
        recipientDoc.id, null, "unknown", params.deps.now().toMillis());
      continue;
    }
    // A row WhatsApp may already have is only checked on. Any other may go
    // out again, and that would ring.
    const last = record.attempts.at(-1)?.state.kind;
    if (!["unknown", "accepted", "delivered", "read"].includes(last ?? "") &&
        asleep(recipient)) continue;
    await worker.dispatch(messageId).catch((error) =>
      logger.error("Organizer campaign recovery dispatch failed", {
        organizerId: params.organizerId,
        campaignId: params.campaignId,
        recipientId: recipientDoc.id,
        error: errorFacts(error),
      }));
    await refreshLease();
  }
  await finishDispatch(
    params.db,
    params.campaignId,
    (current) => current.leaseOwner === leaseOwner,
    params.deps.now(),
    night,
  );
}

async function enqueueAndDispatch(
  worker: CampaignDeliveryWorker,
  campaign: OrganizerCampaignDocument,
  campaignId: string,
  recipientId: string,
) {
  const messageId = await worker.enqueueRecipient({
    campaign, campaignId, recipientId,
  });
  return worker.dispatch(messageId);
}

/** The people one run found asleep, and the first of their mornings. */
interface NightHold {
  people: number;
  until: number | null;
}

/**
 * Settle a campaign from its recipient rows: `scheduled` for the morning when
 * everyone left is asleep, `blocked` while any row is still pending or sending,
 * otherwise terminal. `owns` re-checks, inside the
 * transaction, that the caller still controls the campaign.
 */
async function finishDispatch(
  db: FirebaseFirestore.Firestore,
  campaignId: string,
  owns: (campaign: OrganizerCampaignDocument) => boolean,
  now: FirebaseFirestore.Timestamp,
  night: NightHold = {people: 0, until: null},
): Promise<void> {
  const [pending, failed] = await Promise.all([
    db
      .collection("organizerCampaignRecipients")
      .where("campaignId", "==", campaignId)
      .where("status", "in", ["pending", "sending"])
      .count()
      .get(),
    db
      .collection("organizerCampaignRecipients")
      .where("campaignId", "==", campaignId)
      .where("status", "==", "failed")
      .count()
      .get(),
  ]);
  const campaignRef = db.collection("organizerCampaigns").doc(campaignId);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(campaignRef);
    const campaign = snap.data() as OrganizerCampaignDocument | undefined;
    if (!campaign || !owns(campaign)) return;
    const remaining = pending.data().count;
    const held = remaining === night.people ? night.until : null;
    tx.update(campaignRef, {
      ...(held === null ? {} : {scheduledAt:
        admin.firestore.Timestamp.fromMillis(held)}),
      status:
        remaining > 0 ?
          held === null ? "blocked" : "scheduled" :
          failed.data().count > 0 ?
            "partiallyFailed" :
            "completed",
      completedAt: remaining > 0 ? null : now,
      leaseOwner: null,
      leaseExpiresAt: null,
      updatedAt: now,
      revision: campaign.revision + 1,
    });
  });
}

function normalizePayload(data: unknown): unknown {
  if (typeof data !== "object" || data === null || Array.isArray(data)) {
    return data;
  }
  return Object.fromEntries(
    Object.entries(data as Record<string, unknown>).map(([key, value]) => [
      key,
      typeof value === "string" ? value.trim() : value,
    ]),
  );
}

const scheduledPassSize = 10;

/**
 * One scheduler pass: due scheduled campaigns, campaigns whose dispatch lease
 * lapsed mid-pass, and blocked campaigns.
 *
 * Blocked campaigns are read oldest `updatedAt` first, and every one examined
 * leaves the front of that order: a re-dispatch rewrites `updatedAt`, and a
 * drained one (no pending or sending rows left) settles to its terminal
 * status. So a page of blocked campaigns can never pin the same slots pass
 * after pass, and every blocked campaign is eventually examined.
 */
export async function dispatchDueOrganizerCampaigns(
  deps: DispatcherDeps,
): Promise<void> {
  const db = deps.firestore();
  const now = deps.now();
  const [scheduled, stalled, blocked] = await Promise.all([
    db
      .collection("organizerCampaigns")
      .where("status", "==", "scheduled")
      .where("scheduledAt", "<=", now)
      .orderBy("scheduledAt")
      .limit(scheduledPassSize)
      .get(),
    // Interrupted passes leave resolving/sending campaigns behind an
    // expired lease; re-running them is how stalled recipients and
    // pending rows converge.
    db
      .collection("organizerCampaigns")
      .where("status", "in", ["resolving", "sending"])
      .where("leaseExpiresAt", "<=", now)
      .orderBy("leaseExpiresAt")
      .limit(scheduledPassSize)
      .get(),
    // "blocked" clears its lease at finishDispatch; rows still pending or
    // sending (including unknown provider outcomes awaiting evidence)
    // get re-driven here instead of parking forever.
    db
      .collection("organizerCampaigns")
      .where("status", "==", "blocked")
      .orderBy("updatedAt")
      .limit(scheduledPassSize)
      .get(),
  ]);
  const retryableBlocked = [];
  for (const doc of blocked.docs) {
    const remaining = await db
      .collection("organizerCampaignRecipients")
      .where("campaignId", "==", doc.id)
      .where("status", "in", ["pending", "sending"])
      .count()
      .get();
    if (remaining.data().count > 0) {
      retryableBlocked.push(doc);
      continue;
    }
    // Every row reached a terminal status after the last pass (receipts,
    // recovery). Settle it now, or it would hold a slot forever.
    await finishDispatch(
      db,
      doc.id,
      (current) => current.status === "blocked" && current.leaseOwner === null,
      now,
    ).catch((error) =>
      logger.error("Drained blocked organizer campaign settle failed", {
        campaignId: doc.id,
        error: errorFacts(error),
      }));
  }
  for (const doc of [
    ...scheduled.docs,
    ...stalled.docs,
    ...retryableBlocked,
  ]) {
    const campaign = doc.data() as OrganizerCampaignDocument;
    await dispatchCampaign({
      db,
      organizerId: campaign.organizerId,
      campaignId: doc.id,
      expectedRevision: null,
      deps,
    }).catch((error) =>
      logger.error("Scheduled organizer campaign dispatch failed", {
        campaignId: doc.id,
        organizerId: campaign.organizerId,
        error: errorFacts(error),
      }),
    );
  }
}
