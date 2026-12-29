import {createHash, randomBytes} from "node:crypto";
import {FieldValue, Timestamp} from "firebase-admin/firestore";
import {BRAND} from "../generated/brand";
import {destinationPath, type LinkDestination, type StoredDestination} from
  "./destinations";
import {classifyOpen, type LinkChannel, type OpenRequest} from
  "./classifyOpen";

/**
 * The one place a link to our site gets made for a message. A link is
 * `<site>/go/<token>`: twelve characters, no name, id or date.
 *
 * The destination decides what a link may record. A personal link belongs to
 * one message to one recipient and keeps a history of its opens. An
 * anonymous destination has a single standing link that everyone shares,
 * whoever sends it, and it keeps totals only: no recipient, sender, message
 * or time, so nothing can be joined back to a person. A shared link is one
 * guest's link for passing on: many people open it, so it keeps no history
 * and only adds to the sender's own total. An untracked link was personal
 * until its form became anonymous: it still leads there and keeps nothing.
 *
 * An open is evidence that someone opened the link, never proof of who. A
 * link never signs anyone in and never says whose it is.
 *
 * Stored, server only: `trackedLinks/{linkId}` and, for personal links,
 * `trackedLinks/{linkId}/trackedLinkEvents/{eventId}`. They hold no IP
 * address, user agent string or cookie; what the platform's request logs
 * keep is a separate matter.
 */

const LINKS = "trackedLinks";
const LINK_EVENTS = "trackedLinkEvents";
const LINK_PATH_PREFIX = "/go/";
/** Personal links stop recording opens after this many days. */
const LINK_LIFETIME_DAYS = 120;
/** Each recorded open is deleted this many days after it happened. */
// The privacy notice promises 180 days. The database deletes an expired record
// up to about a day late, so it expires two days early.
const EVENT_RETENTION_DAYS = 178;
/** An anonymous link is kept at least this long after its last use. */
const STANDING_LINK_DAYS = 400;
/** Opens past this count per personal link are not recorded. */
export const MAX_RECORDED_OPENS = 100;

const TOKEN_LENGTH = 12;
const TOKEN_ALPHABET =
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
const TOKEN_PATTERN = /^[A-Za-z0-9]{12}$/u;
const DAY_MS = 24 * 60 * 60 * 1000;

/** What a personal or shared link was made for. */
export type LinkPurpose = "salesOutreach" | "broadcast" | "referral" |
  "approval" | "formBroadcast";

/** Links made to be passed on. Every other purpose is sent to one person. */
const SHARED_PURPOSES: ReadonlySet<LinkPurpose> = new Set(["referral"]);

/** Invitations: the page they lead to needs the token to credit one. */
const INVITATION_PURPOSES: ReadonlySet<unknown> =
  new Set<LinkPurpose>(["broadcast", "referral"]);

/** Whose link it is, by the id of the record we hold. */
export interface LinkSubject {
  kind: "salesAccount" | "organizerContact" | "appUser";
  id: string;
}

/**
 * What deletes the links sent to each kind of recipient when that recipient's
 * data is deleted: a file under functions/src that calls linksSentTo. It is a
 * complete record, so a new kind doesn't compile until it has one, and
 * siteLinks.test.ts checks the file.
 * @internal Read by that test, not by the service.
 */
export const LINK_DELETION: Record<LinkSubject["kind"], string> = {
  salesAccount: "domain/sales/salesPrivacy/inventory.ts",
  organizerContact: "domain/safety/accountDeletionLinks.ts",
  appUser: "domain/safety/accountDeletionLinks.ts",
};

declare const issuedHere: unique symbol;

/** A link this module issued; message code can't make one from a string. */
export interface SiteLink {
  linkId: string;
  url: string;
  /** Null for a link that isn't tracked by person. */
  expiresAt: string | null;
  readonly [issuedHere]: true;
}

export interface LinkRequest {
  destination: LinkDestination;
  purpose: LinkPurpose;
  /**
   * The sender's own id for this message to this recipient. The same key
   * always returns the same link, so a retry sends the same words.
   */
  messageKey: string;
  recipient: LinkSubject;
  channel: LinkChannel;
}

