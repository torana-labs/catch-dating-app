import * as admin from "firebase-admin";
import {
  CallableRequest,
  HttpsError,
} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import {callableWithLimits} from "../../platform/callables/callable";
import {organizerManagers} from "../../platform/callables/policies";
import type {
  EventDocument,
  OrganizerAudienceSummaryDocument,
  OrganizerCampaignDocument,
  OrganizerCampaignRecipientDocument,
  OrganizerContactChannelStateDocument,
  OrganizerContactDocument,
  OrganizerContactTraitDocument,
  OrganizerMessageTemplateDocument,
  OrganizerProgramDocument,
  OrganizerSavedAudienceDocument,
  OrganizerSenderConnectionDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {OrganizerCampaignActionCallablePayload} from
  "../../platform/generated/organizerCampaignActionCallablePayload";
import type {OrganizerCampaignCallableResponse} from
  "../../platform/generated/organizerCampaignCallableResponse";
import type {UpsertOrganizerCampaignCallablePayload} from
  "../../platform/generated/upsertOrganizerCampaignCallablePayload";
import {
  validateOrganizerCampaignActionCallablePayload,
} from "../../platform/generated/validators/organizerCampaignActionInput";
import {
  validateUpsertOrganizerCampaignCallablePayload,
} from "../../platform/generated/validators/upsertOrganizerCampaignInput";
import {
  contactPermissionRef,
  readContactPermission,
  type ContactPermission,
} from "../../platform/contact/contactPermissions";
import {requireOrganizerManager} from "../../platform/access/organizerManagerAuthority";
import {checkRateLimit, RateLimitConfig} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {campaignInviteLinkRecords} from "../events/inviteLinkWrites";
import {INVITE_SITE_LINKS_ENABLED, inviteAddress, inviteAddressToken,
  inviteSiteLinkRequest, stageEventInviteLink} from
  "../events/inviteLinkStore";
import {issueLinks, type SiteLink} from "../../platform/links/siteLinks";
import {eventInviteToken} from "../events/inviteLinks";
import {broadcastFormDestination, broadcastFormLinkRequest, formLinkVariables,
  isFormLinkVariable} from "./broadcastFormLinks";
import {organizerWhatsappCampaignRoute} from
  "../../platform/delivery/communicationRoutes";
import {assertOutboundContentAllowed} from
  "./communications/outboundContentPolicy";
import {
  emptyCampaignAudienceCounts,
  emptyCampaignDeliveryCounts,
  organizerCampaignAudienceLimit,
  organizerCampaignId,
  organizerCampaignRecipientId,
} from "./organizerCampaignModel";
import {contactIdentitySuppression, contactReachSuppression} from
  "./contactSuppression";
import {hashEndpoint} from "../../platform/delivery/endpointHash";
import {
  effectiveOrganizerAudienceCoverage,
  resolveOrganizerAudienceCoverage,
} from "../audience/organizerAudienceCoverage";
import {
  resolveSavedAudienceRows,
  SavedAudienceEvaluationRow,
} from "../audience/organizerSavedAudiences";
import {organizerApplicationAccess} from "../forms/organizerApplicationAccess";
import type {ProgramAudienceRecipient, ReadProgramAudience} from
  "./programAudience";
import {organizerContactChannelStateId} from
  "../audience/contactChannelState";
import {hashCanonical} from "../../platform/records/canonicalHash";
import {isProgramEvent} from "../../platform/records/programEvents";


type CampaignBlocker = OrganizerCampaignCallableResponse["blockers"][number];
type ExclusionReason = OrganizerCampaignRecipientDocument["exclusionReason"];

interface CampaignReadDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
  now: () => FirebaseFirestore.Timestamp;
}

/** What drafting, previewing and approving need: the audience too. */
export interface CampaignDeps extends CampaignReadDeps {
  /** Programmes: who a programme selection reaches. */
  readProgramAudience: ReadProgramAudience;
  /** Overrides INVITE_SITE_LINKS_ENABLED; tests only. */
  siteLinks?: boolean;
}

export const campaignPlatformDeps: CampaignReadDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  now: () => admin.firestore.Timestamp.now(),
};

interface AudienceRow {
  // CRM contact id, or the programSelection recipientKey
  // ("guest:{id}"/"household:{id}") for program recipients.
  contactId: string;
  contact: OrganizerContactDocument | null;
  trait: OrganizerContactTraitDocument | null;
  permission: ContactPermission | null;
  channelState: OrganizerContactChannelStateDocument | null;
  eligibility: "eligible" | "excluded";
  exclusionReason: ExclusionReason;
  endpointHash: string | null;
  programRecipient?: ProgramAudienceRecipient;
}

interface CampaignContext {
  campaignId: string;
  campaign: OrganizerCampaignDocument;
  connection: OrganizerSenderConnectionDocument | null;
  template: OrganizerMessageTemplateDocument | null;
  event: EventDocument | null;
  /** The campaign's form is this organizer's and taking answers. */
  formOpen: boolean;
  summary: OrganizerAudienceSummaryDocument | null;
  savedAudience: OrganizerSavedAudienceDocument | null;
  savedAudienceChanged: boolean;
  audienceRows: AudienceRow[];
  audienceTooLarge: boolean;
}

