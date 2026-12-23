/* eslint-disable max-len */
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import {test} from "node:test";
import {FakeFirestore} from "../../shared/testing/fakeFirestore";
import {handleMcp, type McpDoor} from "./mcp";
import {
  accessGrant, decideConnection, handleOAuth, readPendingConnection,
  requestedScope, type DoorRequest, type DoorResponse, type OAuthDoor,
} from "./oauth";

// The shared door code on its own: a door with several scopes, whose
// approval names a member and an organizer, as the organizer door will.

const NOW = new Date("2026-12-21T10:00:00.000Z");
const ISSUER = "https://door.example.test";

const DOOR: OAuthDoor = {
  collections: {clients: "doorClients", requests: "doorRequests",
    grants: "doorGrants", budgets: "doorBudgets"},
  classification: "door_private",
  scopes: ["events:read", "people.contacts:read", "drafts:write"],
  resourceName: "Example door",
  defaultOrigin: ISSUER,
  allowedHosts: () => ["door.example.test"],
  consentPath: "/agents/connect",
  tokenPrefix: "ex",
};

type Data = Record<string, unknown>;

function call(method: string, path: string, options: {
  body?: unknown; query?: Data; headers?: Record<string, string>;
} = {}) {
  const reply: {status: number; body: unknown; headers: Record<string, string>;
    location?: string} = {status: 200, body: undefined, headers: {}};
  const req = {method, path, body: options.body ?? {},
    query: options.query ?? {}, protocol: "https",
    headers: {"x-forwarded-host": "door.example.test",
      ...(options.headers ?? {})}} as unknown as DoorRequest;
  const res = {
    status(code: number) {
      reply.status = code; return this;
    },
    json(value: unknown) {
      reply.body = value; return this;
    },
    set(name: string, value: string) {
      reply.headers[name.toLowerCase()] = value; return this;
    },
    end() {
      return this;
    },
    redirect(code: number, location: string) {
      reply.status = code; reply.location = location; return this;
    },
  } as unknown as DoorResponse;
  return {req, res, reply};
}

function fixture() {
  const db = new FakeFirestore();
  const deps = {db: db as unknown as FirebaseFirestore.Firestore,
    now: () => NOW};
  const calls: Array<{name: string; subject: Data}> = [];
  const mcpDoor: McpDoor = {
    oauth: DOOR,
    serverInfo: {name: "example", title: "Example"},
    instructions: "Example tools.",
    describeError: (error) => error instanceof Error &&
      error.message.startsWith("refused:") ? error.message :
      "Unavailable.",
    refusalCode: (error) => error instanceof Error &&
      error.message.startsWith("refused:") ? "refused" : null,
    open: (grant, current) => ({
      listTools: async () => String(grant.subject.scope).split(" ")
        .map((scope) => ({name: scope.replace(/\W/gu, "_"), title: scope,
          description: scope, inputSchema: {type: "object"},
          annotations: {readOnlyHint: true, destructiveHint: false,
            idempotentHint: false, openWorldHint: false}})),
      callTool: async (name) => {
        if (name === "boom") throw new Error("internal detail");
        if (name === "refuse") throw new Error("refused: not yours");
        if (name !== "events_read") return null;
        if (!await current()) throw new Error("refused: revoked");
        calls.push({name, subject: grant.subject});
        return {events: 2};
      },
    }),
  };
  return {db, deps, mcpDoor, calls};
}

const VERIFIER = "v".repeat(48);
const CHALLENGE = createHash("sha256").update(VERIFIER).digest("base64url");
const REDIRECT = "https://agent.example.test/callback";

async function authServer(f: ReturnType<typeof fixture>, method: string,
  path: string, options: Parameters<typeof call>[2] = {}) {
  const request = call(method, path, options);
  assert.equal(await handleOAuth(request.req, request.res, f.deps, DOOR), true);
  return request.reply;
}

