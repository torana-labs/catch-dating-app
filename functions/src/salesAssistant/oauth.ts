/* eslint-disable max-len */
import {createHash, randomBytes, timingSafeEqual} from "node:crypto";
import {Timestamp} from "firebase-admin/firestore";
import type {Request, Response} from "express";
import {BRAND} from "../shared/generated/brand";

// The OAuth 2.1 authorization server behind the MCP door (see mcp.ts and
// README.md). An MCP client (an assistant app) registers itself, sends the Owner
// to the Admin console to approve the connection, and gets tokens bound to
// one assistant client account. The tokens never carry admin authority: each
// MCP call still resolves the client's live delegation and runs the same
// checks as the HTTP API. Every secret is stored only as its SHA-256.

export const MCP_SCOPE = "sales.assistant";
const ACCESS_SECONDS = 60 * 60;
const REFRESH_SECONDS = 30 * 24 * 60 * 60;
const CODE_SECONDS = 120;
const REQUEST_SECONDS = 10 * 60;
const CLIENT_IDLE_SECONDS = 30 * 24 * 60 * 60;
const REGISTRATIONS_PER_MINUTE = 30;
const SECRET = /^[A-Za-z0-9_-]{43,64}$/u;
const VERIFIER = /^[A-Za-z0-9._~-]{43,128}$/u;
const CHALLENGE = /^[A-Za-z0-9_-]{43}$/u;
const OPAQUE_ID = /^[A-Za-z0-9_-]{22,64}$/u;

export const OAUTH_COLLECTIONS = {
  clients: "assistantOAuthClients",
  requests: "assistantOAuthRequests",
  grants: "assistantOAuthGrants",
} as const;

export class OAuthError extends Error {
  constructor(public readonly status: number, public readonly code: string,
    message: string) {
    super(message);
  }
}

export interface OAuthDeps {
  db: FirebaseFirestore.Firestore;
  now(): Date;
  /** Hosts the Admin console is served from; the issuer is one of them. */
  allowedHosts?: readonly string[];
}

function secret(): string {
  return randomBytes(32).toString("base64url");
}

function opaqueId(): string {
  return randomBytes(18).toString("base64url");
}

export function sha256(value: string): string {
  return createHash("sha256").update(value).digest("hex");
}

function s256(verifier: string): string {
  return createHash("sha256").update(verifier).digest("base64url");
}

function equal(a: string, b: string): boolean {
  const left = Buffer.from(a);
  const right = Buffer.from(b);
  return left.length === right.length && timingSafeEqual(left, right);
}

function at(now: Date, seconds: number): Timestamp {
  return Timestamp.fromMillis(now.getTime() + seconds * 1000);
}

function millis(value: unknown): number {
  return value instanceof Timestamp ? value.toMillis() :
    value && typeof value === "object" && "toMillis" in value &&
    typeof (value as {toMillis: unknown}).toMillis === "function" ?
      (value as {toMillis(): number}).toMillis() : 0;
}

function text(value: unknown, max: number): string | null {
  return typeof value === "string" && value.length > 0 &&
    value.length <= max ? value : null;
}

/** The hosts an issuer may be named for: the Admin console's origins. */
export function defaultAllowedHosts(project = process.env.GCLOUD_PROJECT ??
  ""): string[] {
  const admin = new URL(BRAND.web.adminOrigin).host;
  const hosts = [admin, "catchdates-admin.web.app",
    "catchdates-admin.firebaseapp.com"];
  if (project) hosts.push(`${project}.web.app`, `${project}.firebaseapp.com`);
  if (process.env.FUNCTIONS_EMULATOR === "true") {
    hosts.push("localhost:5000", "127.0.0.1:5000", "localhost:5173");
  }
  return hosts;
}

/**
 * The issuer: the Admin origin the request came through. Firebase Hosting
 * forwards the public host; a host outside the list falls back to the
 * production Admin origin, so a forged header never names a foreign issuer.
 */
