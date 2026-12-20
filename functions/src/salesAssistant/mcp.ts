import type {Request, Response} from "express";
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
  accessTokenClient, issuerFor, MCP_SCOPE, protectedResourceMetadataUrl,
  resourceFor,
} from "./oauth";

// The MCP door: the same delegated Sales actions as the HTTP API, as MCP
// tools over Streamable HTTP (JSON responses, no server stream). An OAuth
// access token (oauth.ts) names one assistant client; each request resolves
// that client's live delegation and runs every check the HTTP API runs.

export const MCP_PROTOCOL_VERSIONS = ["2025-11-25", "2025-06-18",
  "2025-03-26"] as const;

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
export function toolsFor(allowedActions: readonly string[]) {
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

interface RpcRequest {
  jsonrpc: "2.0";
  id?: string | number | null;
  method: string;
  params?: Record<string, unknown>;
}

function rpcResult(id: RpcRequest["id"], result: unknown) {
  return {jsonrpc: "2.0", id: id ?? null, result};
}

function rpcError(id: RpcRequest["id"], code: number, message: string) {
  return {jsonrpc: "2.0", id: id ?? null, error: {code, message}};
}

function challenge(res: Response, issuer: string, invalid: boolean): void {
  res.set("WWW-Authenticate", `Bearer resource_metadata="${
    protectedResourceMetadataUrl(issuer)}", scope="${MCP_SCOPE}"${
    invalid ? ", error=\"invalid_token\"" : ""}`);
  res.status(401).json({error: invalid ? "invalid_token" : "unauthorized"});
}

function message(error: unknown): string {
  return error instanceof GatewayError || error instanceof HttpsError ?
    error.message : "The Sales service is unavailable. Try again.";
}

export type McpDeps = AssistantGatewayDeps & {allowedHosts?: readonly string[]};

/** Serves POST /mcp. Returns false for any other path. */
export async function handleMcp(req: Request, res: Response,
  deps: McpDeps): Promise<boolean> {
  if (req.path !== "/mcp") return false;
  res.set("Cache-Control", "no-store");
  const issuer = issuerFor(req, deps.allowedHosts);
  // A browser page on another site must not drive this endpoint (DNS
  // rebinding); MCP clients call it from their servers, with no Origin.
  const origin = req.headers.origin;
  if (origin !== undefined && origin !== issuer) {
    res.status(403).json({error: "Origin not allowed."});
    return true;
  }
  if (req.method !== "POST") {
    res.set("Allow", "POST");
    res.status(405).json({error: "Use POST; this server opens no stream."});
    return true;
  }
  const version = req.headers["mcp-protocol-version"];
  if (typeof version === "string" &&
      !(MCP_PROTOCOL_VERSIONS as readonly string[]).includes(version)) {
    res.status(400).json({error: "Unsupported MCP protocol version."});
    return true;
  }
  const header = req.headers.authorization;
  if (typeof header !== "string" || !header.startsWith("Bearer ")) {
    challenge(res, issuer, false);
    return true;
  }
  const accessToken = header.slice("Bearer ".length);
  const resource = resourceFor(issuer);
  const grant = await accessTokenClient({db: deps.db, now: deps.now},
    accessToken, resource);
  if (!grant) {
    challenge(res, issuer, true);
    return true;
  }
  const body = req.body as RpcRequest | unknown;
  if (!body || typeof body !== "object" || Array.isArray(body) ||
      (body as RpcRequest).jsonrpc !== "2.0" ||
      typeof (body as RpcRequest).method !== "string") {
    res.status(400).json(rpcError(null, -32600, "Invalid request."));
    return true;
  }
  const rpc = body as RpcRequest;
  if (rpc.id === undefined) {
    // A notification (initialized, cancelled): nothing to answer.
    res.status(202).end();
    return true;
  }
  // The client's current uid, re-read for every check: a revoked token or a
  // deactivated client stops a call even mid-flight.
  const identity = async (): Promise<string> => {
    const live = await accessTokenClient({db: deps.db, now: deps.now},
      accessToken, resource);
    const client = live ? (await deps.db.collection("assistantClients")
      .doc(live.clientId).get()).data() : null;
    if (!live || live.clientId !== grant.clientId || !client ||
        client.active !== true || typeof client.authUid !== "string") {
      throw new GatewayError(403, "Client identity changed.");
    }
    return client.authUid;
  };
  const scope = async (action: string | null): Promise<DelegatedScope> => {
    const clientUid = await identity();
    const delegationId = await liveDelegationId(deps.db, grant.clientId,
      deps.now());
    if (!delegationId) {
      throw new GatewayError(403, "This assistant has no active delegation.");
    }
    return delegatedPrincipal(deps, {clientId: grant.clientId, clientUid,
      delegationId}, action);
  };
  res.status(200).json(await answer(rpc, deps, scope, identity));
  return true;
}

async function answer(rpc: RpcRequest, deps: McpDeps,
  scope: (action: string | null) => Promise<DelegatedScope>,
  identity: () => Promise<string>): Promise<unknown> {
  switch (rpc.method) {
  case "initialize": {
    const asked = rpc.params?.protocolVersion;
    const protocolVersion = typeof asked === "string" &&
      (MCP_PROTOCOL_VERSIONS as readonly string[]).includes(asked) ?
      asked : MCP_PROTOCOL_VERSIONS[0];
    return rpcResult(rpc.id, {protocolVersion,
      capabilities: {tools: {listChanged: false}},
      serverInfo: {name: "sales-assistant", title: "Sales assistant",
        version: "1.0.0"},
      instructions: "Sales tools for one assistant account. You act under " +
        "a delegation the Owner issued: only its actions and hosts are " +
        "available, and every write is recorded under your account. " +
        "Outreach: call outreach_next, send each message exactly as " +
        "written to its recipient, then call outreach_confirm."});
  }
  case "ping":
    return rpcResult(rpc.id, {});
  case "tools/list": {
    try {
      const {principal} = await scope(null);
      return rpcResult(rpc.id, {tools: toolsFor(principal.allowedActions)});
    } catch (error) {
      return rpcError(rpc.id, -32001, message(error));
    }
  }
  case "tools/call": {
    const action = actionFor(rpc.params?.name);
    if (!action) return rpcError(rpc.id, -32602, "Unknown tool.");
    const args = rpc.params?.arguments ?? {};
    if (!args || typeof args !== "object" || Array.isArray(args)) {
      return rpcError(rpc.id, -32602, "Tool arguments must be an object.");
    }
    const payload = args as Record<string, unknown>;
    try {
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
      const structured = result && typeof result === "object" &&
        !Array.isArray(result) ? result as Record<string, unknown> :
        {result};
      return rpcResult(rpc.id, {
        content: [{type: "text", text: JSON.stringify(structured)}],
        structuredContent: structured});
    } catch (error) {
      return rpcResult(rpc.id, {isError: true,
        content: [{type: "text", text: message(error)}]});
    }
  }
  default:
    return rpcError(rpc.id, -32601, "Method not found.");
  }
}
