import type {Firestore} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {eventDestination} from "../../platform/links/destinations";
import {failureCode, within} from "../../platform/links/linkFailure";
import {issueLink, type LinkMessageReaders} from
  "../../platform/links/siteLinks";
import {eventUrl, messages, type Intent} from
  "./approvalNotifications/model";
import {readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateEventApprovalNotificationMessageDocument} from
  "../../platform/generated/validators/eventApprovalNotificationMessageDocument";

/**
 * Whether approval messages go out with a site link (`/go/<token>`). Off,
 * they show the event page's own address.
 */
export const APPROVAL_SITE_LINKS_ENABLED = true;

/** How long making a link may hold an approval message up. */
const LINK_LIMIT_MS = 2000;
export const LINK_NOT_MADE_MESSAGE = "approval_link_not_made";

/**
 * The address one approval message shows. Its link belongs to the message, so
 * a retry, and the SMS sent after WhatsApp fails, show the same one. If the
 * link can't be made in time, the message shows the event page's own address
 * and the log says so, naming no one. A message that is then withheld leaves
 * a link no one received, which expires.
 */
export async function approvalMessageUrl(db: Firestore, messageId: string,
  intent: Intent, siteLinks: boolean, now: Date, log: {
    limitMs: number; failure: (message: string, code: string) => void;
  } = {limitMs: LINK_LIMIT_MS,
    failure: (message, code) => logger.warn(message, {code})},
): Promise<string> {
  const {eventId, uid} = intent.context;
  if (!siteLinks) return eventUrl(eventId);
  try {
    const destination = eventDestination("event", eventId);
    return (await within(db.runTransaction((tx) => issueLink(tx, db, {
      destination, purpose: "approval", messageKey: messageId,
      recipient: {kind: "appUser", id: uid},
      channel: intent.lane === "email" ? "email" : "message",
    }, now)), log.limitMs)).url;
  } catch (error) {
    log.failure(LINK_NOT_MADE_MESSAGE, failureCode(error));
    return eventUrl(eventId);
  }
}

const TAKEN_BY_PROVIDER = new Set(["accepted", "delivered", "read"]);

/**
 * What an approval message says when its link is opened: whether a provider
 * took it, and when that attempt began. An open changes nothing about the
 * application or the booking.
 */
export const approvalLinkMessage: LinkMessageReaders["approval"] =
  async (tx, db, link) => {
    const message = readRecordIfAny(await tx.get(db.collection(messages)
      .doc(link.messageKey)),
      validateEventApprovalNotificationMessageDocument);
    if (message?.intent.context.uid !== link.subject.id) {
      return {record: false, sendState: "unconfirmed", sentAt: null};
    }
    // The state's own time moves on to the delivery, so it isn't the send's.
    const sent = message.attempts.find((attempt) =>
      TAKEN_BY_PROVIDER.has(attempt.state.kind));
    return {record: true, sendState: sent ? "confirmed" : "unconfirmed",
      sentAt: sent ? new Date(sent.createdAt).toISOString() : null};
  };