export async function upsertOrganizerCampaignHandler(
  request: CallableRequest<unknown>,
  deps: CampaignDeps,
): Promise<OrganizerCampaignCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<UpsertOrganizerCampaignCallablePayload>(
    request,
    validateUpsertOrganizerCampaignCallablePayload,
    normalizePayload,
  );
  assertOutboundContentAllowed(
    Object.values(data.templateVariables),
    "A WhatsApp template value contains language that cannot be delivered.",
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "upsertOrganizerCampaign", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  await requireOrganizerManager({
    db,
    organizerId: data.organizerId,
    actorUid,
    need: "messages",
  });
  const recipientSource = data.recipientSource ?? null;
  const programSelection =
    recipientSource?.kind === "programSelection" ? recipientSource : null;
  if (programSelection) {
    if (!programSelection.programId) {
      throw new HttpsError("invalid-argument",
        "programSelection campaigns require a programId.");
    }
    if (data.savedAudienceId) {
      throw new HttpsError("invalid-argument",
        "savedAudienceId must be null for programSelection campaigns.");
    }
    if (data.eventId) {
      throw new HttpsError("invalid-argument",
        "Event invite links are CRM-contact bound; programSelection " +
        "campaigns cannot carry an eventId.");
    }
    if (data.formId) {
      throw new HttpsError("invalid-argument",
        "Messages to a program’s guests can’t link to a form yet.");
    }
  } else if (!data.savedAudienceId) {
    throw new HttpsError("invalid-argument",
      "Choose an audience.");
  }
  if (data.formId && data.eventId) {
    throw new HttpsError("invalid-argument",
      "A message can link to an event or a form, not both.");
  }
  const programId = programSelection?.programId ?? null;
  const campaignId =
    data.campaignId ??
    organizerCampaignId(data.organizerId, actorUid, data.requestId);
  const campaignRef = db.collection("organizerCampaigns").doc(campaignId);
  const savedAudienceRef = data.savedAudienceId ?
    db.collection("organizerSavedAudiences").doc(data.savedAudienceId) :
    null;
  const programRef = programId ?
    db.collection("organizerPrograms").doc(programId) :
    null;
  const now = deps.now();
  await db.runTransaction(async (tx) => {
    const [snapshot, savedAudienceSnap, programSnap] = await Promise.all([
      tx.get(campaignRef),
      savedAudienceRef ? tx.get(savedAudienceRef) : null,
      programRef ? tx.get(programRef) : null,
    ]);
    const existing = snapshot.data() as OrganizerCampaignDocument | undefined;
    const savedAudience = savedAudienceSnap?.data() as
      OrganizerSavedAudienceDocument | undefined;
    const program = programSnap?.data() as
      OrganizerProgramDocument | undefined;
    if (programSelection && (!program ||
        program.organizerId !== data.organizerId)) {
      throw new HttpsError(
        "failed-precondition",
        "Program not found for this organizer.",
      );
    }
    if (
      !programSelection &&
      (!savedAudience ||
        savedAudience.organizerId !== data.organizerId ||
        savedAudience.scope !== "organizerCrm" ||
        savedAudience.status !== "active")
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Choose an active saved customer audience.",
      );
    }
    if (existing && existing.organizerId !== data.organizerId) {
      throw new HttpsError("already-exists",
        "This message couldn’t be saved. Try again.");
    }
    if (existing && !["draft", "previewed"].includes(existing.status)) {
      throw new HttpsError(
        "failed-precondition",
        "This message is approved, so it can’t be changed.",
      );
    }
    if (
      existing &&
      data.expectedRevision !== null &&
      data.expectedRevision !== undefined &&
      existing.revision !== data.expectedRevision
    ) {
      throw new HttpsError(
        "aborted",
        "Campaign changed. Refresh before editing it.",
      );
    }
    const revision = (existing?.revision ?? 0) + 1;
    const scheduledAt =
      data.scheduledAtMillis === null || data.scheduledAtMillis === undefined ?
        null :
        admin.firestore.Timestamp.fromMillis(data.scheduledAtMillis);
    const normalizedSource = programSelection && programId ? {
      kind: "programSelection" as const,
      programId,
      functionIds: programSelection.functionIds?.length ?
        [...programSelection.functionIds] : null,
      rsvpStatuses: programSelection.rsvpStatuses?.length ?
        [...programSelection.rsvpStatuses] : null,
      householdDedupe: programSelection.householdDedupe ?? true,
    } : null;
    const content = {
      messageClass: data.messageClass,
      savedAudienceId: savedAudience?.audienceId ?? null,
      savedAudienceRevision: savedAudience?.revision ?? null,
      savedAudienceDefinitionHash: savedAudience?.definitionHash ?? null,
      recipientSource: normalizedSource,
      connectionId: data.connectionId,
      templateId: data.templateId,
      templateVariables: data.templateVariables,
      eventId: data.eventId ?? null,
      inviteDestinationKind: data.inviteDestinationKind ?? null,
      ...(data.formId ? {formId: data.formId} : {}),
      scheduledAtMillis: scheduledAt?.toMillis() ?? null,
    };
    const next: OrganizerCampaignDocument = {
      organizerId: data.organizerId,
      createdByUid: existing?.createdByUid ?? actorUid,
      messageClass: data.messageClass,
      channel: organizerWhatsappCampaignRoute.transport,
      status: "draft",
      name: data.name,
      segmentIds: [],
      recipientSource: normalizedSource,
      savedAudienceId: savedAudience?.audienceId ?? null,
      savedAudienceRevision: savedAudience?.revision ?? null,
      savedAudienceDefinitionHash: savedAudience?.definitionHash ?? null,
      connectionId: data.connectionId,
      templateId: data.templateId,
      templateVariables: data.templateVariables,
      eventId: data.eventId ?? null,
      inviteDestinationKind: data.inviteDestinationKind ?? null,
      formId: data.formId ?? null,
      scheduledAt,
      recipientSnapshotHash: null,
      contentHash: hashCanonical(content),
      audienceCounts: emptyCampaignAudienceCounts(),
      deliveryCounts: emptyCampaignDeliveryCounts(),
      revision,
      leaseOwner: null,
      leaseExpiresAt: null,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      approvedAt: null,
      dispatchedAt: null,
      completedAt: null,
      cancelledAt: null,
    };
    if (snapshot.exists) tx.set(campaignRef, next);
    else tx.create(campaignRef, next);
  });
  return campaignResponse(
    await campaignContext(db, data.organizerId, campaignId, deps.now(),
      deps.readProgramAudience),
    deps.now(),
  );
}

/** Validates a reusable draft without requiring a future recipient to exist. */
export async function validateAutomationCampaignRecipe(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  campaignId: string,
  expectedRevision: number,
  now: FirebaseFirestore.Timestamp,
): Promise<OrganizerCampaignDocument> {
  const context = await campaignContext(
    db,
    organizerId,
    campaignId,
    now,
    null,
  );
  const recipe = context.campaign;
  if (
    recipe.revision !== expectedRevision ||
    !recipe.savedAudienceId ||
    !["draft", "previewed"].includes(recipe.status) ||
    recipe.scheduledAt
  ) {
    throw new HttpsError(
      "failed-precondition",
      "This draft changed or was scheduled. Refresh and choose it again.",
    );
  }
  if (recipe.formId) {
    throw new HttpsError("failed-precondition",
      "An automation can’t send a message that links to a form yet.");
  }
  const blockers = campaignBlockers(context, now).filter(
    (value) => value !== "noReachableRecipients",
  );
  if (blockers.length) {
    throw new HttpsError(
      "failed-precondition",
      `Automation message needs attention: ${blockers.join(", ")}.`,
    );
  }
  assertOutboundContentAllowed(
    Object.values(recipe.templateVariables),
    "A message template value cannot be delivered.",
  );
  return recipe;
}