/** A personal or shared link as stored. */
export interface PersonalLink {
  schemaVersion: 1;
  audience: "personal" | "shared";
  linkId: string;
  token: string;
  destination: StoredDestination;
  purpose: LinkPurpose;
  messageKey: string;
  subject: LinkSubject;
  channel: LinkChannel;
  createdAt: string;
  expiresAt: string;
  deleteAt: Timestamp;
  /** Personal links only: a shared link keeps no history to cap. */
  recordedOpens?: number;
}

interface AnonymousLink {
  schemaVersion: 1;
  audience: "anonymous";
  linkId: string;
  token: string;
  destination: StoredDestination;
  deleteAt: Timestamp;
  openCount: number;
  automaticCount: number;
}

interface UntrackedLink {
  schemaVersion: 1;
  audience: "untracked";
  linkId: string;
  token: string;
  destination: StoredDestination;
  deleteAt: Timestamp;
}

type StoredLink = PersonalLink | AnonymousLink | UntrackedLink;
type NewAudience = Exclude<StoredLink["audience"], "untracked">;

/** When a link stops being tracked, or null if it isn't tracked by person. */
function trackedUntil(link: StoredLink): string | null {
  return link.audience === "personal" || link.audience === "shared" ?
    link.expiresAt : null;
}

function sha256(...parts: string[]): string {
  return createHash("sha256").update(JSON.stringify(parts)).digest("hex");
}

/** Twelve unbiased characters from 62, about 71 bits. */
export function newLinkToken(
  bytes: (size: number) => Buffer = randomBytes): string {
  let token = "";
  while (token.length < TOKEN_LENGTH) {
    for (const byte of bytes(TOKEN_LENGTH * 2)) {
      // 248 = 62 * 4: dropping larger bytes keeps every character equally
      // likely.
      if (byte < 248 && token.length < TOKEN_LENGTH) {
        token += TOKEN_ALPHABET[byte % 62];
      }
    }
  }
  return token;
}

/** Whether text has the shape of a link's token. */
export function isLinkToken(value: string): boolean {
  return TOKEN_PATTERN.test(value);
}

/** The token in a request path, or null for anything else. */
export function linkToken(path: unknown): string | null {
  if (typeof path !== "string" || !path.startsWith(LINK_PATH_PREFIX)) {
    return null;
  }
  const token = path.slice(LINK_PATH_PREFIX.length).replace(/\/$/u, "");
  return TOKEN_PATTERN.test(token) ? token : null;
}

/** The id a personal link has, whether or not it was ever issued. */
export function personalLinkId(purpose: LinkPurpose, messageKey: string):
  string {
  return sha256("personal-link", purpose, messageKey);
}

/** The address a token has, whether or not its link was issued yet. */
export function linkUrl(token: string): string {
  return `${BRAND.web.origin}${LINK_PATH_PREFIX}${token}`;
}

function siteLink(linkId: string, token: string,
  expiresAt: string | null): SiteLink {
  return {linkId, url: linkUrl(token), expiresAt} as SiteLink;
}

/** The longest text a link adds, for senders with a length limit. */
export const LINK_URL_LENGTH =
  `${BRAND.web.origin}${LINK_PATH_PREFIX}`.length + TOKEN_LENGTH;

/** A link a sender stored on its own record, or null for anything else. */
export function storedSiteLink(value: unknown): SiteLink | null {
  const link = value as Partial<SiteLink> | null | undefined;
  return link && typeof link.url === "string" &&
    typeof link.linkId === "string" &&
    (typeof link.expiresAt === "string" || link.expiresAt === null) ?
    {linkId: link.linkId, url: link.url,
      expiresAt: link.expiresAt} as SiteLink : null;
}

/** The first of the month at least STANDING_LINK_DAYS ahead. */
function standingDeleteAt(now: Date): Timestamp {
  const at = new Date(now.getTime() + STANDING_LINK_DAYS * DAY_MS);
  // A whole month, so the date can't tell when a link was last used.
  return Timestamp.fromMillis(
    Date.UTC(at.getUTCFullYear(), at.getUTCMonth() + 1, 1));
}

