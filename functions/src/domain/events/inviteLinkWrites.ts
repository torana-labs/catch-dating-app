import * as admin from "firebase-admin";
import {hostInviteLinkDocuments, inviteLinkTokenHash} from
  "../../events/inviteLinks";
import type {OrganizerCampaignDocument} from
  "../../shared/generated/firestoreAdminTypes";

/** Creates an invite link and its secret in the caller's transaction. */
export function stageEventInviteLink(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  inviteLinkId: string,
  documents: ReturnType<typeof hostInviteLinkDocuments>
): void {
  tx.create(db.collection("eventInviteLinks").doc(inviteLinkId),
    documents.link);
  tx.create(db.collection("eventInviteLinkSecrets").doc(inviteLinkId),
    documents.secret);
}

/** The link and secret for one campaign recipient; opens count for 30 days. */
export function campaignInviteLinkDocuments(params: {
  eventId: OrganizerCampaignDocument["eventId"];
  organizerId: string;
  hostUid: string;
  label: string;
  inviteToken: string;
  contactId: string;
  campaignId: string;
  destinationKind: OrganizerCampaignDocument["inviteDestinationKind"];
  now: FirebaseFirestore.Timestamp;
}): ReturnType<typeof hostInviteLinkDocuments> {
  return {
    link: {
      eventId: params.eventId,
      organizerId: params.organizerId,
      hostUid: params.hostUid,
      label: params.label,
      source: "campaign",
      tokenHash: inviteLinkTokenHash(params.inviteToken),
      contractVersion: 2,
      linkKind: "directRecipient",
      ownerContactId: null,
      ownerUid: null,
      intendedRecipientContactId: params.contactId,
      campaignId: params.campaignId,
      issuanceChannel: "campaign",
      destinationKind: params.destinationKind,
      tokenVersion: 2,
      attributionWindowEndsAt: admin.firestore.Timestamp.fromMillis(
        params.now.toMillis() + 30 * 24 * 60 * 60 * 1000,
      ),
      openCount: 0,
      likelyHumanOpenCount: 0,
      shareIntentCount: 0,
      verifiedRegistrationCount: 0,
      referredRegistrationCount: 0,
      referredCheckedInCount: 0,
      requestCount: 0,
      confirmedCount: 0,
      paidCount: 0,
      checkedInCount: 0,
      disabledAt: null,
      createdAt: params.now,
      updatedAt: params.now,
    },
    secret: {
      eventId: params.eventId,
      organizerId: params.organizerId,
      token: params.inviteToken,
      tokenHash: inviteLinkTokenHash(params.inviteToken),
      tokenVersion: 2,
      createdAt: params.now,
      updatedAt: params.now,
    },
  };
}