async function mcp(f: ReturnType<typeof fixture>, token: string,
  body: Data) {
  const request = call("POST", "/mcp", {body,
    headers: {authorization: `Bearer ${token}`}});
  assert.equal(await handleMcp(request.req, request.res, f.deps, f.mcpDoor),
    true);
  return request.reply;
}

async function connect(f: ReturnType<typeof fixture>, scope?: string,
  redirectUri = REDIRECT) {
  const registered = await authServer(f, "POST", "/oauth/register", {body: {
    client_name: "Example Agent", redirect_uris: [redirectUri]}});
  const clientId = (registered.body as {client_id: string}).client_id;
  const authorized = await authServer(f, "GET", "/oauth/authorize", {query: {
    response_type: "code", client_id: clientId, redirect_uri: redirectUri,
    code_challenge: CHALLENGE, code_challenge_method: "S256",
    state: "s", ...(scope === undefined ? {} : {scope})}});
  return {clientId, location: new URL(authorized.location as string)};
}

test("a client asks for any of the door's scopes, or all of them", () => {
  assert.equal(requestedScope(DOOR, undefined),
    "events:read people.contacts:read drafts:write");
  assert.equal(requestedScope(DOOR, "drafts:write  events:read"),
    "events:read drafts:write");
  assert.equal(requestedScope(DOOR, "events:read money:read"), null);
  assert.equal(requestedScope(DOOR, " "), null);
});

test("metadata lists the door's scopes and an unknown scope goes back to the client", async () => {
  const f = fixture();
  const metadata = await authServer(f, "GET", "/.well-known/oauth-authorization-server");
  assert.deepEqual((metadata.body as Data).scopes_supported, DOOR.scopes);
  const resource = await authServer(f, "GET", "/.well-known/oauth-protected-resource/mcp");
  assert.equal((resource.body as Data).resource_name, "Example door");
  const {location} = await connect(f, "events:read money:read");
  assert.equal(location.origin + location.pathname, REDIRECT);
  assert.equal(location.searchParams.get("error"), "invalid_scope");
});

test("an app's own address can't pass for a website on the consent page", async () => {
  const f = fixture();
  const {location} = await connect(f, "events:read",
    "exampleagent://agent.example.test/callback");
  const pending = await readPendingConnection(f.deps, DOOR,
    location.searchParams.get("connect") as string);
  assert.equal(pending.redirectHost, "exampleagent://agent.example.test");
});

