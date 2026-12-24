import * as admin from "firebase-admin";
import type {Request, Response} from "express";
import {assistantDeps} from "./dispatch";
import {createSalesAssistantGateway} from "./gateway";
import {handleMcp, type AdminTools} from "./mcp";
import {handleOAuth} from "./oauth";

type Deps = ReturnType<typeof assistantDeps>;

/** Admin's other areas, which this context can't import. */
export type StaffTools = (deps: Pick<Deps, "db" | "now" | "getUser">) =>
  AdminTools;

/**
 * The Admin agent door: through the Admin site's Hosting rewrites, the MCP
 * endpoint (/mcp) with its OAuth server (/oauth, /.well-known), and Sales'
 * versioned HTTP API (/v1). wiring/http.ts deploys it as salesAssistant.
 */
export async function serveAssistants(req: Request, res: Response,
  staffTools: StaffTools): Promise<void> {
  const deps = assistantDeps({
    db: admin.firestore(),
    verifyIdToken: (token) => admin.auth().verifyIdToken(token, true),
    getUser: (uid) => admin.auth().getUser(uid),
    now: () => new Date(),
  });
  if (await handleOAuth(req, res, {db: deps.db, now: deps.now})) return;
  if (await handleMcp(req, res, {...deps, adminTools: staffTools(deps)})) {
    return;
  }
  await createSalesAssistantGateway(deps)(req, res);
}
