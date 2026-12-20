import * as admin from "firebase-admin";
import {onRequest} from "firebase-functions/v2/https";
import {listingSuppressionHmacKey} from "../listingSuppressions/registry";
import {executeSalesAction, executeSalesRead} from "../admin/sales/service";
import type {
  SalesMutationAction, SalesReadAction,
} from "../admin/sales/types";
import {DRAFTING_ACTIONS, executeDrafting} from "./drafting";
import {createSalesAssistantGateway, type AssistantGatewayDeps} from
  "./gateway";
import {handleMcp} from "./mcp";
import {handleOAuth} from "./oauth";

function gatewayDeps(): AssistantGatewayDeps {
  return {
    db: admin.firestore(),
    verifyIdToken: (token) => admin.auth().verifyIdToken(token, true),
    getUser: (uid) => admin.auth().getUser(uid),
    executeRead: (db, principal, action, payload, authorization) =>
      DRAFTING_ACTIONS.includes(action) ?
        executeDrafting(db, principal, action, payload, () => new Date(),
          authorization) :
        executeSalesRead(principal, action as SalesReadAction, payload, {
          firestore: () => db, now: () => new Date(),
          ...authorization,
        }),
    executeAction: (db, principal, action, payload, now, authorization) =>
      DRAFTING_ACTIONS.includes(action) ?
        executeDrafting(db, principal, action, payload, () => new Date(),
          authorization) :
        executeSalesAction(principal, action as SalesMutationAction, payload, {
          firestore: () => db, now: () => now,
          ...authorization,
        }),
    now: () => new Date(),
  };
}

/**
 * The Sales assistant door: the versioned HTTP API (/v1), and, through the
 * Admin site's Hosting rewrites, the MCP endpoint (/mcp) with its OAuth
 * server (/oauth, /.well-known). Deploy after server-only Firestore rules
 * and client onboarding review.
 */
export const salesAssistant = onRequest({
  region: "asia-south1", invoker: "public", cors: false,
  maxInstances: 10, timeoutSeconds: 30,
  // outreach.next checks each organizer against the do-not-list.
  secrets: [listingSuppressionHmacKey],
}, async (req, res) => {
  const deps = gatewayDeps();
  if (await handleOAuth(req, res, {db: deps.db, now: deps.now})) return;
  if (await handleMcp(req, res, deps)) return;
  await createSalesAssistantGateway(deps)(req, res);
});