/** A link's id and audience: the destination's own rule comes first. */
function linkIdentity(request: LinkRequest):
  {linkId: string; audience: NewAudience} {
  const {kind, id, anonymous} = request.destination;
  // Everyone gets an anonymous destination's one link, so sending it to a
  // single person doesn't make it theirs.
  return anonymous ?
    {linkId: sha256("anonymous-link", kind, id ?? ""), audience: "anonymous"} :
    {linkId: personalLinkId(request.purpose, request.messageKey),
      audience: SHARED_PURPOSES.has(request.purpose) ? "shared" : "personal"};
}

function newLink(request: LinkRequest, now: Date, token: string): StoredLink {
  const {linkId, audience} = linkIdentity(request);
  const {kind, id} = request.destination;
  const base = {schemaVersion: 1 as const, linkId, token,
    destination: {kind, id}};
  if (audience === "anonymous") {
    return {...base, audience, deleteAt: standingDeleteAt(now), openCount: 0,
      automaticCount: 0};
  }
  const expiresMs = now.getTime() + LINK_LIFETIME_DAYS * DAY_MS;
  return {...base, audience, purpose: request.purpose,
    messageKey: request.messageKey, subject: request.recipient,
    channel: request.channel, createdAt: now.toISOString(),
    expiresAt: new Date(expiresMs).toISOString(),
    // The record goes no later than the last open it could have recorded.
    deleteAt: Timestamp.fromMillis(expiresMs + EVENT_RETENTION_DAYS * DAY_MS),
    ...(audience === "personal" ? {recordedOpens: 0} : {})};
}

/**
 * Returns the link for each message, in order, creating the missing ones in
 * the caller's transaction. All its reads come before its writes, so call it
 * once, before the transaction's own writes.
 */
export async function issueLinks(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, requests: LinkRequest[], now: Date,
  newToken: () => string = newLinkToken): Promise<SiteLink[]> {
  const identities = requests.map(linkIdentity);
  const linkIds = [...new Set(identities.map(({linkId}) => linkId))];
  const known = new Map((await Promise.all(linkIds.map((linkId) =>
    tx.get(db.collection(LINKS).doc(linkId))))).map((snap, index) =>
    [linkIds[index], snap.data() as StoredLink | undefined]));
  return requests.map((request, index) => {
    const {linkId, audience} = identities[index];
    const {kind, id} = request.destination;
    const ref = db.collection(LINKS).doc(linkId);
    const existing = known.get(linkId);
    if (!existing) {
      const link = newLink(request, now, newToken());
      tx.create(ref, link);
      known.set(linkId, link);
      return siteLink(linkId, link.token, trackedUntil(link));
    }
    if ((existing.audience !== audience &&
          existing.audience !== "untracked") ||
        existing.destination.kind !== kind || existing.destination.id !== id) {
      throw new Error("This message already has a link to somewhere else.");
    }
    if (existing.audience !== "anonymous") {
      return siteLink(linkId, existing.token, trackedUntil(existing));
    }
    const deleteAt = standingDeleteAt(now);
    if (existing.deleteAt.toMillis() < deleteAt.toMillis()) {
      tx.update(ref, {deleteAt});
      known.set(linkId, {...existing, deleteAt});
    }
    return siteLink(linkId, existing.token, null);
  });
}

/** issueLinks for a single message. */
export async function issueLink(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, request: LinkRequest, now: Date,
  newToken: () => string = newLinkToken): Promise<SiteLink> {
  return (await issueLinks(tx, db, [request], now, newToken))[0];
}

/**
 * An issued link by its id, or null once its record is deleted. A record that
 * mentions a link keeps this id instead of the address, so it can't outlive
 * the link.
 */
export async function issuedLink(db: FirebaseFirestore.Firestore,
  linkId: string): Promise<SiteLink | null> {
  const link = (await db.collection(LINKS).doc(linkId).get()).data() as
    StoredLink | undefined;
  return link ? siteLink(linkId, link.token, trackedUntil(link)) : null;
}

/** Deletes a link whose message never went out, so its token can be reused. */
export function withdrawUnsentLink(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, linkId: string): void {
  tx.delete(db.collection(LINKS).doc(linkId));
}

/**
 * Every link sent to one recipient, for deleting them. Each link's opens are
 * in its `trackedLinkEvents`; delete those first, because a deleted document
 * leaves its subcollections behind. Anonymous links name no one, so none is
 * ever found here.
 */
