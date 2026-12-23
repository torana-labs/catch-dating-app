import * as admin from "firebase-admin";
import {onRequest} from "firebase-functions/v2/https";
import {listingSuppressionHmacKey} from "../listingSuppressions/registry";
import {assistantDeps} from "./dispatch";
import {createSalesAssistantGateway} from "./gateway";
import {handleMcp} from "./mcp";
import {handleOAuth} from "./oauth";

/**
 * The Sales assistant door: the versioned HTTP API (/v1), and, through the
 * Admin site's Hosting rewrites, the MCP endpoint (/mcp) with its OAuth
 * server (/oauth, /.well-known). Deploy after server-only Firestore rules
 * and client onboarding review.
 */
export const salesAssistant = onRequest({
  region: "asia-south1", invoker: "public", cors: false,
  maxInstances: 10, timeoutSeconds: 30,
  // hosts.add and the outreach queue check the do-not-list.
  secrets: [listingSuppressionHmacKey],
}, async (req, res) => {
  const deps = assistantDeps({
    db: admin.firestore(),
    verifyIdToken: (token) => admin.auth().verifyIdToken(token, true),
    getUser: (uid) => admin.auth().getUser(uid),
    now: () => new Date(),
  });
  if (await handleOAuth(req, res, {db: deps.db, now: deps.now})) return;
  if (await handleMcp(req, res, deps)) return;
  await createSalesAssistantGateway(deps)(req, res);
});