test("an approval binds the door's own subject, and tokens carry it to MCP", async () => {
  const f = fixture();
  const {clientId, location} = await connect(f, "drafts:write events:read");
  assert.equal(location.origin + location.pathname, `${ISSUER}/agents/connect`);
  const requestId = location.searchParams.get("connect") as string;
  const pending = await readPendingConnection(f.deps, DOOR, requestId);
  assert.deepEqual(pending.scopes, ["events:read", "drafts:write"]);
  assert.equal(pending.redirectHost, "agent.example.test");
  // Approving needs a subject; the person may grant fewer scopes than asked.
  await assert.rejects(decideConnection(f.deps, DOOR, "member-uid",
    {requestId, decision: "approve"}), /what the connection acts as/u);
  const {redirectUrl} = await decideConnection(f.deps, DOOR, "member-uid", {
    requestId, decision: "approve",
    subject: async (_tx, request) => {
      assert.equal(request.scope, "events:read drafts:write");
      return {memberUid: "member-uid", organizerId: "organizer-one",
        scope: "events:read"};
    }});
  const code = new URL(redirectUrl).searchParams.get("code") as string;
  const token = await authServer(f, "POST", "/oauth/token", {body: {
    grant_type: "authorization_code", code, code_verifier: VERIFIER,
    redirect_uri: REDIRECT, client_id: clientId}});
  const tokens = token.body as {access_token: string; refresh_token: string;
    scope: string};
  assert.equal(tokens.scope, "events:read");
  assert.match(tokens.access_token, /^ex_at_/u);
  const grant = await accessGrant(f.deps, DOOR, tokens.access_token,
    `${ISSUER}/mcp`);
  assert.deepEqual(grant?.subject, {memberUid: "member-uid",
    organizerId: "organizer-one", scope: "events:read"});
  assert.equal(grant?.approvedBy, "member-uid");

  const init = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 1,
    method: "initialize"});
  assert.deepEqual((init.body as {result: Data}).result.serverInfo,
    {...f.mcpDoor.serverInfo, version: "local"});
  const listed = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 2,
    method: "tools/list"});
  assert.deepEqual((listed.body as {result: {tools: Array<{name: string}>}})
    .result.tools.map((tool) => tool.name), ["events_read"]);
  const ran = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 3,
    method: "tools/call", params: {name: "events_read", arguments: {}}});
  assert.deepEqual((ran.body as {result: Data}).result.structuredContent,
    {events: 2});
  assert.equal(f.calls[0].subject.organizerId, "organizer-one");
  const unknown = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 4,
    method: "tools/call", params: {name: "drafts_write", arguments: {}}});
  assert.equal((unknown.body as {error: {code: number}}).error.code, -32602);
  // A door's error message reaches the agent; internal detail never does.
  const refused = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 5,
    method: "tools/call", params: {name: "refuse", arguments: {}}});
  assert.deepEqual((refused.body as {result: Data}).result.content,
    [{type: "text", text: "refused: not yours"}]);
  const boom = await mcp(f, tokens.access_token, {jsonrpc: "2.0", id: 6,
    method: "tools/call", params: {name: "boom", arguments: {}}});
  assert.deepEqual((boom.body as {result: Data}).result.content,
    [{type: "text", text: "Unavailable."}]);

  // Refresh keeps the subject; revoking any token ends the approval.
  const refreshed = await authServer(f, "POST", "/oauth/token", {body: {
    grant_type: "refresh_token", refresh_token: tokens.refresh_token,
    client_id: clientId}});
  const next = refreshed.body as {access_token: string; scope: string};
  assert.equal(next.scope, "events:read");
  assert.deepEqual((await accessGrant(f.deps, DOOR, next.access_token,
    `${ISSUER}/mcp`))?.subject.organizerId, "organizer-one");
  await authServer(f, "POST", "/oauth/revoke", {body: {token: next.access_token}});
  const after = await mcp(f, next.access_token, {jsonrpc: "2.0", id: 7,
    method: "ping"});
  assert.equal(after.status, 401);
});

