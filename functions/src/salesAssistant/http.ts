import * as admin from "firebase-admin";
import {onRequest} from "firebase-functions/v2/https";
import {listingSuppressionHmacKey} from "../listingSuppressions/registry";
import {ADMIN_AGENT_CALLABLES} from "../admin/agentDoor/callables";
import {adminSession} from "../admin/agentDoor/session";
import {assistantDeps} from "./dispatch";
import {createSalesAssistantGateway} from "./gateway";
import {handleMcp, type AdminTools} from "./mcp";
import {handleOAuth} from "./oauth";

/**
 * The Admin agent door: through the Admin site's Hosting rewrites, the MCP
 * endpoint (/mcp) with its OAuth server (/oauth, /.well-known), and Sales'
 * versioned HTTP API (/v1). It keeps the name it had when Sales was its only
 * area, so connected assistants keep working. Payment keys stay out of it:
 * only a person's approval runs what needs them
 * (admin/agentDoor/requestCallables.ts). The boundary map counts this file
 * as Admin's; it sits here because the function deploys with Sales.
 */
export const salesAssistant = onRequest({
  region: "asia-south1", invoker: "public", cors: false,
  // The slowest report Admin offers may take two minutes.
  maxInstances: 10, timeoutSeconds: 120, memory: "1GiB",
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
  const adminTools: AdminTools = (connection) => adminSession({
    db: deps.db, now: deps.now, getUser: deps.getUser,
    callables: ADMIN_AGENT_CALLABLES, ...connection}, connection.clientId);
  if (await handleMcp(req, res, {...deps, adminTools})) return;
  await createSalesAssistantGateway(deps)(req, res);
});