export async function previewOrganizerCampaignHandler(
  request: CallableRequest<unknown>,
  deps: CampaignDeps,
): Promise<OrganizerCampaignCallableResponse> {
  const {data, db} = await authorizeAction(
    request,
    "previewOrganizerCampaign",
    {maxRequests: 30, windowMs: 60 * 1000},
    deps,
  );
  const context = await campaignContext(
    db,
    data.organizerId,
    data.campaignId,
    deps.now(),
    deps.readProgramAudience,
  );
  assertExpectedRevision(context.campaign, data.expectedRevision ?? null);
  if (!["draft", "previewed"].includes(context.campaign.status)) {
    throw new HttpsError(
      "failed-precondition",
      "Approved campaigns cannot be previewed again.",
    );
  }
  if (
    context.campaign.savedAudienceId &&
    (!context.savedAudience || context.savedAudienceChanged)
  ) {
    throw new HttpsError(
      "failed-precondition",
      "Saved audience changed or was archived. Choose it again.",
    );
  }
  const counts = audienceCounts(context.audienceRows);
  const snapshotHash = campaignAudienceSnapshotHash(context.audienceRows);
  await db
    .collection("organizerCampaigns")
    .doc(data.campaignId)
    .update({
      status: "previewed",
      audienceCounts: counts,
      recipientSnapshotHash: snapshotHash,
      updatedAt: deps.now(),
      revision: admin.firestore.FieldValue.increment(1),
    });
  return campaignResponse(
    await campaignContext(db, data.organizerId, data.campaignId, deps.now(),
      deps.readProgramAudience),
    deps.now(),
  );
}