export function issuerFor(req: Pick<Request, "headers" | "protocol">,
  allowedHosts: readonly string[] = defaultAllowedHosts()): string {
  const forwarded = req.headers["x-forwarded-host"];
  const host = (Array.isArray(forwarded) ? forwarded[0] : forwarded ??
    req.headers.host ?? "").split(",")[0].trim().toLowerCase();
  if (!allowedHosts.includes(host)) return BRAND.web.adminOrigin;
  const local = host.startsWith("localhost:") || host.startsWith("127.0.0.1:");
  return `${local ? "http" : "https"}://${host}`;
}

export function resourceFor(issuer: string): string {
  return `${issuer}/mcp`;
}

export function protectedResourceMetadataUrl(issuer: string): string {
  return `${issuer}/.well-known/oauth-protected-resource/mcp`;
}

/** RFC 9728 protected resource metadata for the MCP endpoint. */
export function protectedResourceMetadata(issuer: string) {
  return {
    resource: resourceFor(issuer),
    authorization_servers: [issuer],
    scopes_supported: [MCP_SCOPE],
    bearer_methods_supported: ["header"],
    resource_name: "Sales assistant",
  };
}

/** RFC 8414 authorization server metadata (also served as OIDC discovery). */
export function authorizationServerMetadata(issuer: string) {
  return {
    issuer,
    authorization_endpoint: `${issuer}/oauth/authorize`,
    token_endpoint: `${issuer}/oauth/token`,
    registration_endpoint: `${issuer}/oauth/register`,
    revocation_endpoint: `${issuer}/oauth/revoke`,
    response_types_supported: ["code"],
    grant_types_supported: ["authorization_code", "refresh_token"],
    code_challenge_methods_supported: ["S256"],
    token_endpoint_auth_methods_supported: ["none"],
    revocation_endpoint_auth_methods_supported: ["none"],
    scopes_supported: [MCP_SCOPE],
    authorization_response_iss_parameter_supported: true,
  };
}

/**
 * A redirect URI a public client may register: https anywhere, http only on
 * this machine (loopback), or a native app's own scheme. Never a script,
 * data or file URL, and never one with a fragment.
 */
export function allowedRedirectUri(value: unknown): value is string {
  if (typeof value !== "string" || value.length > 512) return false;
  let url: URL;
  try {
    url = new URL(value);
  } catch {
    return false;
  }
  if (url.hash || url.username || url.password) return false;
  const scheme = url.protocol.slice(0, -1);
  if (scheme === "https") return url.hostname.length > 0;
  if (scheme === "http") {
    return ["localhost", "127.0.0.1", "[::1]"].includes(url.hostname);
  }
  return /^[a-z][a-z0-9+.-]{2,40}$/u.test(scheme) &&
    !["javascript", "data", "file", "blob", "vbscript", "about", "ftp",
      "ws", "wss"].includes(scheme);
}

/** RFC 7591 dynamic registration of a public client. */
export async function registerClient(deps: OAuthDeps,
  body: Record<string, unknown>): Promise<Record<string, unknown>> {
  const uris = body.redirect_uris;
  if (!Array.isArray(uris) || uris.length === 0 || uris.length > 5 ||
      !uris.every(allowedRedirectUri)) {
    throw new OAuthError(400, "invalid_redirect_uri",
      "Give one to five https, loopback or app redirect URIs.");
  }
  const method = body.token_endpoint_auth_method ?? "none";
  if (method !== "none") {
    throw new OAuthError(400, "invalid_client_metadata",
      "Only public clients (token_endpoint_auth_method none) are supported.");
  }
  for (const [key, allowed] of [["grant_types",
    ["authorization_code", "refresh_token"]], ["response_types", ["code"]]] as
    const) {
    const value = body[key];
    if (value !== undefined && (!Array.isArray(value) ||
        value.some((entry) => !(allowed as readonly string[]).includes(
          entry as string)))) {
      throw new OAuthError(400, "invalid_client_metadata",
        `Unsupported ${key}.`);
    }
  }
  const clientName = (text(body.client_name, 100) ?? "Unnamed client")
    .split("").filter((char) => {
      const code = char.charCodeAt(0);
      return code >= 0x20 && code !== 0x7f;
    }).join("");
  const now = deps.now();
  const oauthClientId = opaqueId();
  const minute = Math.floor(now.getTime() / 60_000);
  const budget = deps.db.collection("assistantGatewayBudgets")
    .doc(`${sha256("oauth-register").slice(0, 40)}_m_${minute}`);
  await deps.db.runTransaction(async (tx) => {
    const count = (await tx.get(budget)).data()?.count ?? 0;
    if (count >= REGISTRATIONS_PER_MINUTE) {
      throw new OAuthError(429, "temporarily_unavailable",
        "Too many registrations. Try again in a minute.");
    }
    tx.set(budget, {schemaVersion: 1, classification: "sales_private",
      budgetId: budget.id, windowKind: "minute", count: count + 1,
      expiresAt: at(now, 120)});
    tx.create(deps.db.collection(OAUTH_COLLECTIONS.clients).doc(oauthClientId), {
      schemaVersion: 1, classification: "sales_private", oauthClientId,
      clientName, redirectUris: uris, createdAt: Timestamp.fromDate(now),
      lastUsedAt: Timestamp.fromDate(now),
      expiresAt: at(now, CLIENT_IDLE_SECONDS),
    });
  });
  return {client_id: oauthClientId,
    client_id_issued_at: Math.floor(now.getTime() / 1000),
    client_name: clientName, redirect_uris: uris,
    token_endpoint_auth_method: "none",
    grant_types: ["authorization_code", "refresh_token"],
    response_types: ["code"], scope: MCP_SCOPE};
}

