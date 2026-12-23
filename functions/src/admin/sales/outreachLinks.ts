import {createHash, randomBytes} from "node:crypto";
import {BRAND} from "../../shared/generated/brand";

/**
 * Tracked outreach links. Sales mints one link for each recorded outreach
 * draft, in the same write that creates the draft, so the reviewer approves
 * the message together with its link. The link is
 * `<site>/go/<token>`: twelve random characters, no name, id or date.
 * Approval pins the link on the queue entry, and outreach.next holds a
 * message whose draft link differs. Opening it redirects to the host page
 * and, for an approved draft whose account is not suppressed, records the
 * open with the send state at that moment; Sales counts only opens of
 * confirmed sends. An open is evidence that someone opened the link we
 * sent, never that the organizer did, and it never sends a message,
 * changes a deal or creates a task. Links from drafts never approved
 * redirect and record nothing.
 *
 * Stored: `salesOutreachLinks/{linkId}`, where linkId is a hash of the
 * token, so a leaked collection does not reveal working links; and
 * `salesOutreachLinks/{linkId}/outreachLinkOpens/{openId}` for at most
 * MAX_RECORDED_OPENS opens per link, each deleted by Firestore TTL on
 * `expiresAt`; the link record itself is deleted on `deleteAt`, 180 days
 * after the link stops recording. These records hold no IP address, user
 * agent string or cookie; what the platform's request logs keep is a
 * separate matter.
 */

const OUTREACH_LINKS = "salesOutreachLinks";
const OUTREACH_LINK_OPENS = "outreachLinkOpens";
const LINK_PATH_PREFIX = "/go/";
/** Links stop recording opens after this many days. */
const LINK_LIFETIME_DAYS = 120;
/** Each recorded open is deleted this many days after it happened. */
const OPEN_RETENTION_DAYS = 180;
/** Opens past this count per link are not recorded. */
export const MAX_RECORDED_OPENS = 100;
/** An email link opened sooner than this after the send is a scanner. */
const EMAIL_SCAN_WINDOW_SECONDS = 30;

const TOKEN_LENGTH = 12;
const TOKEN_ALPHABET =
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
const TOKEN_PATTERN = /^[A-Za-z0-9]{12}$/u;
const DAY_MS = 24 * 60 * 60 * 1000;

/**
 * Where every link lands, known or not, so a response never reveals whether
 * a token exists. No campaign labels: those belong to paid campaigns, and
 * the open record already holds the channel.
 */
export const OUTREACH_LINK_DESTINATION = "/host/";

/**
 * Whether new drafts get a tracked link. Off until the redirect is live and
 * the privacy notice covering link opens is published; turning it on is a
 * reviewed change to this line.
 */
export const TRACKED_LINKS_ENABLED = false;
/** Draft text, link included, stays within the stored text limit. */
const MAX_SEND_TEXT = 2500;

type OutreachLinkChannel = "message" | "email";

interface TrackedOutreachLink {
  linkId: string;
  url: string;
  expiresAt: string;
}

