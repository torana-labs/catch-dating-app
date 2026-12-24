/**
 * Sorts an open of a site link into a likely person or an automatic check.
 * An open is evidence that someone opened the link, never proof of who.
 */

export type LinkChannel = "message" | "email";

/** An email link opened sooner than this after the send is a scanner. */
const EMAIL_SCAN_WINDOW_SECONDS = 30;

type OpenKind = "person_likely" | "automated" | "unknown";
type OpenReason = "browser" | "head_request" | "prefetch" |
  "no_user_agent" | "preview_fetcher" | "link_scanner" |
  "too_soon_after_send" | "send_time_unknown";
type OpenClient = "instagram_in_app" | "facebook_in_app" |
  "browser" | "preview_fetcher" | "link_scanner" | "unknown";

export interface OpenRequest {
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
  channel: LinkChannel, secondsSinceSend: number | null):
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