test("a 2026-07-28 client is answered in its version, and an unknown one is told which we have", async () => {
  const f = fixture();
  const {clientId, location} = await connect(f);
  const {redirectUrl} = await decideConnection(f.deps, DOOR, "member-uid", {
    requestId: location.searchParams.get("connect") as string, decision: "approve",
    subject: async () => ({memberUid: "member-uid", organizerId: "organizer-one", scope: "events:read"})});
  const token = (await authServer(f, "POST", "/oauth/token", {body: {
    grant_type: "authorization_code", code_verifier: VERIFIER, redirect_uri: REDIRECT, client_id: clientId,
    code: new URL(redirectUrl).searchParams.get("code")}})).body as {access_token: string};
  const VERSION = "2026-07-28";
  const send = async (method: string, params: Data = {}, headers: Record<string, string> = {}) => {
    const request = call("POST", "/mcp", {
      body: {jsonrpc: "2.0", id: 9, method, params: {...params,
        _meta: {"io.modelcontextprotocol/protocolVersion": VERSION}}},
      headers: {"authorization": `Bearer ${token.access_token}`,
        "mcp-protocol-version": VERSION, "mcp-method": method,
        ...(params.name ? {"mcp-name": String(params.name)} : {}), ...headers}});
    await handleMcp(request.req, request.res, f.deps, f.mcpDoor);
    return {status: request.reply.status, ...(request.reply.body as
      {id: number; result: Data; error: {code: number; data?: Data}})};
  };
  const _meta = {"io.modelcontextprotocol/serverInfo": {...f.mcpDoor.serverInfo, version: "local"}};
  const uncached = {ttlMs: 0, cacheScope: "private"};
  const supported = [VERSION, "2025-11-25", "2025-06-18", "2025-03-26"];
  const found = await send("server/discover");
  assert.deepEqual([found.status, found.result], [200, {resultType: "complete", supportedVersions: supported,
    capabilities: {tools: {listChanged: false}}, instructions: "Example tools.", ...uncached, _meta}]);
  const {tools, ...listed} = (await send("tools/list")).result;
  assert.deepEqual([(tools as unknown[]).length, listed], [1, {resultType: "complete", ...uncached, _meta}]);
  const encoded = `=?base64?${Buffer.from("events_read").toString("base64")}?=`;
  for (const headers of [{}, {"mcp-name": encoded}] as Array<Record<string, string>>) {
    const ran = await send("tools/call", {name: "events_read", arguments: {}}, headers);
    assert.deepEqual([ran.result.resultType, ran.result.structuredContent], ["complete", {events: 2}]);
  }
  assert.equal((await send("tools/call", {name: "refuse"})).result.isError, true);
  // That version has no handshake and no ping.
  for (const method of ["initialize", "ping", "resources/list"]) {
    const gone = await send(method);
    assert.deepEqual([gone.status, gone.error.code], [404, -32601], method);
  }
  // A header that disagrees with the body runs nothing.
  const ran = f.calls.length;
  for (const headers of [{"mcp-method": "tools/list"}, {"mcp-name": "refuse"},
    {"mcp-protocol-version": "2025-11-25"}] as Array<Record<string, string>>) {
    const refused = await send("tools/call", {name: "events_read", arguments: {}}, headers);
    assert.deepEqual([refused.status, refused.error.code, refused.id], [400, -32020, 9]);
  }
  assert.equal(f.calls.length, ran);
  const later = await send("tools/list", {}, {"mcp-protocol-version": "2099-01-01"});
  assert.deepEqual([later.status, later.id, later.error.code, later.error.data],
    [400, 9, -32022, {supported, requested: "2099-01-01"}]);
});

test("revoking a long-lived connection reaches its live tokens, however many used ones it left", async () => {
  const f = fixture();
  const {clientId, location} = await connect(f, "events:read");
  const {redirectUrl} = await decideConnection(f.deps, DOOR, "member-uid", {
    requestId: location.searchParams.get("connect") as string,
    decision: "approve", subject: async () => ({scope: "events:read"})});
  const token = await authServer(f, "POST", "/oauth/token", {body: {
    grant_type: "authorization_code",
    code: new URL(redirectUrl).searchParams.get("code"),
    code_verifier: VERIFIER, redirect_uri: REDIRECT, client_id: clientId}});
  const live = (token.body as {access_token: string}).access_token;
  const {familyId} = await accessGrant(f.deps, DOOR, live, `${ISSUER}/mcp`) as
    {familyId: string};
  // Hourly refreshes leave a used token each; these sort before any hash.
  for (let index = 0; index < 500; index++) {
    await f.deps.db.collection("doorGrants").doc(`!used-${index}`)
      .set({familyId, kind: "refresh", used: true, revoked: false});
  }
  await authServer(f, "POST", "/oauth/revoke", {body: {token: live}});
  assert.equal(await accessGrant(f.deps, DOOR, live, `${ISSUER}/mcp`), null);
});

test("a token from another door is not accepted", async () => {
  const f = fixture();
  const other = await mcp(f, `sa_at_${"x".repeat(43)}`, {jsonrpc: "2.0",
    id: 1, method: "ping"});
  assert.equal(other.status, 401);
  assert.match(other.headers["www-authenticate"],
    /scope="events:read people.contacts:read drafts:write", error="invalid_token"/u);
});
