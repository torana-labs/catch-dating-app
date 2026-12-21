import {HttpsError} from "firebase-functions/v2/https";
import {SALES_ACTION_SCHEMAS, SALES_READ_SCHEMAS} from "../admin/sales/schemas";
import type {SalesMutationAction, SalesReadAction} from "../admin/sales/types";
import {ASSISTANT_ACTIONS, READ_ACTIONS} from "./actions";
import {DEMO_SCHEMAS} from "./demoSchemas";
import {DRAFTING_SCHEMAS} from "./draftingSchemas";
import {
  assertPayload, chargeBudget, createSalesAssistantAuthorization,
  delegatedPrincipal, GatewayError, type AssistantGatewayDeps,
  type DelegatedScope,
} from "./gateway";
import {
  handleMcp as handleDoorMcp, type McpDoor, type McpTool,
} from "../platform/agentAccess/mcp";
import type {
  AccessGrant, DoorRequest, DoorResponse,
} from "../platform/agentAccess/oauth";
import {SALES_OAUTH_DOOR} from "./oauth";

// The Sales MCP door: the same delegated Sales actions as the HTTP API, as
// MCP tools. The protocol and the OAuth server are shared by every agent
// door (platform/agentAccess). An access token names one assistant client;
// each request resolves that client's live delegation and runs every check
// the HTTP API runs.

const TOOL_DESCRIPTIONS: Record<string, string> = {
  "hosts.search": "Search the hosts this delegation covers by name.",
  "hosts.get": "Read one host's Sales account, contacts and history.",
  "tasks.list": "List open Sales tasks for a host.",
  "opportunities.list": "List a host's deals.",
  "fields.list": "List the private Sales fields this delegation may set.",
  "receipts.get": "Read the receipt of an earlier write by its requestId.",
  "outreach.status": "Today's new-conversation count against the daily " +
    "limit, and how many approved messages are waiting.",
  "activities.log": "Log a call, message or meeting on a host. Log the " +
    "host's reply as type reply: it closes the follow-ups of messages sent " +
    "before it and moves the deal into conversation.",
  "tasks.upsert": "Create or update a Sales task.",
  "opportunities.upsert": "Create or update a deal.",
  "fields.create": "Create a private Sales field.",
  "fields.setValue": "Set a private Sales field on a host.",
  "evidence.propose": "Propose research evidence for a Sales employee " +
    "to review.",
  "outreach.next": "Lease the next approved messages to send. Each comes " +
    "with its recipient and exact text; send it exactly as written, then " +
    "report it with outreach_confirm before the lease ends.",
  "outreach.confirm": "Report whether a leased message was sent.",
  "drafting.catalog": "Read a host's clauses and the evidence behind them, " +
    "to choose clauses for a draft. The Owner's templates come with " +
    "outreach_status.",
  "drafting.saveClause": "Save a clause for a host. Your own wording is " +
    "saved for an employee to approve; a clause that repeats an Owner " +
    "template word for word, with its templateId, is approved by it.",
  "drafting.generate": "Ask for a draft built only from a host's approved " +
    "clauses. An employee reviews the exact text before it can be sent.",
  "drafting.job": "Read the draft a drafting_generate request made.",
  "demos.capability": "Read the demo gate: the evidenceRevision a " +
    "blueprint must carry and the reviewed form templates.",
  "demos.blueprint": "Read one of a host's demo blueprints.",
  "demos.saveBlueprint": "Save a draft demo blueprint for a host: the " +
    "preview copy, the form review, field mappings and a setup plan. To " +
    "rebuild the host's own form, give setupPlan {mode: imported, form} " +
    "with every question as you read it; questions native forms can't " +
    "hold are refused. The Admin Owner reviews every draft before any " +
    "invitation; reviewed blueprints are read-only to you.",
};

const WRITE_NOTE = " Writes need a requestId you choose (8 to 96 letters, " +
  "digits, dots, colons, underscores or hyphens); send the same one again " +
  "to retry safely.";

export function toolName(action: string): string {
  return action.replace(/\./gu, "_");
}

function actionFor(name: unknown): string | null {
  if (typeof name !== "string") return null;
  return ASSISTANT_ACTIONS.find((action) => toolName(action) === name) ?? null;
}

function isRead(action: string): boolean {
  return READ_ACTIONS.includes(action as typeof READ_ACTIONS[number]);
}