export async function approveOrganizerCampaignHandler(
  request: CallableRequest<unknown>,
  deps: CampaignDeps,
): Promise<OrganizerCampaignCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<OrganizerCampaignActionCallablePayload>(
    request,
    validateOrganizerCampaignActionCallablePayload,
    normalizePayload,
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "approveOrganizerCampaign", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  await requireOrganizerManager({
    db,
    organizerId: data.organizerId,
    actorUid,
    need: "messages",
  });
  const initial = await campaignContext(
    db,
    data.organizerId,
    data.campaignId,
    deps.now(),
    deps.readProgramAudience,
  );
  assertExpectedRevision(initial.campaign, data.expectedRevision ?? null);
  const blockers = campaignBlockers(initial, deps.now());
  if (initial.campaign.status !== "previewed" || blockers.length > 0) {
    throw new HttpsError(
      "failed-precondition",
      blockers.length > 0 ?
        "This message can’t be approved yet. Open it to see what is left " +
          "to fix." :
        "Preview this campaign before approval.",
      {blockers},
    );
  }
  const now = deps.now();
  const snapshotHash = campaignAudienceSnapshotHash(initial.audienceRows);
  if (initial.campaign.recipientSnapshotHash !== snapshotHash) {
    throw new HttpsError(
      "aborted",
      "Campaign audience changed after preview. Preview it again.",
    );
  }
  const recipientTokens = new Map(
    initial.audienceRows
      .filter(
        (row) => row.eligibility === "eligible" && initial.campaign.eventId,
      )
      .map((row) => [
        row.contactId,
        eventInviteToken(campaignInviteLinkId(data.campaignId, row.contactId)),
      ]),
  );
  const campaignRef = db.collection("organizerCampaigns").doc(data.campaignId);
  await db.runTransaction(async (tx) => {
    const savedAudienceRef = initial.campaign.savedAudienceId ?
      db.collection("organizerSavedAudiences")
        .doc(initial.campaign.savedAudienceId) : null;
    const isProgramSelection =
      initial.campaign.recipientSource?.kind === "programSelection";
    const refs = [
      campaignRef,
      db.collection("organizerAudienceSummaries").doc(data.organizerId),
      ...(savedAudienceRef ? [savedAudienceRef] : []),
      ...initial.audienceRows.flatMap((row) =>
        // Program rows carry no CRM identity to re-read.
        row.programRecipient ?
          [] :
          [
            db.collection("organizerContacts").doc(row.contactId),
            db.collection("organizerContactTraits").doc(row.contactId),
            ...(row.contact?.linkedUid ?
              [contactPermissionRef(db, row.contact.linkedUid,
                {kind: "organizer", organizerId: data.organizerId})] :
              []),
            db
              .collection("organizerContactChannelStates")
              .doc(organizerContactChannelStateId(
                data.organizerId,
                row.contactId,
              )),
          ],
      ),
    ];
    const attendeeHistorySnap = await tx.get(
      db.collection("eventAttendees")
        .where("organizerId", "==", data.organizerId)
        .limit(1),
    );
    const snapshots = await tx.getAll(...refs);
    const liveCampaign = snapshots[0].data() as
      | OrganizerCampaignDocument
      | undefined;
    const liveSummary = snapshots[1].data() as
      | OrganizerAudienceSummaryDocument
      | undefined;
    const liveSavedAudience = savedAudienceRef ?
      snapshots[2].data() as OrganizerSavedAudienceDocument | undefined :
      undefined;
    const rowSnapshotOffset = savedAudienceRef ? 3 : 2;
    const liveCoverage = effectiveOrganizerAudienceCoverage(
      liveSummary?.sourceCoverage,
      attendeeHistorySnap.size > 0,
    );
    if (
      !liveCampaign ||
      liveCampaign.organizerId !== data.organizerId ||
      liveCampaign.status !== "previewed" ||
      liveCampaign.revision !== initial.campaign.revision ||
      (savedAudienceRef && (
        !liveSavedAudience ||
        liveSavedAudience.organizerId !== data.organizerId ||
        liveSavedAudience.status !== "active" ||
        liveSavedAudience.revision !== liveCampaign.savedAudienceRevision ||
        liveSavedAudience.definitionHash !==
          liveCampaign.savedAudienceDefinitionHash
      )) ||
      (!isProgramSelection &&
        (!liveSummary || liveCoverage !== "exact"))
    ) {
      throw new HttpsError(
        "aborted",
        "Campaign or audience changed. Preview it again.",
      );
    }
    // Program selections re-resolve live inside the transaction; CRM
    // rows re-evaluate from the fresh doc snapshots.
    const liveRows = isProgramSelection ?
      (await loadProgramSelectionRows({
        db,
        organizerId: data.organizerId,
        campaign: liveCampaign,
        readProgramAudience: deps.readProgramAudience,
        tx,
      })).rows :
      audienceRowsFromSnapshots({
        organizerId: data.organizerId,
        segmentIds:
          liveCampaign.savedAudienceId ? null : liveCampaign.segmentIds,
        originalRows: initial.audienceRows,
        snapshots: snapshots.slice(rowSnapshotOffset),
        now,
      });
    if (
      campaignAudienceSnapshotHash(liveRows) !== snapshotHash
    ) {
      throw new HttpsError(
        "aborted",
        "Campaign audience changed. Preview it again.",
      );
    }
    // Programme guests have no contact record for a deletion to follow, so
    // their invitations keep the plain address.
    const linkedRows = liveCampaign.eventId && initial.event &&
      (deps.siteLinks ?? INVITE_SITE_LINKS_ENABLED) ?
      liveRows.filter((row) =>
        row.eligibility === "eligible" && !row.programRecipient) : [];
    // Read here, not from the preview: a form that has since become anonymous
    // must not get a link per person.
    const formDestination = liveCampaign.formId ?
      await broadcastFormDestination(db, (ref) => tx.get(ref),
        data.organizerId, liveCampaign.formId) : null;
    if (liveCampaign.formId && !formDestination) {
      throw new HttpsError("aborted",
        "This form isn’t taking answers now. Open the form, then preview " +
          "this message again.");
    }
    const formRows = formDestination ?
      liveRows.filter((row) => row.eligibility === "eligible") : [];
    const issued = await issueLinks(tx, db, formDestination ?
      formRows.map((row) => broadcastFormLinkRequest(
        data.campaignId, row.contactId, formDestination)) :
      linkedRows.map((row) => inviteSiteLinkRequest({
        inviteLinkId: campaignInviteLinkId(data.campaignId, row.contactId),
        purpose: "broadcast",
        recipient: {kind: "organizerContact", id: row.contactId},
        eventId: liveCampaign.eventId!, event: initial.event!,
        destinationKind: liveCampaign.inviteDestinationKind,
      })), now.toDate());
    const siteLinks = new Map<string, SiteLink>(
      (formDestination ? [] : linkedRows).map((row, index) =>
        [row.contactId, issued[index]]));
    const formLinks = new Map<string, SiteLink>(
      formRows.map((row, index) => [row.contactId, issued[index]]));
    for (const row of liveRows) {
      const inviteLinkId =
        liveCampaign.eventId && row.eligibility === "eligible" ?
          campaignInviteLinkId(data.campaignId, row.contactId) :
          null;
      const siteLink = siteLinks.get(row.contactId) ?? null;
      const formLink = formLinks.get(row.contactId) ?? null;
      const variables = campaignVariables(
        liveCampaign,
        inviteAddressToken({siteLink, token: recipientTokens.get(
          row.contactId)}),
        initial.event,
        initial.template?.variableNames ?? [],
        formLink,
      );
      const recipient: OrganizerCampaignRecipientDocument = {
        organizerId: data.organizerId,
        campaignId: data.campaignId,
        // Program rows keep contactId null — no CRM contact is created.
        contactId: row.programRecipient ? null : row.contactId,
        channel: "whatsapp",
        eligibility: row.eligibility,
        exclusionReason: row.exclusionReason,
        endpointE164:
          row.eligibility === "eligible" ?
            (row.contact?.phoneE164 ??
              row.programRecipient?.phoneE164 ??
              null) :
            null,
        programRecipient: row.programRecipient ? {
          programId: row.programRecipient.programId,
          recipientKey: row.programRecipient.recipientKey,
          guestIds: row.programRecipient.guestIds,
          householdId: row.programRecipient.householdId,
          endpointGuestId: row.programRecipient.endpointGuestId,
          messagingConsent: row.programRecipient.messagingConsent,
        } : null,
        endpointHash: row.endpointHash,
        permissionTermsVersion: row.permission?.grants[
          "whatsapp:marketing"]?.termsVersion ?? null,
        permissionUpdatedAt: row.permission?.grants[
          "whatsapp:marketing"]?.updatedAt ?? null,
        renderedVariablesHash: hashCanonical(variables),
        inviteLinkId,
        formLinkId: formLink?.linkId ?? null,
        status: row.eligibility === "eligible" ? "pending" : "suppressed",
        providerMessageId: null,
        providerErrorCategory: null,
        retryEligible: false,
        attemptCount: 0,
        leaseOwner: null,
        leaseExpiresAt: null,
        acceptedAt: null,
        sentAt: null,
        deliveredAt: null,
        readAt: null,
        failedAt: null,
        repliedAt: null,
        optedOutAt: null,
        createdAt: now,
        updatedAt: now,
      };
      tx.create(
        db
          .collection("organizerCampaignRecipients")
          .doc(organizerCampaignRecipientId(data.campaignId, row.contactId)),
        recipient,
      );
      if (inviteLinkId) {
        createCampaignInviteLink({
          tx,
          db,
          inviteLinkId,
          token: recipientTokens.get(row.contactId)!,
          campaignId: data.campaignId,
          campaign: liveCampaign,
          contactId: row.contactId,
          hostUid: actorUid,
          siteLink,
          event: initial.event!,
          now,
        });
      }
    }
    tx.update(campaignRef, {
      status:
        liveCampaign.scheduledAt &&
        liveCampaign.scheduledAt.toMillis() > now.toMillis() ?
          "scheduled" :
          "approved",
      recipientSnapshotHash: snapshotHash,
      audienceCounts: audienceCounts(liveRows),
      deliveryCounts: deliveryCounts(liveRows),
      approvedAt: now,
      updatedAt: now,
      revision: liveCampaign.revision + 1,
    });
  });
  return campaignResponse(
    await campaignContext(
      db,
      data.organizerId,
      data.campaignId,
      deps.now(),
      null,
    ),
    deps.now(),
  );
}

export async function cancelOrganizerCampaignHandler(
  request: CallableRequest<unknown>,
  deps: CampaignReadDeps = campaignPlatformDeps,
): Promise<OrganizerCampaignCallableResponse> {
  const {data, db} = await authorizeAction(
    request,
    "cancelOrganizerCampaign",
    {maxRequests: 30, windowMs: 60 * 1000},
    deps,
  );
  const ref = db.collection("organizerCampaigns").doc(data.campaignId);
  const now = deps.now();
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const campaign = snap.data() as OrganizerCampaignDocument | undefined;
    if (!campaign || campaign.organizerId !== data.organizerId) {
      throw new HttpsError("not-found", "Campaign not found.");
    }
    assertExpectedRevision(campaign, data.expectedRevision ?? null);
    if (
      !["draft", "previewed", "approved", "scheduled"].includes(campaign.status)
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Campaign can no longer be cancelled.",
      );
    }
    tx.update(ref, {
      status: "cancelled",
      cancelledAt: now,
      updatedAt: now,
      revision: campaign.revision + 1,
    });
  });
  return campaignResponse(
    await campaignContext(
      db,
      data.organizerId,
      data.campaignId,
      deps.now(),
      null,
    ),
    deps.now(),
  );
}

