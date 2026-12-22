import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import {onRequest} from "firebase-functions/v2/https";
import {checkIpRateLimit} from "../shared/rateLimit";
import {OUTREACH_LINK_DESTINATION, recordOutreachLinkOpen} from
  "../admin/sales/outreachLinks";

function header(value: string | string[] | undefined): string | null {
  return typeof value === "string" ? value : null;
}

/** The one message a failed recording logs, and the alert matches. */
export const RECORD_FAILED_MESSAGE = "outreach_link_record_failed";
const FAILURE_CODES = new Set(["aborted", "deadline-exceeded", "unavailable",
  "resource-exhausted", "permission-denied", "internal", "not-found",
  "failed-precondition", "already-exists"]);

/**
 * What a failed recording logs: a fixed message and a code from a closed
 * list. Never the token, path, link id or the error's own text.
 */
// The Admin SDK reports Firestore failures with numeric gRPC codes.
const GRPC_CODES: Record<number, string> = {4: "deadline-exceeded",
  5: "not-found", 6: "already-exists", 7: "permission-denied",
  8: "resource-exhausted", 9: "failed-precondition", 10: "aborted",
  13: "internal", 14: "unavailable"};

export function recordFailureLog(error: unknown):
  {message: string; code: string} {
  const raw = (error as {code?: unknown} | null)?.code;
  const code = typeof raw === "number" ? GRPC_CODES[raw] ?? "" :
    typeof raw === "string" ? raw.toLowerCase().replace(/_/gu, "-") : "";
  return {message: RECORD_FAILED_MESSAGE,
    code: FAILURE_CODES.has(code) ? code : "unknown"};
}

/**
 * The tracked outreach link, `<site>/go/<token>`
 * (admin/sales/outreachLinks.ts).
 * Every request gets the same uncached redirect to the host page, whether or
 * not the token is known and whether or not recording works. Sets no cookie;
 * its only log line is the fixed failure message. The IP address feeds only
 * the in-memory rate limit and is not written to Sales records; the
 * platform's request log still records the request (docs/data_contracts.md).
 */
export const openOutreachLink = onRequest(
  {region: "asia-south1", maxInstances: 10, timeoutSeconds: 10,
    cors: false, invoker: "public"},
  async (request, response) => {
    response.set("Cache-Control", "private, no-store");
    response.set("X-Robots-Tag", "noindex, nofollow");
    response.set("Referrer-Policy", "no-referrer");
    response.set("X-Content-Type-Options", "nosniff");
    if ((request.method === "GET" || request.method === "HEAD") &&
        checkIpRateLimit(request.ip ?? "unknown", 30, 60 * 1000)) {
      try {
        await recordOutreachLinkOpen(admin.firestore(), request.path, {
          method: request.method,
          userAgent: header(request.headers["user-agent"]),
          purpose: header(request.headers["sec-purpose"]) ??
            header(request.headers["purpose"]),
        }, new Date());
      } catch (error) {
        // The visitor still lands on the page; the failure stays visible.
        const failure = recordFailureLog(error);
        logger.error(failure.message, {code: failure.code});
      }
    }
    response.redirect(302, OUTREACH_LINK_DESTINATION);
  }
);