async function liveClient(deps: OAuthDeps, oauthClientId: unknown) {
  if (typeof oauthClientId !== "string" || !OPAQUE_ID.test(oauthClientId)) {
    return null;
  }
  const doc = await deps.db.collection(OAUTH_COLLECTIONS.clients)
    .doc(oauthClientId).get();
  const data = doc.data();
  return data && millis(data.expiresAt) > deps.now().getTime() ? data : null;
}

export interface AuthorizeResult {
  /** Where to send the browser: the Admin consent page or the client. */
  location: string;
}

/**
 * The authorization endpoint. A request that names a bad client or redirect
 * URI fails here, never redirecting; any later problem goes back to the
 * client's redirect URI as an OAuth error.
 */
export async function authorize(deps: OAuthDeps, issuer: string,
  query: Record<string, unknown>): Promise<AuthorizeResult> {
  const client = await liveClient(deps, query.client_id);
  if (!client) throw new OAuthError(400, "invalid_client", "Unknown client.");
  const redirectUri = query.redirect_uri;
  if (typeof redirectUri !== "string" ||
      !(client.redirectUris as string[]).includes(redirectUri)) {
    throw new OAuthError(400, "invalid_request",
      "The redirect URI is not registered for this client.");
  }
  const state = text(query.state, 512);
  const back = (code: string, description: string) => {
    const url = new URL(redirectUri);
    url.searchParams.set("error", code);
    url.searchParams.set("error_description", description);
    if (state) url.searchParams.set("state", state);
    url.searchParams.set("iss", issuer);
    return {location: url.toString()};
  };
  if (query.response_type !== "code") {
    return back("unsupported_response_type", "Only the code flow is offered.");
  }
  if (query.code_challenge_method !== "S256" ||
      typeof query.code_challenge !== "string" ||
      !CHALLENGE.test(query.code_challenge)) {
    return back("invalid_request", "PKCE with S256 is required.");
  }
  if (query.scope !== undefined && query.scope !== MCP_SCOPE &&
      query.scope !== "") {
    return back("invalid_scope", `The only scope is ${MCP_SCOPE}.`);
  }
  const resource = query.resource ?? resourceFor(issuer);
  if (resource !== resourceFor(issuer)) {
    return back("invalid_target", "Unknown resource.");
  }
  const now = deps.now();
  const requestId = opaqueId();
  await deps.db.collection(OAUTH_COLLECTIONS.requests).doc(requestId).create({
    schemaVersion: 1, classification: "sales_private", requestId,
    oauthClientId: client.oauthClientId, clientName: client.clientName,
    redirectUri, codeChallenge: query.code_challenge, state: state ?? null,
    scope: MCP_SCOPE, resource, issuer, status: "pending", clientId: null,
    decidedBy: null, decidedAt: null, createdAt: Timestamp.fromDate(now),
    expiresAt: at(now, REQUEST_SECONDS),
  });
  return {location: `${issuer}/settings/assistants?connect=${requestId}`};
}

