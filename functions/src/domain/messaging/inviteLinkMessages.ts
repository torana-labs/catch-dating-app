
import type {LinkMessageReaders} from "../../platform/links/siteLinks";
import {inviteLinkPeople} from "../events/inviteLinkStore";
import {organizerCampaignRecipientId} from
  "./organizerCampaignModel";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateOrganizerCampaignRecipientDocument} from
  "../../platform/generated/validators/organizerCampaignRecipientDocument";

/**
 * What an event invitation says when its site link is opened. An open is a
 * hint: it never sends, changes or schedules anything here.
 */

/**
 * A broadcast or automation invitation, sent to one contact. Its opens are
 * kept only while the invitation still names that contact, and their total
 * stays on the server-only record.
 */
export const broadcastLinkMessage: LinkMessageReaders["broadcast"] =
  async (tx, db, link) => {
    const secretRef = db.collection("eventInviteLinkSecrets")
      .doc(link.messageKey);
    const [invite, secret] = await Promise.all([
      tx.get(db.collection("eventInviteLinks").doc(link.messageKey)),
      tx.get(secretRef),
    ]);
    const contactId = inviteLinkPeople(invite.data(), secret.data())
      .intendedRecipientContactId;
    if (!secret.exists || !invite.exists || invite.data()?.disabledAt ||
        contactId !== link.subject.id) {
      return {record: false, sendState: "unconfirmed", sentAt: null};
    }
    const campaignId = secret.data()?.campaignId;
    // An automation has no recipient row. Its address exists only inside the
    // message we send, so an open means it arrived.
    if (typeof campaignId !== "string") {
      return {record: true, sendState: "confirmed", sentAt: null,
        total: secretRef};
    }
    const recipient = readRecordIfAny((await tx.get(db.collection("organizerCampaignRecipients")
      .doc(organizerCampaignRecipientId(campaignId, contactId)))),
    validateOrganizerCampaignRecipientDocument);
    const sentAt = recipient?.sentAt ?? recipient?.acceptedAt ?? null;
    return {record: recipient !== undefined,
      sendState: sentAt ? "confirmed" : "unconfirmed",
      sentAt: sentAt ? sentAt.toDate().toISOString() : null,
      total: secretRef};
  };

/**
 * A guest's referral link, which many people open. It keeps no history, only
 * the total organizers already see on the invite row. The row isn't read
 * here, so a burst of opens doesn't make the transactions retry.
 */
export const referralLinkMessage: LinkMessageReaders["referral"] =
  async (tx, db, link) => {
    const secret = await tx.get(db.collection("eventInviteLinkSecrets")
      .doc(link.messageKey));
    return {record: secret.data()?.ownerUid === link.subject.id,
      sendState: "confirmed", sentAt: null,
      total: db.collection("eventInviteLinks").doc(link.messageKey)};
  };