export function linksSentTo(db: FirebaseFirestore.Firestore,
  recipient: LinkSubject): FirebaseFirestore.Query {
  return db.collection(LINKS).where("subject.kind", "==", recipient.kind)
    .where("subject.id", "==", recipient.id);
}

/**
 * Forgets who a form's links were sent to and every open of them, for a form
 * that has become anonymous. The addresses keep working, because people
 * already have them. Running it again finishes whatever an earlier run missed.
 */
export async function untrackFormLinks(db: FirebaseFirestore.Firestore,
  publicFormId: string, now: Date): Promise<number> {
  let untracked = 0;
  for (;;) {
    const links = (await db.collection(LINKS)
      .where("destination.kind", "==", "form")
      .where("destination.id", "==", publicFormId)
      .where("audience", "==", "personal").limit(50).get()).docs;
    await Promise.all(links.map(({id}) => db.runTransaction(async (tx) => {
      const ref = db.collection(LINKS).doc(id);
      const link = (await tx.get(ref)).data() as StoredLink | undefined;
      if (link?.audience !== "personal") return;
      const opens = await tx.get(ref.collection(LINK_EVENTS)
        .limit(MAX_RECORDED_OPENS));
      opens.docs.forEach((open) => tx.delete(open.ref));
      const kept: UntrackedLink = {schemaVersion: 1, audience: "untracked",
        linkId: link.linkId, token: link.token, destination: link.destination,
        deleteAt: standingDeleteAt(now)};
      tx.set(ref, kept);
    })));
    untracked += links.length;
    if (links.length < 50) return untracked;
  }
}

/**
 * The message a token's link was made for, or null. A page we send people to
 * hands the token back so the sender can recognise the invitation; the
 * caller's own record for that message says what it is worth.
 */
export async function linkMessageKey(db: FirebaseFirestore.Firestore,
  token: string, purposes: LinkPurpose[]): Promise<string | null> {
  if (!isLinkToken(token)) return null;
  const found = await db.collection(LINKS).where("token", "==", token)
    .limit(1).get();
  const link = found.docs[0]?.data() as StoredLink | undefined;
  return link && "purpose" in link && purposes.includes(link.purpose) ?
    link.messageKey : null;
}

/** A link someone followed: where it goes, and what recording needs. */
export interface FollowedLink {
  linkId: string;
  path: string;
}

/** Finds the link in a request path, or null if there isn't one. */
export async function findLink(db: FirebaseFirestore.Firestore,
  requestPath: unknown): Promise<FollowedLink | null> {
  const token = linkToken(requestPath);
  if (!token) return null;
  const found = await db.collection(LINKS).where("token", "==", token)
    .limit(1).get();
  const doc = found.docs[0];
  const link = doc?.data();
  const path = link ? destinationPath(link.destination,
    INVITATION_PURPOSES.has(link.purpose) ? token : undefined) : null;
  return doc && path ? {linkId: doc.id, path} : null;
}

/**
 * What the sender's records say about the message a link went out in, read
 * at the moment of the open. "unconfirmed" includes a message copied by hand
 * that no one has marked as sent.
 */
export interface LinkMessage {
  /** False when opens of this message must not be kept. */
  record: boolean;
  sendState: "confirmed" | "unconfirmed" | "not_sent";
  sentAt: string | null;
  /** The sender's own total, raised by each open that isn't automatic. */
  total?: FirebaseFirestore.DocumentReference;
}

/**
 * Each purpose's reader. It is a complete record, so a new purpose doesn't
 * compile until its sender says when an open may be kept.
 */
export type LinkMessageReaders = Record<LinkPurpose,
  (tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore,
    link: PersonalLink) => Promise<LinkMessage>>;

/**
 * Records one open. A personal link keeps the open in its history while the
 * link is live and its sender allows it; an anonymous or shared link only
 * adds one to a total. A database failure throws, and the caller still
 * redirects.
 */