export interface ConnectionRequestView {
  requestId: string;
  clientName: string;
  redirectHost: string;
  expiresAt: string;
  assistants: Array<{clientId: string; displayName: string;
    delegation: {allowedActions: string[]; organizers: number | "queue";
      expiresAt: string} | null}>;
}

function redirectHost(uri: string): string {
  const url = new URL(uri);
  return url.host || `${url.protocol}//`;
}

/** What the Owner sees before approving: the client and the assistants. */
export async function readConnectionRequest(deps: OAuthDeps,
  requestId: string): Promise<ConnectionRequestView> {
  if (!OPAQUE_ID.test(requestId)) {
    throw new OAuthError(404, "not_found", "Connection request not found.");
  }
  const request = (await deps.db.collection(OAUTH_COLLECTIONS.requests)
    .doc(requestId).get()).data();
  const now = deps.now().getTime();
  if (!request || request.status !== "pending" ||
      millis(request.expiresAt) <= now) {
    throw new OAuthError(404, "not_found",
      "This connection request has expired or was already answered.");
  }
  const clients = (await deps.db.collection("assistantClients")
    .where("active", "==", true).limit(20).get()).docs;
  const assistants = await Promise.all(clients.map(async (doc) => {
    const delegations = (await deps.db.collection("assistantDelegations")
      .where("clientId", "==", doc.id).limit(20).get()).docs
      .map((entry) => entry.data())
      .filter((entry) => entry.revoked !== true &&
        Date.parse(String(entry.expiresAt)) > now)
      .sort((a, b) => Date.parse(String(b.expiresAt)) -
        Date.parse(String(a.expiresAt)));
    const live = delegations[0];
    const organizerIds = Array.isArray(live?.organizerIds) ?
      live.organizerIds as string[] : [];
    return {clientId: doc.id, displayName: doc.id,
      delegation: live ? {
        allowedActions: (live.allowedActions as string[]) ?? [],
        organizers: organizerIds.length ? organizerIds.length : "queue" as const,
        expiresAt: String(live.expiresAt)} : null};
  }));
  return {requestId, clientName: String(request.clientName),
    redirectHost: redirectHost(String(request.redirectUri)),
    expiresAt: new Date(millis(request.expiresAt)).toISOString(),
    assistants};
}

/**
 * The Owner's answer. Approval binds the connection to one active assistant
 * client and returns the client's redirect with a single-use code; a denial
 * returns the redirect with access_denied. Either way the request closes.
 */
export async function decideConnectionRequest(deps: OAuthDeps,
  ownerUid: string, input: {requestId: string; decision: "approve" | "deny";
    clientId?: string}): Promise<{redirectUrl: string}> {
  const ref = deps.db.collection(OAUTH_COLLECTIONS.requests)
    .doc(input.requestId);
  const now = deps.now();
  return deps.db.runTransaction(async (tx) => {
    const request = (await tx.get(ref)).data();
    if (!request || request.status !== "pending" ||
        millis(request.expiresAt) <= now.getTime()) {
      throw new OAuthError(409, "invalid_request",
        "This connection request has expired or was already answered.");
    }
    const url = new URL(String(request.redirectUri));
    if (request.state) url.searchParams.set("state", String(request.state));
    url.searchParams.set("iss", String(request.issuer));
    if (input.decision === "deny") {
      tx.update(ref, {status: "denied", decidedBy: ownerUid,
        decidedAt: Timestamp.fromDate(now)});
      url.searchParams.set("error", "access_denied");
      return {redirectUrl: url.toString()};
    }
    const client = input.clientId ? (await tx.get(deps.db
      .collection("assistantClients").doc(input.clientId))).data() : null;
    if (!client || client.active !== true) {
      throw new OAuthError(409, "invalid_request",
        "Choose an active assistant client.");
    }
    const code = secret();
    tx.update(ref, {status: "approved", clientId: input.clientId,
      decidedBy: ownerUid, decidedAt: Timestamp.fromDate(now)});
    tx.create(deps.db.collection(OAUTH_COLLECTIONS.grants).doc(sha256(code)), {
      schemaVersion: 1, classification: "sales_private", grantId: sha256(code),
      kind: "code", familyId: opaqueId(), oauthClientId: request.oauthClientId,
      clientId: input.clientId, approvedBy: ownerUid,
      redirectUri: request.redirectUri, codeChallenge: request.codeChallenge,
      resource: request.resource, issuer: request.issuer, used: false,
      revoked: false, createdAt: Timestamp.fromDate(now),
      expiresAt: at(now, CODE_SECONDS),
    });
    url.searchParams.set("code", code);
    return {redirectUrl: url.toString()};
  });
}