export async function getOrganizerCampaignReportHandler(
  request: CallableRequest<unknown>,
  deps: CampaignReadDeps = campaignPlatformDeps,
): Promise<OrganizerCampaignCallableResponse> {
  const {data, db} = await authorizeAction(
    request,
    "getOrganizerCampaignReport",
    {maxRequests: 30, windowMs: 60 * 1000},
    deps,
  );
  return campaignResponse(
    await campaignContext(
      db,
      data.organizerId,
      data.campaignId,
      deps.now(),
      null,
    ),
    deps.now(),
  );
}

async function authorizeAction(
  request: CallableRequest<unknown>,
  operation: string,
  limit: RateLimitConfig,
  deps: CampaignReadDeps,
): Promise<{
  actorUid: string;
  data: OrganizerCampaignActionCallablePayload;
  db: FirebaseFirestore.Firestore;
}> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<OrganizerCampaignActionCallablePayload>(
    request,
    validateOrganizerCampaignActionCallablePayload,
    normalizePayload,
  );
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, operation, limit);
  await requireOrganizerManager({
    db,
    organizerId: data.organizerId,
    actorUid,
    need: "messages",
  });
  return {actorUid, data, db};
}

async function campaignContext(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  campaignId: string,
  now: FirebaseFirestore.Timestamp,
  /** Null leaves the audience unresolved. */
  readProgramAudience: ReadProgramAudience | null,
): Promise<CampaignContext> {
  const campaignSnap = await db
    .collection("organizerCampaigns")
    .doc(campaignId)
    .get();
  const campaign = campaignSnap.data() as OrganizerCampaignDocument | undefined;
  if (!campaign || campaign.organizerId !== organizerId) {
    throw new HttpsError("not-found", "Campaign not found.");
  }
  const [
    connectionSnap,
    templateSnap,
    eventSnap,
    summarySnap,
    savedAudienceSnap,
  ] = await Promise.all([
    db
      .collection("organizerSenderConnections")
      .doc(campaign.connectionId)
      .get(),
    db.collection("organizerMessageTemplates").doc(campaign.templateId).get(),
    campaign.eventId ?
      db.collection("events").doc(campaign.eventId).get() :
      Promise.resolve(null),
    db.collection("organizerAudienceSummaries").doc(organizerId).get(),
    campaign.savedAudienceId ?
      db.collection("organizerSavedAudiences")
        .doc(campaign.savedAudienceId).get() :
      Promise.resolve(null),
  ]);
  const connection = connectionSnap.data() as
    | OrganizerSenderConnectionDocument
    | undefined;
  const template = templateSnap.data() as
    | OrganizerMessageTemplateDocument
    | undefined;
  const event = eventSnap?.data() as EventDocument | undefined;
  const summary = summarySnap.data() as
    | OrganizerAudienceSummaryDocument
    | undefined;
  const savedAudience = savedAudienceSnap?.data() as
    | OrganizerSavedAudienceDocument
    | undefined;
  const activeSavedAudience =
    savedAudience?.organizerId === organizerId &&
    savedAudience.scope === "organizerCrm" &&
    savedAudience.status === "active" ? savedAudience : null;
  const savedAudienceChanged = Boolean(
    campaign.savedAudienceId && activeSavedAudience &&
    (activeSavedAudience.revision !== campaign.savedAudienceRevision ||
      activeSavedAudience.definitionHash !==
        campaign.savedAudienceDefinitionHash),
  );
  const summaryForOrganizer = summary?.organizerId === organizerId ?
    summary : undefined;
  const sourceCoverage = await resolveOrganizerAudienceCoverage({
    db,
    organizerId,
    storedCoverage: summaryForOrganizer?.sourceCoverage,
  });
  const audience = !readProgramAudience ? {rows: [], tooLarge: false} :
    campaign.recipientSource?.kind === "programSelection" ?
      await loadProgramSelectionRows({db, organizerId, campaign,
        readProgramAudience}) :
      campaign.savedAudienceId && activeSavedAudience && !savedAudienceChanged ?
        await loadSavedAudienceCampaignRows({
          db,
          organizerId,
          savedAudience: activeSavedAudience,
          now,
        }) : campaign.savedAudienceId ?
          {rows: [], tooLarge: false} :
          await loadLegacyAudienceRows({
            db,
            organizerId,
            segmentIds: campaign.segmentIds,
            now,
          });
  return {
    campaignId,
    campaign,
    connection: connection?.organizerId === organizerId ? connection : null,
    template:
      template?.organizerId === organizerId &&
      template.connectionId === campaign.connectionId ?
        template :
        null,
    event:
      event && !isProgramEvent(event) &&
        event.organizerId === organizerId ?
        event :
        null,
    formOpen: Boolean(campaign.formId && await broadcastFormDestination(db,
      (ref) => ref.get(), organizerId, campaign.formId)),
    summary: summaryForOrganizer ? {
      ...summaryForOrganizer,
      sourceCoverage,
    } : null,
    savedAudience: activeSavedAudience,
    savedAudienceChanged,
    audienceRows: audience.rows,
    audienceTooLarge: audience.tooLarge,
  };
}

// Resolves recipientSource=programSelection audiences: program guests
// invited to the selected functions whose per-function RSVP matches,
// deduped per household when requested, gated by explicit household
// messaging consent. Unreachable identities become excluded rows so
// preview shows the gap instead of silently dropping it.
async function loadProgramSelectionRows(params: {
  db: FirebaseFirestore.Firestore;
  organizerId: string;
  campaign: OrganizerCampaignDocument;
  readProgramAudience: ReadProgramAudience;
  tx?: FirebaseFirestore.Transaction;
}): Promise<{ rows: AudienceRow[]; tooLarge: boolean }> {
  const recipients = await params.readProgramAudience({db: params.db,
    organizerId: params.organizerId, source: params.campaign.recipientSource,
    tx: params.tx});
  const audienceRows = recipients.map((recipient): AudienceRow => {
    const declined = recipient.messagingConsent?.granted === false;
    return {
      contactId: recipient.recipientKey,
      contact: null,
      trait: null,
      permission: null,
      channelState: null,
      eligibility: recipient.phoneE164 === null || declined ?
        "excluded" : "eligible",
      exclusionReason: recipient.phoneE164 === null ? "noVerifiedEndpoint" :
        declined ? "optedOut" : null,
      endpointHash: recipient.phoneE164 === null ? null :
        hashEndpoint(recipient.phoneE164),
      programRecipient: recipient,
    };
  });
  const tooLarge = audienceRows.length > organizerCampaignAudienceLimit;
  return {rows: audienceRows.slice(0, organizerCampaignAudienceLimit),
    tooLarge};
}