/** Twelve unbiased characters from 62, about 71 bits. */
export function newOutreachLinkToken(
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

export function outreachLinkId(token: string): string {
  return createHash("sha256").update(`outreach-link\0${token}`).digest("hex");
}

/** The token in a request path, or null for anything else. */
export function outreachLinkToken(path: unknown): string | null {
  if (typeof path !== "string" || !path.startsWith(LINK_PATH_PREFIX)) {
    return null;
  }
  const token = path.slice(LINK_PATH_PREFIX.length).replace(/\/$/u, "");
  return TOKEN_PATTERN.test(token) ? token : null;
}

/**
 * Creates the link record for a new draft in the caller's transaction (a
 * write only, so it may follow the caller's reads) and returns what the
 * draft stores.
 */
export function mintOutreachLink(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, input: {
    draftId: string; organizerId: string; opportunityId: string;
    channel: OutreachLinkChannel;
  }, now: string, token: string = newOutreachLinkToken()): TrackedOutreachLink {
  const linkId = outreachLinkId(token);
  const expiresMs = Date.parse(now) + LINK_LIFETIME_DAYS * DAY_MS;
  const expiresAt = new Date(expiresMs).toISOString();
  tx.create(db.collection(OUTREACH_LINKS).doc(linkId), {
    schemaVersion: 1, classification: "sales_private", linkId,
    draftId: input.draftId, organizerId: input.organizerId,
    opportunityId: input.opportunityId, channel: input.channel,
    createdAt: now, expiresAt,
    // The record goes no later than the last open it could have recorded
    // would; the redirect and the queue never need it.
    deleteAt: new Date(expiresMs + OPEN_RETENTION_DAYS * DAY_MS),
    recordedOpens: 0,
  });
  return {linkId, url: `${BRAND.web.origin}${LINK_PATH_PREFIX}${token}`,
    expiresAt};
}

/** The text a sender sends: the approved text, then its link. */
export function trackedOutreachMessage(text: string,
  link: TrackedOutreachLink | null | undefined): string {
  return link ? `${text}\n\n${link.url}` : text;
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
  const longest = `${BRAND.web.origin}${LINK_PATH_PREFIX}${"x".repeat(12)}`;
  return text.length + 2 + longest.length > MAX_SEND_TEXT ? "too_long" : null;
}

/** Whether two records name the same tracked link, or both have none. */
export function linkMatches(a: {linkId?: unknown} | null | undefined,
  b: {linkId?: unknown} | null | undefined): boolean {
  return (a?.linkId ?? null) === (b?.linkId ?? null);
}

/** The stored link of a draft record, or null for drafts made before links. */
export function draftTrackedLink(
  stored: FirebaseFirestore.DocumentData | undefined,
): TrackedOutreachLink | null {
  const link = stored?.trackedLink;
  return link && typeof link.url === "string" &&
    typeof link.linkId === "string" && typeof link.expiresAt === "string" ?
    {linkId: link.linkId, url: link.url, expiresAt: link.expiresAt} : null;
}

type OpenKind = "person_likely" | "automated" | "unknown";
type OpenReason = "browser" | "head_request" | "prefetch" |
  "no_user_agent" | "preview_fetcher" | "link_scanner" |
  "too_soon_after_send" | "send_time_unknown";
/**
 * The send as the queue held it when the link was opened. Sales counts an
 * open once the send is confirmed, shows unconfirmed ones apart and never
 * counts not_sent. "unconfirmed" includes a message copied by hand that no
 * one has marked as sent: every approved draft with a link has a queue
 * entry, created with the approval.
 */
type OpenSendState = "confirmed" | "unconfirmed" | "not_sent";
type OpenClient = "instagram_in_app" | "facebook_in_app" |
  "browser" | "preview_fetcher" | "link_scanner" | "unknown";

interface OpenRequest {
  method: string;
  userAgent: string | null;
  /** Sec-Purpose or Purpose, lowercased by the caller or not. */
  purpose: string | null;
}

function agentPattern(sources: string[]): RegExp {
  return new RegExp(sources.join("|"), "iu");
}

// Fetchers that build a link preview in a chat or feed app. They name
// themselves, so a chat link's split between people and previews is good.
const PREVIEW_FETCHERS = agentPattern([
  "facebookexternalhit", "meta-externalagent", "facebot", "whatsapp\\/",
  "slackbot", "telegrambot", "twitterbot", "linkedinbot", "discordbot",
  "googlebot", "bingbot", "applebot", "bingpreview", "skypeuripreview",
  "microsoft office", "outlook-ios", "google-pagerenderer", "redditbot",
  "pinterest", "embedly", "iframely",
]);
// Mail security scanners and scripted clients. Many corporate scanners use an
// ordinary browser agent and can't be told apart, so email opens labeled
// person_likely may still include scanners.
const LINK_SCANNERS = agentPattern([
  "mimecast", "proofpoint", "barracuda", "forcepoint", "safelinks",
  "trendmicro", "symantec", "sophos", "zscaler", "headlesschrome",
  "phantomjs", "python-requests", "python-urllib", "go-http-client",
  "curl\\/", "wget\\/", "okhttp", "axios", "node-fetch", "java\\/", "libwww",
  "scrapy", "httpclient", "\\bbot\\b", "crawler", "spider",
]);

/** Sorts an open into a likely person or an automatic check. */
export function classifyOpen(request: OpenRequest,
  channel: OutreachLinkChannel, secondsSinceSend: number | null):
  {kind: OpenKind; reason: OpenReason; client: OpenClient} {
  const agent = (request.userAgent ?? "").trim();
  if (request.method.toUpperCase() === "HEAD") {
    return {kind: "automated", reason: "head_request", client: "unknown"};
  }
  if (/prefetch|prerender/iu.test(request.purpose ?? "")) {
    return {kind: "automated", reason: "prefetch", client: "unknown"};
  }
  if (!agent) {
    return {kind: "automated", reason: "no_user_agent", client: "unknown"};
  }
  if (PREVIEW_FETCHERS.test(agent)) {
    return {kind: "automated", reason: "preview_fetcher",
      client: "preview_fetcher"};
  }
  if (LINK_SCANNERS.test(agent)) {
    return {kind: "automated", reason: "link_scanner", client: "link_scanner"};
  }
  if (channel === "email" && secondsSinceSend !== null &&
      secondsSinceSend >= 0 && secondsSinceSend < EMAIL_SCAN_WINDOW_SECONDS) {
    return {kind: "automated", reason: "too_soon_after_send",
      client: "unknown"};
  }
  const client: OpenClient =
    /\binstagram\b/iu.test(agent) ? "instagram_in_app" :
      /\bFBAN\/|\bFBAV\//u.test(agent) ? "facebook_in_app" : "browser";
  // Without a send time an early mail scanner can't be ruled out.
  if (channel === "email" && secondsSinceSend === null) {
    return {kind: "unknown", reason: "send_time_unknown", client};
  }
  return {kind: "person_likely", reason: "browser", client};
}

/** What Sales shows about a link's opens. Never proof of who opened it. */
export interface OutreachLinkOpenSummary {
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
 * Sums a link's recorded opens for the people who review messages. An open
 * counts as a person's only after a confirmed send and only when nothing
 * marks it as automatic; opens of a message marked not sent are left out.
 */
export function summarizeOutreachLinkOpens(
  opens: FirebaseFirestore.DocumentData[]): OutreachLinkOpenSummary {
  const summary: OutreachLinkOpenSummary = {person: 0, automatic: 0,
    unclear: 0, beforeSent: 0, lastPersonAt: null,
    capped: opens.length >= MAX_RECORDED_OPENS};
  for (const open of opens) {
    if (open.classification !== "sales_private" ||
        open.sendState === "not_sent") continue;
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

/** Reads and sums the opens of one link, at most MAX_RECORDED_OPENS. */
export async function readOutreachLinkOpens(db: FirebaseFirestore.Firestore,
  linkId: string): Promise<OutreachLinkOpenSummary> {
  const opens = await db.collection(OUTREACH_LINKS).doc(linkId)
    .collection(OUTREACH_LINK_OPENS).limit(MAX_RECORDED_OPENS).get();
  return summarizeOutreachLinkOpens(opens.docs.map((doc) => doc.data()));
}

/**
 * Records one open of the link in `path`, if it is a live link of an
 * approved draft whose account is not suppressed. Unknown, malformed or
 * expired links, drafts not approved and suppressed accounts record
 * nothing. Never throws for an unknown link; a Firestore failure throws and
 * the caller still redirects.
 */
export async function recordOutreachLinkOpen(db: FirebaseFirestore.Firestore,
  path: unknown, request: OpenRequest, now: Date,
  newOpenId: () => string = () => randomBytes(10).toString("hex"),
): Promise<"recorded" | "capped" | "ignored"> {
  const token = outreachLinkToken(path);
  if (!token) return "ignored";
  const ref = db.collection(OUTREACH_LINKS).doc(outreachLinkId(token));
  return db.runTransaction(async (tx) => {
    const link = (await tx.get(ref)).data();
    if (!link || link.classification !== "sales_private" ||
        typeof link.draftId !== "string" ||
        typeof link.organizerId !== "string" ||
        (link.channel !== "message" && link.channel !== "email") ||
        typeof link.expiresAt !== "string" ||
        Date.parse(link.expiresAt) <= now.getTime()) {
      return "ignored";
    }
    const [draft, account, queued] = await Promise.all([
      tx.get(db.collection("salesOutreachDrafts").doc(link.draftId)),
      tx.get(db.collection("organizerSalesAccounts").doc(link.organizerId)),
      tx.get(db.collection("salesOutreachQueue").doc(link.draftId)),
    ]);
    if (draft.data()?.status !== "approved" ||
        draftTrackedLink(draft.data())?.linkId !== ref.id ||
        !account.exists ||
        account.data()?.suppressionStatus === "suppressed") {
      return "ignored";
    }
    const entry = queued.data();
    const sendState: OpenSendState = entry?.state === "sent" ? "confirmed" :
      entry?.state === "not_sent" ? "not_sent" : "unconfirmed";
    const sentAt = sendState === "confirmed" &&
      typeof entry?.sentAt === "string" ? entry.sentAt : null;
    const secondsSinceSend = sentAt === null ? null :
      Math.floor((now.getTime() - Date.parse(sentAt)) / 1000);
    const open = classifyOpen(request, link.channel, secondsSinceSend);
    const at = now.toISOString();
    const recorded = typeof link.recordedOpens === "number" ?
      link.recordedOpens : 0;
    if (recorded >= MAX_RECORDED_OPENS) return "capped";
    // Only the cap's counter lives on the link; times live on the opens.
    tx.update(ref, {recordedOpens: recorded + 1});
    tx.create(ref.collection(OUTREACH_LINK_OPENS).doc(newOpenId()), {
      schemaVersion: 1, classification: "sales_private", linkId: ref.id,
      draftId: link.draftId, organizerId: link.organizerId,
      channel: link.channel, occurredAt: at, ...open, sendState,
      secondsSinceSend: secondsSinceSend !== null && secondsSinceSend >= 0 ?
        secondsSinceSend : null,
      expiresAt: new Date(now.getTime() + OPEN_RETENTION_DAYS * DAY_MS),
    });
    return "recorded";
  });
}