function grantRef(deps: OAuthDeps, token: string) {
  return deps.db.collection(OAUTH_COLLECTIONS.grants).doc(sha256(token));
}

/** Revokes every token of one approval (code, access and refresh). */
async function revokeFamily(deps: OAuthDeps, familyId: string): Promise<void> {
  const docs = (await deps.db.collection(OAUTH_COLLECTIONS.grants)
    .where("familyId", "==", familyId).limit(200).get()).docs;
  if (!docs.length) return;
  const batch = deps.db.batch();
  for (const doc of docs) batch.update(doc.ref, {revoked: true});
  await batch.commit();
}

function issuePair(tx: FirebaseFirestore.Transaction, deps: OAuthDeps,
  grant: FirebaseFirestore.DocumentData, now: Date) {
  const accessToken = `sa_at_${secret()}`;
  const refreshToken = `sa_rt_${secret()}`;
  const common = {schemaVersion: 1, classification: "sales_private",
    familyId: grant.familyId, oauthClientId: grant.oauthClientId,
    clientId: grant.clientId, approvedBy: grant.approvedBy,
    redirectUri: null, codeChallenge: null, resource: grant.resource,
    issuer: grant.issuer, used: false, revoked: false,
    createdAt: Timestamp.fromDate(now)};
  tx.create(grantRef(deps, accessToken), {...common,
    grantId: sha256(accessToken), kind: "access",
    expiresAt: at(now, ACCESS_SECONDS)});
  tx.create(grantRef(deps, refreshToken), {...common,
    grantId: sha256(refreshToken), kind: "refresh",
    expiresAt: at(now, REFRESH_SECONDS)});
  tx.update(deps.db.collection(OAUTH_COLLECTIONS.clients)
    .doc(grant.oauthClientId), {lastUsedAt: Timestamp.fromDate(now),
    expiresAt: at(now, CLIENT_IDLE_SECONDS)});
  return {access_token: accessToken, token_type: "Bearer",
    expires_in: ACCESS_SECONDS, refresh_token: refreshToken,
    scope: MCP_SCOPE};
}

/**
 * The token endpoint: a code with its PKCE verifier, or a refresh token,
 * for a new access and refresh token. Codes and refresh tokens work once; a
 * second use revokes the whole approval, as OAuth 2.1 asks.
 */
export async function exchangeToken(deps: OAuthDeps,
  body: Record<string, unknown>): Promise<Record<string, unknown>> {
  const grantType = body.grant_type;
  const presented = grantType === "authorization_code" ? body.code :
    grantType === "refresh_token" ? body.refresh_token : undefined;
  if (grantType !== "authorization_code" && grantType !== "refresh_token") {
    throw new OAuthError(400, "unsupported_grant_type",
      "Use authorization_code or refresh_token.");
  }
  const raw = typeof presented === "string" ?
    presented.replace(/^sa_rt_/u, "") : "";
  if (!SECRET.test(raw)) {
    throw new OAuthError(400, "invalid_grant", "Invalid grant.");
  }
  const now = deps.now();
  const ref = grantRef(deps, presented as string);
  let replayedFamily: string | null = null;
  try {
    return await deps.db.runTransaction(async (tx) => {
      const grant = (await tx.get(ref)).data();
      const kind = grantType === "authorization_code" ? "code" : "refresh";
      if (!grant || grant.kind !== kind || grant.revoked === true ||
          millis(grant.expiresAt) <= now.getTime() ||
          grant.oauthClientId !== body.client_id) {
        throw new OAuthError(400, "invalid_grant", "Invalid grant.");
      }
      if (grant.used === true) {
        replayedFamily = String(grant.familyId);
        throw new OAuthError(400, "invalid_grant", "Grant already used.");
      }
      if (kind === "code") {
        const verifier = body.code_verifier;
        if (typeof verifier !== "string" || !VERIFIER.test(verifier) ||
            !equal(s256(verifier), String(grant.codeChallenge)) ||
            body.redirect_uri !== grant.redirectUri) {
          throw new OAuthError(400, "invalid_grant",
            "The code verifier or redirect URI does not match.");
        }
        if (body.resource !== undefined && body.resource !== grant.resource) {
          throw new OAuthError(400, "invalid_target", "Unknown resource.");
        }
      }
      const client = (await tx.get(deps.db.collection(OAUTH_COLLECTIONS.clients)
        .doc(String(grant.oauthClientId)))).data();
      if (!client) throw new OAuthError(400, "invalid_client", "Unknown client.");
      tx.update(ref, {used: true});
      return issuePair(tx, deps, grant, now);
    });
  } finally {
    if (replayedFamily) await revokeFamily(deps, replayedFamily);
  }
}