async function loadSavedAudienceCampaignRows(params: {
  db: FirebaseFirestore.Firestore;
  organizerId: string;
  savedAudience: OrganizerSavedAudienceDocument;
  now: FirebaseFirestore.Timestamp;
  contactId?: string;
}): Promise<{ rows: AudienceRow[]; tooLarge: boolean }> {
  const matches = await resolveSavedAudienceRows({
    db: params.db,
    organizerId: params.organizerId,
    definition: params.savedAudience.definition,
    now: params.now,
    applicationAccess: organizerApplicationAccess,
  });
  return {
    rows: evaluateAudienceRows(
      matches.filter((row) => !params.contactId ||
        row.contactId === params.contactId)
        .map((row: SavedAudienceEvaluationRow) => ({
          contactId: row.contactId,
          contact: row.contact,
          trait: row.trait,
          permission: row.permission,
          channelState: row.channelState,
        })),
      params.now,
      null,
    ),
    tooLarge: false,
  };
}

async function loadLegacyAudienceRows(params: {
  db: FirebaseFirestore.Firestore;
  organizerId: string;
  segmentIds: OrganizerCampaignDocument["segmentIds"];
  now: FirebaseFirestore.Timestamp;
}): Promise<{ rows: AudienceRow[]; tooLarge: boolean }> {
  const traitSnap = await params.db
    .collection("organizerContactTraits")
    .where("organizerId", "==", params.organizerId)
    .where("segmentIds", "array-contains-any", params.segmentIds)
    .orderBy(admin.firestore.FieldPath.documentId())
    .limit(organizerCampaignAudienceLimit + 1)
    .get();
  const selected = traitSnap.docs.slice(0, organizerCampaignAudienceLimit);
  const contactSnaps =
    selected.length === 0 ?
      [] :
      await params.db.getAll(
        ...selected.map((doc) =>
          params.db.collection("organizerContacts").doc(doc.id),
        ),
      );
  const contacts = contactSnaps.map(
    (snap) => snap.data() as OrganizerContactDocument | undefined,
  );
  const sender = {kind: "organizer" as const,
    organizerId: params.organizerId};
  const linkedUids = [...new Set(contacts
    .map((contact) => contact?.linkedUid)
    .filter((uid): uid is string => !!uid))];
  const permissionRefs = linkedUids.map((uid) =>
    contactPermissionRef(params.db, uid, sender));
  const channelRefs = selected.map((doc) =>
    params.db
      .collection("organizerContactChannelStates")
      .doc(organizerContactChannelStateId(params.organizerId, doc.id)),
  );
  const [permissionSnaps, channelSnaps] = await Promise.all([
    permissionRefs.length === 0 ? [] : params.db.getAll(...permissionRefs),
    channelRefs.length === 0 ? [] : params.db.getAll(...channelRefs),
  ]);
  const permissions = new Map(linkedUids.map((uid, index) => [uid,
    readContactPermission(permissionSnaps[index]?.data(), sender)]));
  const channelStates = new Map(
    channelSnaps.map((snap) => [
      (snap.data() as OrganizerContactChannelStateDocument | undefined)
        ?.contactId,
      snap.data() as OrganizerContactChannelStateDocument | undefined,
    ]),
  );
  return {
    rows: evaluateAudienceRows(
      selected.map((traitSnap, index) => ({
        contactId: traitSnap.id,
        trait: traitSnap.data() as OrganizerContactTraitDocument,
        contact: contacts[index],
        permission: contacts[index]?.linkedUid ?
          (permissions.get(contacts[index]?.linkedUid ?? "") ?? null) :
          null,
        channelState: channelStates.get(traitSnap.id) ?? null,
      })),
      params.now,
      params.segmentIds,
    ),
    tooLarge: traitSnap.size > organizerCampaignAudienceLimit,
  };
}

function audienceRowsFromSnapshots(params: {
  organizerId: string;
  segmentIds: OrganizerCampaignDocument["segmentIds"] | null;
  originalRows: AudienceRow[];
  snapshots: FirebaseFirestore.DocumentSnapshot[];
  now: FirebaseFirestore.Timestamp;
}): AudienceRow[] {
  let index = 0;
  const inputs = params.originalRows.map((original) => {
    const contact = params.snapshots[index++].data() as
      | OrganizerContactDocument
      | undefined;
    const trait = params.snapshots[index++].data() as
      | OrganizerContactTraitDocument
      | undefined;
    let permission: ContactPermission | null = null;
    if (original.contact?.linkedUid) {
      permission = readContactPermission(
        params.snapshots[index++].data(),
        {kind: "organizer", organizerId: params.organizerId});
    }
    const channelState =
      (params.snapshots[index++].data() as
        | OrganizerContactChannelStateDocument
        | undefined) ?? null;
    return {
      contactId: original.contactId,
      contact,
      trait,
      permission,
      channelState,
    };
  });
  return evaluateAudienceRows(inputs, params.now, params.segmentIds);
}

export function evaluateAudienceRows(
  inputs: Array<{
    contactId: string;
    contact: OrganizerContactDocument | undefined;
    trait: OrganizerContactTraitDocument | undefined;
    permission: ContactPermission | null;
    channelState: OrganizerContactChannelStateDocument | null;
  }>,
  now: FirebaseFirestore.Timestamp,
  segmentIds: OrganizerCampaignDocument["segmentIds"] | null,
): AudienceRow[] {
  const seenEndpoints = new Set<string>();
  return inputs.map((input): AudienceRow => {
    const {contact, trait, permission, channelState} = input;
    let reason: ExclusionReason = trait ?
      contactIdentitySuppression(contact) : "deleted";
    if (!reason && segmentIds !== null &&
        !trait?.segmentIds.some((id) => segmentIds.includes(
          id as OrganizerCampaignDocument["segmentIds"][number]))) {
      reason = "deleted";
    }
    if (!reason && !/^\+[1-9][0-9]{7,14}$/.test(contact?.phoneE164 ?? "")) {
      reason = "noVerifiedEndpoint";
    }
    if (!reason && contact) {
      reason = contactReachSuppression({type: "organizerCampaign",
        organizerId: contact.organizerId, contact, permission, channelState,
        now});
    }
    const endpointHash = contact?.phoneE164 ?
      hashEndpoint(contact.phoneE164) :
      null;
    if (!reason && endpointHash && seenEndpoints.has(endpointHash)) {
      reason = "duplicateEndpoint";
    }
    if (!reason && endpointHash) seenEndpoints.add(endpointHash);
    return {
      contactId: input.contactId,
      contact: contact ?? deletedContact(input.contactId, now),
      trait: trait ?? deletedTrait(input.contactId, now),
      permission,
      channelState,
      eligibility: reason ? "excluded" : "eligible",
      exclusionReason: reason,
      endpointHash,
    };
  });
}

