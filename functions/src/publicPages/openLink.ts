import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import {onRequest} from "firebase-functions/v2/https";
import {findEarlierOutreachLink, outreachLinkMessage} from
  "../admin/sales/outreachLinks";
import {broadcastLinkMessage, referralLinkMessage} from
  "../domain/messaging/inviteLinkMessages";
import type {OpenRequest} from "../platform/links/classifyOpen";
import {findLink, recordLinkOpen, type LinkMessageReaders} from
  "../platform/links/siteLinks";
import {checkIpRateLimit} from "../shared/rateLimit";

/** Where a link we can't find, or can't look up in time, leads. */
export const LINK_UNAVAILABLE_PATH = "/link-unavailable/";
const LOOKUP_LIMIT_MS = 4000;
const RECORD_LIMIT_MS = 1500;
/**
 * Generous, because a whole venue or phone network can share one address.
 * Past it the link still works and the open isn't recorded.
 */
const RECORDED_PER_MINUTE = 300;

/**
 * Each open we could not keep leaves one line here, so a drop in opens can be
 * told from opens we missed. Failures are errors, which the "Functions
 * errors" alert emails about (infra/firebase/monitoring.tf); a skip by the
 * rate limit is a warning.
 */
export const LOOKUP_FAILED_MESSAGE = "site_link_lookup_failed";
export const RECORD_FAILED_MESSAGE = "site_link_record_failed";
export const RECORD_SKIPPED_MESSAGE = "site_link_record_skipped";

const FAILURE_CODES = new Set(["aborted", "deadline-exceeded", "unavailable",
  "resource-exhausted", "permission-denied", "internal", "not-found",
  "failed-precondition", "already-exists"]);
// The Admin SDK reports Firestore failures with numeric gRPC codes.
const GRPC_CODES: Record<number, string> = {4: "deadline-exceeded",
  5: "not-found", 6: "already-exists", 7: "permission-denied",
  8: "resource-exhausted", 9: "failed-precondition", 10: "aborted",
  13: "internal", 14: "unavailable"};

/** A code from a closed list: never a token, path or the error's own text. */
export function failureCode(error: unknown): string {
  const raw = (error as {code?: unknown} | null)?.code;
  const code = typeof raw === "number" ? GRPC_CODES[raw] ?? "" :
    typeof raw === "string" ? raw.toLowerCase().replace(/_/gu, "-") : "";
  return FAILURE_CODES.has(code) ? code : "unknown";
}

/** Settles with the work, or fails once the time is up. */
async function within<T>(work: Promise<T>, limitMs: number): Promise<T> {
  let timer: NodeJS.Timeout | undefined;
  const late = new Promise<never>((_resolve, reject) => {
    timer = setTimeout(() => reject(Object.assign(new Error("Out of time"),
      {code: "deadline-exceeded"})), limitMs);
  });
  try {
    return await Promise.race([work, late]);
  } finally {
    clearTimeout(timer);
  }
}

const readers: LinkMessageReaders = {salesOutreach: outreachLinkMessage,
  broadcast: broadcastLinkMessage, referral: referralLinkMessage};

export interface OpenLinkDeps {
  /** A link without an id only redirects. */
  find: (path: string) => Promise<{linkId?: string; path: string} | null>;
  /** Asked only for a link that exists, so stray paths use no allowance. */
  mayRecord: () => boolean;
  record: (linkId: string, request: OpenRequest) => Promise<unknown>;
  logFailure: (message: string, code: string) => void;
  logSkip: (message: string) => void;
  lookupLimitMs: number;
  recordLimitMs: number;
}

/**
 * Where a followed link leads. The destination is found first; recording
 * the open comes second, has its own time limit, and can't stop the person
 * from getting there.
 */
export async function followLink(path: string, request: OpenRequest,
  deps: OpenLinkDeps): Promise<string> {
  let link: Awaited<ReturnType<OpenLinkDeps["find"]>>;
  try {
    link = await within(deps.find(path), deps.lookupLimitMs);
  } catch (error) {
    deps.logFailure(LOOKUP_FAILED_MESSAGE, failureCode(error));
    return LINK_UNAVAILABLE_PATH;
  }
  if (!link) return LINK_UNAVAILABLE_PATH;
  if (!link.linkId) return link.path;
  if (!deps.mayRecord()) {
    deps.logSkip(RECORD_SKIPPED_MESSAGE);
    return link.path;
  }
  try {
    await within(deps.record(link.linkId, request), deps.recordLimitMs);
  } catch (error) {
    // Out of time counts as missed, though a late write may still land.
    deps.logFailure(RECORD_FAILED_MESSAGE, failureCode(error));
  }
  return link.path;
}

function header(value: string | string[] | undefined): string | null {
  return typeof value === "string" ? value : null;
}

/**
 * Every site link, `<site>/go/<token>` (platform/links/siteLinks.ts): an
 * uncached redirect to one of our own pages. Sets no cookie. The IP address
 * feeds only the in-memory rate limit; the platform's request log still
 * records the request (docs/data_contracts.md).
 */
export const openLink = onRequest(
  {region: "asia-south1", maxInstances: 10, timeoutSeconds: 10,
    cors: false, invoker: "public"},
  async (request, response) => {
    response.set("Cache-Control", "private, no-store");
    response.set("X-Robots-Tag", "noindex, nofollow");
    response.set("Referrer-Policy", "no-referrer");
    response.set("X-Content-Type-Options", "nosniff");
    const db = admin.firestore();
    if (request.method !== "GET" && request.method !== "HEAD") {
      response.set("Allow", "GET, HEAD");
      response.status(405).end();
      return;
    }
    response.redirect(302, await followLink(request.path, {
      method: request.method,
      userAgent: header(request.headers["user-agent"]),
      purpose: header(request.headers["sec-purpose"]) ??
        header(request.headers["purpose"]),
    }, {
      find: async (path) => await findLink(db, path) ??
        findEarlierOutreachLink(db, path),
      mayRecord: () => checkIpRateLimit(request.ip ?? "unknown",
        RECORDED_PER_MINUTE, 60 * 1000),
      record: (linkId, open) =>
        recordLinkOpen(db, linkId, open, readers, new Date()),
      logFailure: (message, code) => logger.error(message, {code}),
      logSkip: (message) => logger.warn(message),
      lookupLimitMs: LOOKUP_LIMIT_MS,
      recordLimitMs: RECORD_LIMIT_MS,
    }));
  }
);
