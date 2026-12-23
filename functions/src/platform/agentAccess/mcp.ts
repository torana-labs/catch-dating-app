import * as logger from "firebase-functions/logger";
import {
  accessGrant, doorIssuer, protectedResourceMetadataUrl, resourceFor,
  type AccessGrant, type DoorRequest, type DoorResponse, type OAuthDeps,
  type OAuthDoor,
} from "./oauth";

// The MCP endpoint of an agent door: Streamable HTTP with JSON responses
// and no server stream (README.md). This module speaks the protocol and
// checks the access token; the door says which tools a grant gets and runs
// them.

export const MCP_PROTOCOL_VERSIONS = ["2025-11-25", "2025-06-18",
  "2025-03-26"] as const;

/** The running deploy, which Cloud Run names; a report can quote it. */
export const serverVersion = (): string => process.env.K_REVISION ?? "local";

export interface McpTool {
  name: string;
  title: string;
  description: string;
  inputSchema: unknown;
  annotations: {readOnlyHint: boolean; destructiveHint: boolean;
    idempotentHint: boolean; openWorldHint: boolean};
}

/** One MCP request's view of a grant, as the door serves it. */
export interface McpSession {
  listTools(): Promise<McpTool[]>;
  /**
   * Runs a tool and returns its structured result, or null for a tool the
   * door doesn't have. A thrown error becomes a tool error.
   */
  callTool(name: string, args: Record<string, unknown>):
    Promise<Record<string, unknown> | null>;
}

export interface McpDoor {
  oauth: OAuthDoor;
  serverInfo: {name: string; title: string};
  instructions: string;
  /**
   * The session for one request. `current` re-reads the access token, so a
   * door can stop a call mid-flight when its connection is revoked.
   */
  open(grant: AccessGrant, current: () => Promise<AccessGrant | null>):
    McpSession;
  /** The message an agent sees for an error; never internal detail. */
  describeError(error: unknown): string;
  /** The code of a refusal the door meant, or null for a fault of ours. */
  refusalCode(error: unknown): string | null;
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

function challenge(res: DoorResponse, door: OAuthDoor, issuer: string,
  invalid: boolean): void {
  res.set("WWW-Authenticate", `Bearer resource_metadata="${
    protectedResourceMetadataUrl(issuer)}", scope="${door.scopes.join(" ")}"${
    invalid ? ", error=\"invalid_token\"" : ""}`);
  res.status(401).json({error: invalid ? "invalid_token" : "unauthorized"});
}

/** Serves POST /mcp for one door. Returns false for any other path. */
export async function handleMcp(req: DoorRequest, res: DoorResponse,
  deps: OAuthDeps, door: McpDoor): Promise<boolean> {
  if (req.path !== "/mcp") return false;
  res.set("Cache-Control", "no-store");
  const issuer = doorIssuer(req, deps, door.oauth);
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
    challenge(res, door.oauth, issuer, false);
    return true;
  }
  const accessToken = header.slice("Bearer ".length);
  const resource = resourceFor(issuer);
  const current = () => accessGrant(deps, door.oauth, accessToken, resource);
  const grant = await current();
  if (!grant) {
    challenge(res, door.oauth, issuer, true);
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
  res.status(200).json(await answer(rpc, door,
    door.open(grant, current)));
  return true;
}

/** Which tool was refused and why, or our fault. Never what was sent. */
function logFailure(door: McpDoor, tool: string, error: unknown): void {
  const code = door.refusalCode(error);
  const call = {door: door.serverInfo.name, tool};
  if (code) {
    logger.info("Agent tool refused", {...call, code});
  } else {
    logger.error("Agent tool failed", call, error);
  }
}

async function answer(rpc: RpcRequest, door: McpDoor,
  session: McpSession): Promise<unknown> {
  switch (rpc.method) {
  case "initialize": {
    const asked = rpc.params?.protocolVersion;
    const protocolVersion = typeof asked === "string" &&
      (MCP_PROTOCOL_VERSIONS as readonly string[]).includes(asked) ?
      asked : MCP_PROTOCOL_VERSIONS[0];
    return rpcResult(rpc.id, {protocolVersion,
      capabilities: {tools: {listChanged: false}},
      serverInfo: {...door.serverInfo, version: serverVersion()},
      instructions: door.instructions});
  }
  case "ping":
    return rpcResult(rpc.id, {});
  case "tools/list": {
    try {
      return rpcResult(rpc.id, {tools: await session.listTools()});
    } catch (error) {
      logFailure(door, "tools/list", error);
      return rpcError(rpc.id, -32001, door.describeError(error));
    }
  }
  case "tools/call": {
    const name = rpc.params?.name;
    if (typeof name !== "string") {
      return rpcError(rpc.id, -32602, "Unknown tool.");
    }
    const args = rpc.params?.arguments ?? {};
    if (!args || typeof args !== "object" || Array.isArray(args)) {
      return rpcError(rpc.id, -32602, "Tool arguments must be an object.");
    }
    try {
      const structured = await session.callTool(name,
        args as Record<string, unknown>);
      if (structured === null) {
        return rpcError(rpc.id, -32602, "Unknown tool.");
      }
      return rpcResult(rpc.id, {
        content: [{type: "text", text: JSON.stringify(structured)}],
        structuredContent: structured});
    } catch (error) {
      logFailure(door, name, error);
      return rpcResult(rpc.id, {isError: true,
        content: [{type: "text", text: door.describeError(error)}]});
    }
  }
  default:
    return rpcError(rpc.id, -32601, "Method not found.");
  }
}