function audienceCounts(
  rows: AudienceRow[],
): OrganizerCampaignDocument["audienceCounts"] {
  const counts = emptyCampaignAudienceCounts();
  counts.total = rows.length;
  for (const row of rows) {
    if (row.eligibility === "eligible") counts.reachable += 1;
    else if (row.exclusionReason === "optedOut") counts.optedOut += 1;
    else if (
      ["invalidEndpoint", "noVerifiedEndpoint"].includes(
        row.exclusionReason ?? "",
      )
    ) {
      counts.invalid += 1;
    } else if (row.exclusionReason === "duplicateEndpoint") {
      counts.duplicate += 1;
    } else if (row.exclusionReason === "frequencyCapped") {
      counts.frequencyCapped += 1;
    } else if (row.exclusionReason === "providerBlocked") {
      counts.providerBlocked += 1;
    } else if (
      row.exclusionReason === "unknownPermission" ||
      row.exclusionReason === "identityUnresolved"
    ) {
      counts.unknown += 1;
    } else counts.unsupported += 1;
  }
  return counts;
}

function deliveryCounts(
  rows: AudienceRow[],
): OrganizerCampaignDocument["deliveryCounts"] {
  const counts = emptyCampaignDeliveryCounts();
  counts.pending = rows.filter((row) => row.eligibility === "eligible").length;
  counts.suppressed = rows.length - counts.pending;
  return counts;
}

function campaignBlockers(
  context: CampaignContext,
  now: FirebaseFirestore.Timestamp,
): CampaignBlocker[] {
  const blockers: CampaignBlocker[] = [];
  const campaign = context.campaign;
  if (!context.connection) blockers.push("providerSetupRequired");
  else if (context.connection.status !== "active") {
    blockers.push("senderInactive");
  }
  if (!context.template) blockers.push("templateMissing");
  else if (context.template.status !== "APPROVED") {
    blockers.push("templateUnapproved");
  }
  if (
    context.template &&
    !templateVariablesMatch(
      context.template.variableNames,
      campaign.templateVariables,
      campaign.eventId !== null,
      Boolean(campaign.formId),
    )
  ) {
    blockers.push("templateUnapproved");
  }
  if (campaign.savedAudienceId && !context.savedAudience) {
    blockers.push("savedAudienceMissing");
  } else if (context.savedAudienceChanged) {
    blockers.push("savedAudienceChanged");
  }
  // CRM coverage is irrelevant to program audiences — resolution is
  // exact by construction.
  if (
    campaign.recipientSource?.kind !== "programSelection" &&
    context.summary?.sourceCoverage !== "exact"
  ) {
    blockers.push("audienceCoveragePartial");
  }
  if (context.audienceTooLarge) blockers.push("audienceTooLarge");
  if (!hasReachableCampaignRecipient(context.audienceRows)) {
    blockers.push("noReachableRecipients");
  }
  if (campaign.eventId && !context.event) blockers.push("eventMissing");
  else if (
    context.event &&
    !eventSupportsDestination(context.event, campaign.inviteDestinationKind)
  ) {
    blockers.push("eventUnavailable");
  }
  if (campaign.formId && !context.formOpen) blockers.push("formUnavailable");
  if (
    campaign.scheduledAt &&
    campaign.scheduledAt.toMillis() < now.toMillis()
  ) {
    blockers.push("scheduleInPast");
  }
  if (!["draft", "previewed"].includes(campaign.status)) {
    blockers.push("campaignImmutable");
  }
  if (campaign.status === "cancelled") blockers.push("campaignCancelled");
  if (["completed", "partiallyFailed"].includes(campaign.status)) {
    blockers.push("campaignComplete");
  }
  if (
    campaign.leaseExpiresAt &&
    campaign.leaseExpiresAt.toMillis() > now.toMillis()
  ) {
    blockers.push("campaignLeaseActive");
  }
  return [...new Set(blockers)];
}

export function hasReachableCampaignRecipient(
  rows: ReadonlyArray<{ eligibility: "eligible" | "excluded" }>,
): boolean {
  return rows.some((row) => row.eligibility === "eligible");
}

export function campaignAudienceSnapshotHash(rows: AudienceRow[]): string {
  return hashCanonical(
    [...rows]
      .sort((left, right) => left.contactId.localeCompare(right.contactId))
      .map((row) => ({
        contactId: row.contactId,
        eligibility: row.eligibility,
        exclusionReason: row.exclusionReason,
        endpointHash: row.endpointHash,
        permissionTermsVersion:
          row.permission?.grants["whatsapp:marketing"]?.termsVersion ?? null,
        permissionUpdatedAtMillis:
          row.permission?.grants["whatsapp:marketing"]?.updatedAt
            .toMillis() ?? null,
      })),
  );
}

function campaignResponse(
  context: CampaignContext,
  now: FirebaseFirestore.Timestamp,
): OrganizerCampaignCallableResponse {
  const blockers = campaignBlockers(context, now);
  return {
    organizerId: context.campaign.organizerId,
    campaignId: context.campaignId,
    savedAudienceId: context.campaign.savedAudienceId ?? null,
    status: context.campaign.status,
    revision: context.campaign.revision,
    audienceCounts: context.campaign.audienceCounts,
    deliveryCounts: context.campaign.deliveryCounts,
    senderStatus: context.connection?.status ?? "notConnected",
    templateStatus: context.template?.status ?? "missing",
    canApprove:
      context.campaign.status === "previewed" && blockers.length === 0,
    canDispatch:
      ["approved", "scheduled"].includes(context.campaign.status) &&
      context.connection?.status === "active" &&
      context.template?.status === "APPROVED",
    blockers,
  };
}