/** RFC 7009 revocation: any token of an approval ends the approval. */
export async function revokeToken(deps: OAuthDeps,
  body: Record<string, unknown>): Promise<void> {
  if (typeof body.token !== "string" || body.token.length > 128) return;
  const grant = (await grantRef(deps, body.token).get()).data();
  if (grant && (body.client_id === undefined ||
      grant.oauthClientId === body.client_id)) {
    await revokeFamily(deps, String(grant.familyId));
  }
}

/** The assistant client an access token speaks for, or null. */
export async function accessTokenClient(deps: OAuthDeps, token: string,
  resource: string): Promise<{clientId: string; familyId: string} | null> {
  if (!/^sa_at_[A-Za-z0-9_-]{43}$/u.test(token)) return null;
  const grant = (await grantRef(deps, token).get()).data();
  if (!grant || grant.kind !== "access" || grant.revoked === true ||
      millis(grant.expiresAt) <= deps.now().getTime() ||
      grant.resource !== resource || typeof grant.clientId !== "string") {
    return null;
  }
  return {clientId: grant.clientId, familyId: String(grant.familyId)};
}

function respondError(res: Response, error: unknown): void {
  if (error instanceof OAuthError) {
    res.status(error.status).json({error: error.code,
      error_description: error.message});
    return;
  }
  res.status(503).json({error: "temporarily_unavailable",
    error_description: "The authorization server is unavailable."});
}

function body(req: Request): Record<string, unknown> {
  return req.body && typeof req.body === "object" && !Array.isArray(req.body) ?
    req.body as Record<string, unknown> : {};
}

/**
 * Serves the metadata and OAuth endpoints. Returns false for any other path,
 * so the gateway can route it.
 */
export async function handleOAuth(req: Request, res: Response,
  deps: OAuthDeps): Promise<boolean> {
  const issuer = issuerFor(req, deps.allowedHosts);
  const path = req.path;
  if (req.method === "GET" &&
      /^\/\.well-known\/oauth-protected-resource(\/mcp)?$/u.test(path)) {
    res.status(200).json(protectedResourceMetadata(issuer));
    return true;
  }
  if (req.method === "GET" && (
    /^\/\.well-known\/oauth-authorization-server$/u.test(path) ||
    path === "/.well-known/openid-configuration")) {
    res.status(200).json(authorizationServerMetadata(issuer));
    return true;
  }
  if (!path.startsWith("/oauth/")) return false;
  try {
    if (req.method === "POST" && path === "/oauth/register") {
      res.status(201).json(await registerClient(deps, body(req)));
    } else if (req.method === "GET" && path === "/oauth/authorize") {
      const result = await authorize(deps, issuer,
        req.query as Record<string, unknown>);
      res.redirect(302, result.location);
    } else if (req.method === "POST" && path === "/oauth/token") {
      res.status(200).json(await exchangeToken(deps, body(req)));
    } else if (req.method === "POST" && path === "/oauth/revoke") {
      await revokeToken(deps, body(req));
      res.status(200).json({});
    } else {
      res.status(404).json({error: "not_found",
        error_description: "Unknown endpoint."});
    }
  } catch (error) {
    respondError(res, error);
  }
  return true;
}