/** The MCP tools one delegation may call. */
export function toolsFor(allowedActions: readonly string[]): McpTool[] {
  return ASSISTANT_ACTIONS.filter((action) => allowedActions.includes(action))
    .map((action) => {
      const read = isRead(action);
      const inputSchema = DRAFTING_SCHEMAS[action] ??
    DEMO_SCHEMAS[action] ?? (read ?
        SALES_READ_SCHEMAS[action as SalesReadAction] :
        SALES_ACTION_SCHEMAS[action as SalesMutationAction]);
      return {
        name: toolName(action),
        title: action,
        description: `${TOOL_DESCRIPTIONS[action] ?? action}${read ? "" :
          WRITE_NOTE}`,
        inputSchema: inputSchema ?? {type: "object"},
        annotations: {readOnlyHint: read, destructiveHint: false,
          idempotentHint: !read, openWorldHint: false},
      };
    });
}

/** The newest delegation of a client that is neither revoked nor expired. */
export async function liveDelegationId(db: FirebaseFirestore.Firestore,
  clientId: string, now: Date): Promise<string | null> {
  const docs = (await db.collection("assistantDelegations")
    .where("clientId", "==", clientId).limit(20).get()).docs;
  const live = docs.map((doc) => ({id: doc.id, data: doc.data()}))
    .filter(({data}) => data.revoked !== true &&
      Date.parse(String(data.expiresAt)) > now.getTime())
    .sort((a, b) => Date.parse(String(b.data.expiresAt)) -
      Date.parse(String(a.data.expiresAt)));
  return live[0]?.id ?? null;
}

function message(error: unknown): string {
  return error instanceof GatewayError || error instanceof HttpsError ?
    error.message : "The Sales service is unavailable. Try again.";
}

export type McpDeps = AssistantGatewayDeps & {allowedHosts?: readonly string[]};

/** The Sales door: one assistant client's live delegation, as MCP tools. */
export function salesMcpDoor(deps: McpDeps): McpDoor {
  return {
    oauth: SALES_OAUTH_DOOR,
    serverInfo: {name: "sales-assistant", title: "Sales assistant",
      version: "1.0.0"},
    instructions: "Sales tools for one assistant account. You act under " +
      "a delegation the Owner issued: only its actions and hosts are " +
      "available, and every write is recorded under your account. " +
      "Outreach: call outreach_next, send each message exactly as " +
      "written to its recipient, then call outreach_confirm.",
    describeError: message,
    open: (grant, current) => salesSession(deps, grant, current),
  };
}

function salesSession(deps: McpDeps, grant: AccessGrant,
  current: () => Promise<AccessGrant | null>) {
  const clientId = String(grant.subject.clientId);
  // The client's current uid, re-read for every check: a revoked token or a
  // deactivated client stops a call even mid-flight.
  const identity = async (): Promise<string> => {
    const live = await current();
    const client = live ? (await deps.db.collection("assistantClients")
      .doc(clientId).get()).data() : null;
    if (!live || live.subject.clientId !== clientId || !client ||
        client.active !== true || typeof client.authUid !== "string") {
      throw new GatewayError(403, "Client identity changed.");
    }
    return client.authUid;
  };
  const scope = async (action: string | null): Promise<DelegatedScope> => {
    const clientUid = await identity();
    const delegationId = await liveDelegationId(deps.db, clientId,
      deps.now());
    if (!delegationId) {
      throw new GatewayError(403, "This assistant has no active delegation.");
    }
    return delegatedPrincipal(deps, {clientId, clientUid, delegationId},
      action);
  };
  return {
    listTools: async () => toolsFor((await scope(null)).principal
      .allowedActions),
    callTool: async (name: string, payload: Record<string, unknown>) => {
      const action = actionFor(name);
      if (!action) return null;
      const delegated = await scope(action);
      assertPayload(action, payload, delegated.principal);
      await chargeBudget(deps.db, delegated.principal, delegated, deps.now());
      const authorization = createSalesAssistantAuthorization(deps, identity);
      const result = isRead(action) ?
        await deps.executeRead(deps.db, delegated.principal, action, payload,
          authorization) :
        await deps.executeAction(deps.db, delegated.principal, action,
          payload, deps.now(), authorization);
      if (isRead(action)) {
        await authorization.authorizeRead(deps.db, delegated.principal,
          action, typeof payload.organizerId === "string" ?
            payload.organizerId : null);
      }
      return result && typeof result === "object" && !Array.isArray(result) ?
        result as Record<string, unknown> : {result};
    },
  };
}

/** Serves POST /mcp for the Sales door. Returns false for any other path. */
export function handleMcp(req: DoorRequest, res: DoorResponse,
  deps: McpDeps): Promise<boolean> {
  return handleDoorMcp(req, res, {db: deps.db, now: deps.now,
    allowedHosts: deps.allowedHosts}, salesMcpDoor(deps));
}