function templateVariablesMatch(
  expected: string[],
  provided: Record<string, string>,
  hasEvent: boolean,
  hasForm: boolean,
): boolean {
  const providedKeys = Object.keys(provided);
  return (
    expected.every((key) =>
      isInviteTemplateVariable(key) ? hasEvent :
        isFormLinkVariable(key) ? hasForm : providedKeys.includes(key),
    ) && providedKeys.every((key) => expected.includes(key))
  );
}

function isInviteTemplateVariable(value: string): boolean {
  return value === "invite_url" || value === "invite_token";
}

function eventSupportsDestination(
  event: EventDocument,
  destination: OrganizerCampaignDocument["inviteDestinationKind"],
): boolean {
  if (event.status !== "active") return false;
  if (destination === "eventRuntime") {
    return (
      event.runtimeAccess?.enabled === true &&
      Boolean(event.runtimeAccess.publicRuntimeId)
    );
  }
  if (destination === "externalBooking") {
    return (
      event.eventOrigin?.mode === "externalCompanion" &&
      Boolean(event.eventOrigin.externalEventUrl)
    );
  }
  if (destination === "catchEvent") {
    return event.publicRegistrationEnabled === true;
  }
  return destination === "marketingLanding";
}

export function campaignVariables(
  campaign: OrganizerCampaignDocument,
  inviteToken: string | null,
  event: EventDocument | null,
  templateVariableNames: string[],
  formLink: SiteLink | null = null,
): Record<string, string> {
  const variables = {...campaign.templateVariables,
    ...formLinkVariables(formLink, templateVariableNames)};
  if (campaign.eventId && inviteToken) {
    if (event && templateVariableNames.includes("invite_url")) {
      variables.invite_url = inviteAddress(inviteToken);
    }
    if (templateVariableNames.includes("invite_token")) {
      variables.invite_token = encodeURIComponent(inviteToken);
    }
  }
  return variables;
}

function campaignInviteLinkId(campaignId: string, contactId: string): string {
  return `ecil_${hashCanonical({campaignId, contactId}).slice(0, 48)}`;
}

function createCampaignInviteLink(params: {
  tx: FirebaseFirestore.Transaction;
  db: FirebaseFirestore.Firestore;
  inviteLinkId: string;
  token: string;
  campaignId: string;
  campaign: OrganizerCampaignDocument;
  contactId: string;
  hostUid: string;
  siteLink: SiteLink | null;
  event: EventDocument;
  now: FirebaseFirestore.Timestamp;
}): void {
  stageEventInviteLink(params.tx, params.db, params.inviteLinkId,
    campaignInviteLinkRecords({
      eventId: params.campaign.eventId,
      organizerId: params.event.organizerId,
      hostUid: params.hostUid,
      label: params.campaign.name.slice(0, 80),
      inviteToken: params.token,
      contactId: params.contactId,
      campaignId: params.campaignId,
      siteLink: params.siteLink,
      destinationKind: params.campaign.inviteDestinationKind,
      now: params.now,
    }));
}

function assertExpectedRevision(
  campaign: OrganizerCampaignDocument,
  expectedRevision: number | null,
): void {
  if (expectedRevision !== null && campaign.revision !== expectedRevision) {
    throw new HttpsError(
      "aborted",
      "Campaign changed. Refresh before continuing.",
    );
  }
}

function normalizePayload(data: unknown): unknown {
  if (typeof data !== "object" || data === null || Array.isArray(data)) {
    return data;
  }
  const normalized = {...(data as Record<string, unknown>)};
  for (const [key, value] of Object.entries(normalized)) {
    if (typeof value === "string") normalized[key] = value.trim();
  }
  if (
    typeof normalized.templateVariables === "object" &&
    normalized.templateVariables !== null &&
    !Array.isArray(normalized.templateVariables)
  ) {
    normalized.templateVariables = Object.fromEntries(
      Object.entries(
        normalized.templateVariables as Record<string, unknown>,
      ).map(([key, value]) => [
        key.trim(),
        typeof value === "string" ? value.trim() : value,
      ]),
    );
  }
  return normalized;
}

function deletedContact(
  contactId: string,
  now: FirebaseFirestore.Timestamp,
): OrganizerContactDocument {
  return {
    organizerId: "deleted",
    displayName: contactId,
    searchName: contactId,
    linkedUid: null,
    phoneE164: null,
    email: null,
    identityState: "unlinked",
    identityConfidence: "eventOnly",
    primarySource: "hostManual",
    ambiguousCandidateContactIds: [],
    firstSeenAt: now,
    lastSeenAt: now,
    sourceCount: 0,
    whatsappStatus: "unknown",
    smsStatus: "unknown",
    revision: 1,
    mergedIntoContactId: null,
    createdAt: now,
    updatedAt: now,
    deletedAt: now,
    displayNameOverride: null,
    hiddenAt: null,
    hiddenBy: null,
  };
}

function deletedTrait(
  contactId: string,
  now: FirebaseFirestore.Timestamp,
): OrganizerContactTraitDocument {
  return {
    organizerId: "deleted",
    contactId,
    expectedEventCount: 0,
    attendedEventCount: 0,
    cancelledEventCount: 0,
    noShowCount: 0,
    importedEventCount: 0,
    referredRegistrationCount: 0,
    referredCheckedInCount: 0,
    referredCheckedIn365DayCount: 0,
    linkedAccount: false,
    firstSeenAt: now,
    lastSeenAt: now,
    firstAttendedAt: null,
    lastAttendedAt: null,
    attendanceRate: null,
    segmentIds: [],
    definitionVersion: 1,
    whatsappStatus: "unknown",
    smsStatus: "unknown",
    sourceCoverage: "insufficientData",
    projectionVersion: 1,
    computedAt: now,
  };
}

const campaignCallableLimits = {
  timeoutSeconds: 60,
  maxInstances: 30,
  concurrency: 40,
};

export const cancelOrganizerCampaign = callableWithLimits(
  campaignCallableLimits,
  {
    name: "cancelOrganizerCampaign",
    policy: organizerManagers,
    input: validateOrganizerCampaignActionCallablePayload,
    handler: (request) => cancelOrganizerCampaignHandler(request),
  },
);
export const getOrganizerCampaignReport = callableWithLimits(
  campaignCallableLimits,
  {
    name: "getOrganizerCampaignReport",
    policy: organizerManagers,
    input: validateOrganizerCampaignActionCallablePayload,
    handler: (request) => getOrganizerCampaignReportHandler(request),
  },
);
