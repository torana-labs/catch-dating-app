import * as admin from "firebase-admin";
import type {OrganizerCampaignDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {SiteLink} from "../../platform/links/siteLinks";
import {inviteLinkRecords, type InviteLinkRecords} from "./inviteLinkStore";

/** The records for one campaign recipient; opens count for 30 days. */
export function campaignInviteLinkRecords(params: {
  eventId: OrganizerCampaignDocument["eventId"];
  organizerId: string;
  hostUid: string;
  label: string;
  inviteToken: string;
  contactId: string;
  campaignId: string;
  siteLink?: SiteLink | null;
  destinationKind: OrganizerCampaignDocument["inviteDestinationKind"];
  now: FirebaseFirestore.Timestamp;
}): InviteLinkRecords {
  return inviteLinkRecords({
    eventId: params.eventId,
    organizerId: params.organizerId,
    hostUid: params.hostUid,
    label: params.label,
    source: "campaign",
    inviteToken: params.inviteToken,
    linkKind: "directRecipient",
    issuanceChannel: "campaign",
    destinationKind: params.destinationKind,
    campaignId: params.campaignId,
    siteLink: params.siteLink,
    people: {intendedRecipientContactId: params.contactId},
    attributionWindowEndsAt: admin.firestore.Timestamp.fromMillis(
      params.now.toMillis() + 30 * 24 * 60 * 60 * 1000,
    ),
    now: params.now,
  });
}