export async function recordLinkOpen(db: FirebaseFirestore.Firestore,
  linkId: string, request: OpenRequest, readers: LinkMessageReaders, now: Date,
  newEventId: () => string = () => randomBytes(10).toString("hex"),
): Promise<"recorded" | "counted" | "capped" | "ignored"> {
  const ref = db.collection(LINKS).doc(linkId);
  return db.runTransaction(async (tx) => {
    const link = (await tx.get(ref)).data() as StoredLink | undefined;
    if (link?.audience === "anonymous") {
      const automatic =
        classifyOpen(request, "message", null).kind === "automated";
      const deleteAt = standingDeleteAt(now);
      tx.update(ref, {
        ...(automatic ? {automaticCount: link.automaticCount + 1} :
          {openCount: link.openCount + 1}),
        ...(link.deleteAt.toMillis() < deleteAt.toMillis() ? {deleteAt} : {}),
      });
      return "counted";
    }
    if (!link || link.audience === "untracked") return "ignored";
    const read = Object.hasOwn(readers, link.purpose) ?
      readers[link.purpose] : null;
    if (!read || Date.parse(link.expiresAt) <= now.getTime()) {
      return "ignored";
    }
    const message = await read(tx, db, link);
    if (!message.record) return "ignored";
    const sinceSend = message.sentAt === null ? null :
      Math.floor((now.getTime() - Date.parse(message.sentAt)) / 1000);
    const open = classifyOpen(request, link.channel, sinceSend);
    const recordedOpens = link.recordedOpens ?? 0;
    if (link.audience === "personal" && recordedOpens >= MAX_RECORDED_OPENS) {
      return "capped";
    }
    if (message.total && open.kind !== "automated") {
      tx.set(message.total, {openCount: FieldValue.increment(1),
        likelyHumanOpenCount: FieldValue.increment(
          open.kind === "person_likely" ? 1 : 0)}, {merge: true});
    }
    if (link.audience === "shared") return "counted";
    // Only the cap's counter lives on the link; times live on the events.
    tx.update(ref, {recordedOpens: recordedOpens + 1});
    tx.create(ref.collection(LINK_EVENTS).doc(newEventId()), {
      schemaVersion: 1, type: "opened", linkId, purpose: link.purpose,
      channel: link.channel, occurredAt: now.toISOString(),
      ...open,
      sendState: message.sendState,
      secondsSinceSend: sinceSend !== null && sinceSend >= 0 ?
        sinceSend : null,
      expiresAt: Timestamp.fromMillis(
        now.getTime() + EVENT_RETENTION_DAYS * DAY_MS),
    });
    return "recorded";
  });
}

/** A personal link's opens, summed. Never proof of who opened it. */
export interface LinkOpenSummary {
  /** Opens after the confirmed send that look like a person's. */
  person: number;
  /** Previews, scanners and prefetches, before or after the send. */
  automatic: number;
  /** Opens after the confirmed send that can't be told apart. */
  unclear: number;
  /** Other opens from before anyone marked the message sent. */
  beforeSent: number;
  lastPersonAt: string | null;
  /** The link reached its limit, so later opens were not recorded. */
  capped: boolean;
}

/**
 * Sums recorded opens. An open counts as a person's only after a confirmed
 * send and only when nothing marks it as automatic; opens of a message marked
 * not sent are left out.
 */
export function summarizeLinkOpens(
  events: FirebaseFirestore.DocumentData[]): LinkOpenSummary {
  const summary: LinkOpenSummary = {person: 0, automatic: 0, unclear: 0,
    beforeSent: 0, lastPersonAt: null, capped: false};
  const opens = events.filter((event) => event.type === "opened");
  summary.capped = opens.length >= MAX_RECORDED_OPENS;
  for (const open of opens) {
    if (open.sendState === "not_sent") continue;
    if (open.kind === "automated") summary.automatic++;
    else if (open.sendState !== "confirmed") summary.beforeSent++;
    else if (open.kind !== "person_likely") summary.unclear++;
    else {
      summary.person++;
      if (summary.lastPersonAt === null ||
          open.occurredAt > summary.lastPersonAt) {
        summary.lastPersonAt = open.occurredAt;
      }
    }
  }
  return summary;
}

/** Reads and sums the opens of one personal link. */
export async function readLinkOpens(db: FirebaseFirestore.Firestore,
  linkId: string): Promise<LinkOpenSummary> {
  const events = await db.collection(LINKS).doc(linkId)
    .collection(LINK_EVENTS).where("type", "==", "opened")
    .limit(MAX_RECORDED_OPENS).get();
  return summarizeLinkOpens(events.docs.map((doc) => doc.data()));
}
