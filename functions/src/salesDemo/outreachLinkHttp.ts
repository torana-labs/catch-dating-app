import {onRequest} from "firebase-functions/v2/https";

/**
 * Holds the `/go/` address until Hosting points it at `openLink`
 * (publicPages/openLink.ts), then goes. Every link sent before then leads to
 * the host page, so it sends visitors there and records nothing.
 */
export const openOutreachLink = onRequest(
  {region: "asia-south1", maxInstances: 10, timeoutSeconds: 10,
    cors: false, invoker: "public"},
  (_request, response) => {
    response.set("Cache-Control", "private, no-store");
    response.set("X-Robots-Tag", "noindex, nofollow");
    response.set("Referrer-Policy", "no-referrer");
    response.set("X-Content-Type-Options", "nosniff");
    response.redirect(302, "/host/");
  }
);
