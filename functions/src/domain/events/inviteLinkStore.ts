import {createHash} from "node:crypto";
import type {
  EventInviteLinkDocument,
  EventInviteLinkSecretDocument,
  EventDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {eventDestination} from "../../platform/links/destinations";
import {isLinkToken, linkToken, storedSiteLink, type LinkRequest,
  type SiteLink} from "../../platform/links/siteLinks";
import {BRAND} from "../../platform/generated/brand";

/**
 * An invite link is two records with one id.
 *
 * `eventInviteLinks/{id}` is the row an event's managers can read. It never
 * says who a link was made for or who shares it, and it holds no opens for a
 * link sent to one person, because that count would be that person's.
 *
 * `eventInviteLinkSecrets/{id}` is server only. It holds the token, the
 * people, and the opens of a link sent to one person.
 */

/**
 * Whether new broadcast, automation and referral invitations go out as site
 * links (`/go/<token>`). Off, they keep today's `/invite/<token>` address.
 * Turning it on is a reviewed change to this line.
 */
export const INVITE_SITE_LINKS_ENABLED = false;

type LinkKind = NonNullable<EventInviteLinkDocument["linkKind"]>;
type Timestamps = FirebaseFirestore.FieldValue | FirebaseFirestore.Timestamp;

/** Whose link it is. Server only. */
export interface InviteLinkPeople {
  /** The guest who shares a referral link. */
  ownerUid: string | null;
  ownerContactId: string | null;
  /** The contact a link was sent to. */
  intendedRecipientContactId: string | null;
}

const NO_ONE: InviteLinkPeople = {ownerUid: null, ownerContactId: null,
  intendedRecipientContactId: null};

export interface InviteLinkRecords {
  link: Record<string, unknown>;
  secret: Record<string, unknown>;
}

function tokenHash(token: string): string {
  return createHash("sha256").update(token).digest("hex");
}

/** Both records for a new link, every count at zero. The caller stores them. */
export function inviteLinkRecords(params: {
  eventId: string | null;
  organizerId: string;
  /** The manager who made it, or null for a guest's own link. */
  hostUid: string | null;
  label: string;
  source: string | null;
  inviteToken: string;
  linkKind: LinkKind;
  issuanceChannel: NonNullable<EventInviteLinkDocument["issuanceChannel"]>;
  destinationKind: string | null;
  campaignId?: string | null;
  people?: Partial<InviteLinkPeople>;
  /** The site link this invitation goes out as, when it has one. */
  siteLink?: SiteLink | null;
  attributionWindowEndsAt: FirebaseFirestore.Timestamp;
  now: Timestamps;
}): InviteLinkRecords {
  const {now} = params;
  const hash = tokenHash(params.inviteToken);
  return {
    link: {
      eventId: params.eventId,
      organizerId: params.organizerId,
      // Released Host apps need text here. A guest's link gets the organizer's
      // id, which is no one's account, because managers can read this row.
      hostUid: params.hostUid ?? params.organizerId,
      label: params.label,
      source: params.source,
      tokenHash: hash,
      contractVersion: 2,
      linkKind: params.linkKind,
      campaignId: params.campaignId ?? null,
      issuanceChannel: params.issuanceChannel,
      destinationKind: params.destinationKind,
      tokenVersion: 2,
      attributionWindowEndsAt: params.attributionWindowEndsAt,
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
      createdAt: now,
      updatedAt: now,
    },
    secret: {
      eventId: params.eventId,
      organizerId: params.organizerId,
      token: params.inviteToken,
      tokenHash: hash,
      tokenVersion: 2,
      ...NO_ONE,
      ...params.people,
      campaignId: params.campaignId ?? null,
      ...(params.siteLink ? {siteLink: {...params.siteLink}} : {}),
      openCount: 0,
      likelyHumanOpenCount: 0,
      createdAt: now,
      updatedAt: now,
    },
  };
}

/** Creates a link's two records in the caller's transaction. */
export function stageEventInviteLink(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, inviteLinkId: string,
  records: InviteLinkRecords): void {
  tx.create(db.collection("eventInviteLinks").doc(inviteLinkId),
    records.link);
  tx.create(db.collection("eventInviteLinkSecrets").doc(inviteLinkId),
    records.secret);
}

/**
 * Whose link it is. Links made before the people moved keep them on the row
 * until the cleanup has run, so an absent field falls back to the row.
 */
export function inviteLinkPeople(
  link: Partial<EventInviteLinkDocument> | undefined,
  secret: Partial<EventInviteLinkSecretDocument> | undefined
): InviteLinkPeople {
  const read = (field: keyof InviteLinkPeople) =>
    (secret?.[field] !== undefined ? secret[field] : link?.[field]) ?? null;
  return {ownerUid: read("ownerUid"), ownerContactId: read("ownerContactId"),
    intendedRecipientContactId: read("intendedRecipientContactId")};
}

/**
 * Adds one open where the link's kind allows it: a link sent to one person is
 * counted on the server-only record, any other on the row managers see.
 */
export function countInviteLinkOpen(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, inviteLinkId: string,
  link: Partial<EventInviteLinkDocument>, likelyHuman: boolean, writes: {
    increment: (value: number) => FirebaseFirestore.FieldValue;
    serverTimestamp: () => FirebaseFirestore.FieldValue;
  }): void {
  const collection = link.linkKind === "directRecipient" ?
    "eventInviteLinkSecrets" : "eventInviteLinks";
  tx.set(db.collection(collection).doc(inviteLinkId), {
    openCount: writes.increment(1),
    likelyHumanOpenCount: writes.increment(likelyHuman ? 1 : 0),
    updatedAt: writes.serverTimestamp(),
  }, {merge: true});
}

/**
 * The site link for one invitation. Its messageKey is the invite link's own
 * id, so the token of an open leads back to these two records.
 */
export function inviteSiteLinkRequest(params: {
  inviteLinkId: string;
  purpose: "broadcast" | "referral";
  recipient: LinkRequest["recipient"];
  eventId: string;
  event: Pick<EventDocument, "runtimeAccess">;
  destinationKind: string | null;
}): LinkRequest {
  const runtimeId = params.event.runtimeAccess?.publicRuntimeId;
  return {
    destination: params.destinationKind === "externalBooking" ?
      eventDestination("eventInvite", params.eventId) :
      params.destinationKind === "eventRuntime" && runtimeId ?
        eventDestination("eventRuntime", runtimeId) :
        eventDestination("event", params.eventId),
    purpose: params.purpose,
    messageKey: params.inviteLinkId,
    recipient: params.recipient,
    channel: "message",
  };
}

/** The token an invitation's address carries: its site link's, or its own. */
export function inviteAddressToken(
  secret: FirebaseFirestore.DocumentData | undefined): string | null {
  const link = storedSiteLink(secret?.siteLink);
  const token = link ? linkToken(new URL(link.url).pathname) : null;
  return token ?? (typeof secret?.token === "string" ? secret.token : null);
}

/** The address for a token from inviteAddressToken. */
export function inviteAddress(token: string): string {
  return `${BRAND.web.origin}/${isLinkToken(token) ? "go" : "invite"}/` +
    encodeURIComponent(token);
}
