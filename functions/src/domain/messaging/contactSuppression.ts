import {contactPermissionStatus, type ContactPermission} from
  "../../platform/contact/contactPermissions";
import type {
  OrganizerContactChannelStateDocument, OrganizerContactDocument,
  OrganizerMessageTemplateDocument, OrganizerSenderConnectionDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {channelRefusal, permissionFrom} from
  "../../platform/messaging/channelRefusal";
import type {SkipReason} from "../../platform/messaging/chooser";
import type {MessageType} from "../../platform/messaging/messageTypes";
import {organizerCampaignFrequencyCapMillis} from "./organizerCampaignModel";

/** Why an organizer's own number may not message one of its contacts. */
export type ContactSuppression = "deleted" | "identityUnresolved" |
  "invalidEndpoint" | "unknownPermission" | "optedOut" | "providerBlocked" |
  "frequencyCapped";

/** The message module's answer, in the words a recipient's row keeps. */
export function suppressionFrom(refusal: SkipReason): ContactSuppression {
  switch (refusal) {
  case "stopped":
  case "setting":
    return "optedOut";
  case "unreachable":
    return "invalidEndpoint";
  case "switchedOff":
  case "paused":
    return "providerBlocked";
  case "country":
  case "noPermission":
  case "whatsappReaches":
    return "unknownPermission";
  }
}

/** Whether a contact is a person we can name; the first thing to ask. */
export function contactIdentitySuppression(
  contact: OrganizerContactDocument | undefined): ContactSuppression | null {
  if (!contact || contact.deletedAt !== null || contact.hiddenAt != null) {
    return "deleted";
  }
  return contact.identityState !== "verified" ||
    contact.identityConfidence !== "verified" || !contact.linkedUid ?
    "identityUnresolved" : null;
}

/**
 * Whether an organizer's WhatsApp marketing may reach a contact now: the
 * message module on what they said, then the state of their number, then how
 * recently this organizer last wrote. The audience preview, a campaign and an
 * automation all ask here, so they can't disagree.
 */
export function contactReachSuppression(params: {
  type: Extract<MessageType, "organizerCampaign" | "organizerAutomation">;
  organizerId: string;
  contact: OrganizerContactDocument;
  permission: ContactPermission | null;
  channelState: OrganizerContactChannelStateDocument | null | undefined;
  now: FirebaseFirestore.Timestamp;
}): ContactSuppression | null {
  const {contact, permission, channelState: state} = params;
  if (!contact.phoneE164) return "invalidEndpoint";
  const refusal = channelRefusal(params.type, "whatsapp", {
    phoneE164: contact.phoneE164,
    permission: permission?.senderId === params.organizerId ?
      permissionFrom(contactPermissionStatus(permission, "whatsapp:marketing",
        contact.phoneE164)) : "unknown",
    reachable: true,
  });
  if (refusal) return suppressionFrom(refusal);
  if (state?.suppressionStatus === "optedOut" ||
      state?.suppressionStatus === "invalidEndpoint") {
    return state.suppressionStatus;
  }
  if (state?.adminSuppressed === true ||
      (state?.suppressionStatus ?? "none") !== "none") {
    return "providerBlocked";
  }
  return state?.lastCampaignAcceptedAt && params.now.toMillis() -
    state.lastCampaignAcceptedAt.toMillis() <
    organizerCampaignFrequencyCapMillis ? "frequencyCapped" : null;
}

/** Whether the organizer's number and this approved template can send. */
export function organizerWhatsappReady(params: {
  organizerId: string;
  connection: OrganizerSenderConnectionDocument | undefined;
  template: OrganizerMessageTemplateDocument | undefined;
  /** The connection the message was written for. */
  connectionId: string | null;
}): boolean {
  const {organizerId, connection, template} = params;
  return connection?.organizerId === organizerId &&
    connection.status === "active" &&
    Boolean(connection.secretVersionResource && connection.phoneNumberId) &&
    template?.organizerId === organizerId &&
    template.status === "APPROVED" &&
    (template.connectionId === connection.phoneNumberId ||
      template.connectionId === params.connectionId);
}
