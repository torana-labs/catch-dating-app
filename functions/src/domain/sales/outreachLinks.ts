import {createHash} from "node:crypto";
import {PRIVACY_RESTRICTIONS} from "./salesPrivacy/model";
import {BRAND} from "../../platform/generated/brand";
import {destinationPath, hostHomeDestination} from
  "../../platform/links/destinations";
import {LINK_URL_LENGTH, issueLink, issuedLink, linkToken, personalLinkId,
  storedSiteLink, type FollowedLink, type LinkMessageReaders,
  type SiteLink} from
  "../../platform/links/siteLinks";

/**
 * Tracked links in Sales outreach. Sales asks platform/links for one link per
 * recorded draft, in the same write that creates the draft, so the reviewer
 * approves the message together with its link. Approval pins the link on the
 * queue entry, and outreach.next holds a message whose draft link differs.
 *
 * An open is evidence that someone opened the link we sent, never that the
 * organizer did, and it never sends a message, changes a deal or creates a
 * task.
 */

/**
 * Whether new drafts get a tracked link. Off until the redirect is live and
 * the privacy notice covering link opens is published; turning it on is a
 * reviewed change to this line.
 */
export const TRACKED_LINKS_ENABLED = false;
/** Draft text, link included, stays within the stored text limit. */
const MAX_SEND_TEXT = 2500;

/**
 * The link for a new draft, made in the caller's transaction before its
 * writes. It leads to the host page and carries no campaign label.
 */
export function issueOutreachLink(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, input: {
    draftId: string; organizerId: string; channel: "message" | "email";
  }, now: string, newToken?: () => string): Promise<SiteLink> {
  return issueLink(tx, db, {destination: hostHomeDestination(),
    purpose: "salesOutreach", messageKey: input.draftId,
    recipient: {kind: "salesAccount", id: input.organizerId},
    channel: input.channel}, new Date(now), newToken);
}

/** The text a sender sends: the approved text, then its link. */
export function trackedOutreachMessage(text: string,
  link: SiteLink | null | undefined): string {
  return link ? `${text}\n\n${link.url}` : text;
}

/** A message handed out to send, as its sender gets it. */
interface HandedMessage {
  draftId?: unknown;
  text?: unknown;
  approvedText?: unknown;
  link?: unknown;
}

/**
 * The same message as a receipt keeps it: the link's id in place of its
 * address. Receipts are kept for good and a link is not.
 */
export function messageForReceipt<T extends HandedMessage>(message: T): T {
  return message.link ? {...message, text: message.approvedText, link: null,
    linkId: personalLinkId("salesOutreach", String(message.draftId))} :
    message;
}

/**
 * Puts a receipt's link back, for as long as the link itself is kept. After
 * that the receipt says so and holds nothing to send: the approved words
 * alone aren't the message that was approved.
 */
export async function messageFromReceipt<T extends HandedMessage>(
  db: FirebaseFirestore.Firestore, kept: T): Promise<T> {
  const {linkId, ...message} = kept as T & {linkId?: unknown};
  if (typeof linkId !== "string") return kept;
  const link = await issuedLink(db, linkId);
  return {...message, ...(link ?
    {text: trackedOutreachMessage(String(message.approvedText), link),
      link: link.url} :
    {text: null, link: null, linkDeleted: true})} as unknown as T;
}

/** Why a new draft gets no tracked link, or null when it gets one. */
export type OutreachLinkNotice = "untracked_link_in_text" | "too_long";

/**
 * The reason a draft's approved text can't take a tracked link: it already
 * links to the site (the wording should change, not gain a second link), or
 * the link would pass the text limit.
 */
export function outreachLinkNotice(text: string): OutreachLinkNotice | null {
  const domain = BRAND.web.domain.replace(/[.*+?^${}()|[\]\\]/gu, "\\$&");
  if (new RegExp(`(^|[^a-z0-9.-])(www\\.)?${domain}(?![a-z0-9-])`, "iu")
    .test(text)) {
    return "untracked_link_in_text";
  }
  return text.length + 2 + LINK_URL_LENGTH > MAX_SEND_TEXT ?
    "too_long" : null;
}

/** Whether two records name the same tracked link, or both have none. */
export function linkMatches(a: {linkId?: unknown} | null | undefined,
  b: {linkId?: unknown} | null | undefined): boolean {
  return (a?.linkId ?? null) === (b?.linkId ?? null);
}

/** The stored link of a draft record, or null for drafts without one. */
export function draftTrackedLink(
  stored: FirebaseFirestore.DocumentData | undefined): SiteLink | null {
  return storedSiteLink(stored?.trackedLink);
}

/**
 * What Sales knows about the message a link went out in. Opens are kept only
 * for an approved draft that still holds this link and whose account is
 * neither suppressed nor restricted for privacy; the send state is the
 * queue's at that moment. A restriction comes before any privacy cleanup, so
 * reading it here means no open can arrive while the history is deleted.
 */
export const outreachLinkMessage: LinkMessageReaders["salesOutreach"] =
  async (tx, db, link) => {
    const [draft, account, queued, restriction] = await Promise.all([
      tx.get(db.collection("salesOutreachDrafts").doc(link.messageKey)),
      tx.get(db.collection("organizerSalesAccounts").doc(link.subject.id)),
      tx.get(db.collection("salesOutreachQueue").doc(link.messageKey)),
      tx.get(db.collection(PRIVACY_RESTRICTIONS).doc(link.subject.id)),
    ]);
    const entry = queued.data();
    const sendState = entry?.state === "sent" ? "confirmed" as const :
      entry?.state === "not_sent" ? "not_sent" as const :
        "unconfirmed" as const;
    return {
      record: draft.data()?.status === "approved" &&
        draftTrackedLink(draft.data())?.linkId === link.linkId &&
        !restriction.exists && account.exists &&
        account.data()?.suppressionStatus !== "suppressed",
      sendState,
      sentAt: sendState === "confirmed" && typeof entry?.sentAt === "string" ?
        entry.sentAt : null,
    };
  };

/**
 * A link from before platform/links, which kept only a hash of its token.
 * It still leads to the host page and records nothing. Remove this with the
 * salesOutreachLinks contract once production is known to hold none.
 */
export async function findEarlierOutreachLink(
  db: FirebaseFirestore.Firestore, requestPath: unknown):
  Promise<Pick<FollowedLink, "path"> | null> {
  const token = linkToken(requestPath);
  if (!token) return null;
  const linkId = createHash("sha256").update(`outreach-link\0${token}`)
    .digest("hex");
  const path = destinationPath({kind: "hostHome", id: null});
  return path && (await db.collection("salesOutreachLinks").doc(linkId).get())
    .exists ? {path} : null;
}
