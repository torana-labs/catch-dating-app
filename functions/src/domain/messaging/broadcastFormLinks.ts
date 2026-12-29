import type {OrganizerCampaignRecipientDocument, OrganizerFormDocument,
  OrganizerFormVersionDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {formDestination, type LinkDestination} from
  "../../platform/links/destinations";
import {linkToken, type LinkMessageReaders, type LinkRequest, type SiteLink}
  from "../../platform/links/siteLinks";
import {organizerCampaignRecipientId} from "./organizerCampaignModel";

/**
 * A broadcast that links to a form. The form decides what its link may
 * record: a form that knows who answers gets one link per person, and an
 * anonymous form's single link names no one.
 * @feature form-site-links
 */

/** The template values we fill in when a message links to a form. */
export function isFormLinkVariable(name: string): boolean {
  return name === "form_url" || name === "form_token";
}

/** Those values for one person's link. */
export function formLinkVariables(link: SiteLink | null,
  variableNames: string[]): Record<string, string> {
  const token = link ? linkToken(new URL(link.url).pathname) : null;
  if (!link || !token) return {};
  return {
    ...(variableNames.includes("form_url") ? {form_url: link.url} : {}),
    // A button's address is fixed up to `/go/`, so it takes the rest.
    ...(variableNames.includes("form_token") ? {form_token: token} : {}),
  };
}

/** Reads one document, inside a transaction or not. */
export type ReadDoc = (ref: FirebaseFirestore.DocumentReference) =>
  Promise<FirebaseFirestore.DocumentSnapshot>;

/**
 * Where a broadcast's link to this form leads, or null when the form isn't
 * this organizer's or isn't taking answers.
 */
export async function broadcastFormDestination(
  db: FirebaseFirestore.Firestore, read: ReadDoc, organizerId: string,
  formId: string): Promise<LinkDestination | null> {
  const form = (await read(db.collection("organizerForms").doc(formId)))
    .data() as OrganizerFormDocument | undefined;
  if (!form || form.organizerId !== organizerId ||
      form.status !== "published" || !form.activeVersionId) return null;
  const version = (await read(db.collection("organizerFormVersions")
    .doc(form.activeVersionId))).data() as
      OrganizerFormVersionDocument | undefined;
  if (!version || version.organizerId !== organizerId ||
      version.formId !== formId) return null;
  return formDestination(form.publicFormId, version);
}

/** One person's link in one broadcast. */
export function broadcastFormLinkRequest(campaignId: string,
  contactId: string, destination: LinkDestination): LinkRequest {
  return {destination, purpose: "formBroadcast", channel: "message",
    messageKey: organizerCampaignRecipientId(campaignId, contactId),
    recipient: {kind: "organizerContact", id: contactId}};
}

/**
 * What a broadcast says when its form link is opened. Opens are kept only
 * while the message's own record still names the person it was sent to.
 */
export const formBroadcastLinkMessage: LinkMessageReaders["formBroadcast"] =
  async (tx, db, link) => {
    const recipient = (await tx.get(db.collection("organizerCampaignRecipients")
      .doc(link.messageKey))).data() as
        OrganizerCampaignRecipientDocument | undefined;
    const sentAt = recipient?.sentAt ?? recipient?.acceptedAt ?? null;
    return {record: recipient?.contactId === link.subject.id,
      sendState: sentAt ? "confirmed" : "unconfirmed",
      sentAt: sentAt ? sentAt.toDate().toISOString() : null};
  };
