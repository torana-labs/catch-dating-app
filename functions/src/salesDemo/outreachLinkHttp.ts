import * as admin from "firebase-admin";
import {onRequest} from "firebase-functions/v2/https";
import {checkIpRateLimit} from "../shared/rateLimit";
import {OUTREACH_LINK_DESTINATION, recordOutreachLinkOpen} from
  "../admin/sales/outreachLinks";

function header(value: string | string[] | undefined): string | null {
  return typeof value === "string" ? value : null;
}

/**
 * The tracked outreach link, `<site>/go/<token>`
 * (admin/sales/outreachLinks.ts).
 * Every request gets the same uncached redirect to the host page, whether or
 * not the token is known and whether or not recording works. Sets no cookie
 * and logs nothing itself. The IP address feeds only the in-memory rate
 * limit and is not written to Sales records; the platform's request log
 * still records the request (docs/data_contracts.md).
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
      } catch {
        // The visitor still lands on the page.
      }
    }
    response.redirect(302, OUTREACH_LINK_DESTINATION);
  }
);
