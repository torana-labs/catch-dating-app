/* eslint-disable max-len */
import {createHash, randomBytes, timingSafeEqual} from "node:crypto";
import {Timestamp} from "firebase-admin/firestore";
import {randomId} from "../../shared/randomId";

// The OAuth 2.1 authorization server behind every agent door (README.md).
// An MCP client registers itself (RFC 7591), sends a person to the door's
// consent page, and gets tokens bound to what that person approved. The
// door decides what a grant means: this module only issues, rotates and
// revokes the secrets, and stores each one only as its SHA-256.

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

type Data = FirebaseFirestore.DocumentData;

/** The parts of an HTTP request a door reads (an Express request has them). */
export interface DoorRequest {
  method: string;
  path: string;
  protocol?: string;
  headers: Record<string, string | string[] | undefined>;
  body?: unknown;
  query?: unknown;
}

/** The parts of an HTTP response a door writes. */
export interface DoorResponse {
  status(code: number): DoorResponse;
  json(value: unknown): unknown;
  set(name: string, value: string): unknown;
  end(): unknown;
  redirect(code: number, location: string): unknown;
}

/** One agent door's OAuth settings. */
export interface OAuthDoor {
  /** Server-only collections for registrations, requests and grants. */
  collections: {clients: string; requests: string; grants: string;
    /** Where the registration budget is counted. */
    budgets: string};
  /** Written on every document the door stores. */
  classification: string;
  /** Scopes a client may ask for; asking for none asks for all of them. */
  scopes: readonly string[];
  /** Shown in the protected resource metadata. */
  resourceName: string;
  /** The issuer when a request's host is not one of the door's hosts. */
  defaultOrigin: string;
  /** Hosts the issuer may be named for. */
  allowedHosts(): string[];
  /** The consent page on the issuer's origin; `?connect=<requestId>` is added. */
  consentPath: string;
  /** Token prefix: `<prefix>_at_` for access, `<prefix>_rt_` for refresh. */
  tokenPrefix: string;
  /** The door's own fields on a new request, before anyone answers it. */
  requestFields?: Record<string, unknown>;
  /**
   * Whether staff stopped this registered client's app. It then can't
   * connect or refresh, and its live tokens don't work until it is allowed
   * again. A door without this hook blocks nobody.
   */
  blocked?(db: FirebaseFirestore.Firestore, client: Data): Promise<boolean>;
}

export class OAuthError extends Error {
  constructor(public readonly status: number, public readonly code: string,
    message: string) {
    super(message);
  }
}

export interface OAuthDeps {
  db: FirebaseFirestore.Firestore;
  now(): Date;
  /** Overrides the door's hosts (tests, emulator). */
  allowedHosts?: readonly string[];
}

function secret(): string {
  return randomBytes(32).toString("base64url");
}

function opaqueId(): string {
  return randomId(18);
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

function hostsOf(deps: OAuthDeps, door: OAuthDoor): readonly string[] {
  return deps.allowedHosts ?? door.allowedHosts();
}

/**
 * The issuer: the door's origin the request came through. Firebase Hosting
 * forwards the public host; a host outside the list falls back to the door's
 * default origin, so a forged header never names a foreign issuer.
 */
export function issuerFor(req: Pick<DoorRequest, "headers">,
  allowedHosts: readonly string[], defaultOrigin: string): string {
  const first = (value: string | string[] | undefined) =>
    Array.isArray(value) ? value[0] : value;
  const host = (first(req.headers["x-forwarded-host"]) ??
    first(req.headers.host) ?? "").split(",")[0].trim().toLowerCase();
  if (!allowedHosts.includes(host)) return defaultOrigin;
  const local = host.startsWith("localhost:") || host.startsWith("127.0.0.1:");
  return `${local ? "http" : "https"}://${host}`;
}

/** The issuer for a request at this door. */
export function doorIssuer(req: Pick<DoorRequest, "headers">,
  deps: Pick<OAuthDeps, "allowedHosts">, door: OAuthDoor): string {
  return issuerFor(req, hostsOf(deps as OAuthDeps, door), door.defaultOrigin);
}

export function resourceFor(issuer: string): string {
  return `${issuer}/mcp`;
}

export function protectedResourceMetadataUrl(issuer: string): string {
  return `${issuer}/.well-known/oauth-protected-resource/mcp`;
}

/** RFC 9728 protected resource metadata for the MCP endpoint. */
export function protectedResourceMetadata(door: OAuthDoor, issuer: string) {
  return {
    resource: resourceFor(issuer),
    authorization_servers: [issuer],
    scopes_supported: [...door.scopes],
    bearer_methods_supported: ["header"],
    resource_name: door.resourceName,
  };
}

/** RFC 8414 authorization server metadata (also served as OIDC discovery). */
export function authorizationServerMetadata(door: OAuthDoor, issuer: string) {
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
    scopes_supported: [...door.scopes],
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

/**
 * The scopes a request asks for, as an OAuth scope string in the door's own
 * order, or null when it names one the door doesn't offer. No scope asks for
 * every scope; the consent page may still grant fewer.
 */
export function requestedScope(door: OAuthDoor, value: unknown): string | null {
  if (value === undefined || value === "") return door.scopes.join(" ");
  if (typeof value !== "string" || value.length > 1000) return null;
  const asked = new Set(value.split(" ").filter(Boolean));
  if (!asked.size || [...asked].some((scope) => !door.scopes.includes(scope))) {
    return null;
  }
  return door.scopes.filter((scope) => asked.has(scope)).join(" ");
}

/** RFC 7591 dynamic registration of a public client. */
export async function registerClient(deps: OAuthDeps, door: OAuthDoor,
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
  // Each door has its own budget collection, so the counter id is fixed text.
  const budget = deps.db.collection(door.collections.budgets)
    .doc(`${sha256("oauth-register").slice(0, 40)}_m_${minute}`);
  await deps.db.runTransaction(async (tx) => {
    const count = (await tx.get(budget)).data()?.count ?? 0;
    if (count >= REGISTRATIONS_PER_MINUTE) {
      throw new OAuthError(429, "temporarily_unavailable",
        "Too many registrations. Try again in a minute.");
    }
    tx.set(budget, {schemaVersion: 1, classification: door.classification,
      budgetId: budget.id, windowKind: "minute", count: count + 1,
      expiresAt: at(now, 120)});
    tx.create(deps.db.collection(door.collections.clients).doc(oauthClientId), {
      schemaVersion: 1, classification: door.classification, oauthClientId,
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
    response_types: ["code"], scope: door.scopes.join(" ")};
}

const blockedClient = (door: OAuthDoor) => new OAuthError(403, "access_denied",
  `This app isn't allowed to connect to ${door.resourceName}.`);

/** Whether the app behind a stored registration is blocked at this door. */
export async function clientBlocked(deps: OAuthDeps, door: OAuthDoor,
  oauthClientId: unknown): Promise<boolean> {
  if (!door.blocked) return false;
  const client = (await deps.db.collection(door.collections.clients)
    .doc(String(oauthClientId)).get()).data();
  // A registration outlives its tokens, so a missing one is never trusted.
  return !client || door.blocked(deps.db, client);
}

async function liveClient(deps: OAuthDeps, door: OAuthDoor,
  oauthClientId: unknown) {
  if (typeof oauthClientId !== "string" || !OPAQUE_ID.test(oauthClientId)) {
    return null;
  }
  const doc = await deps.db.collection(door.collections.clients)
    .doc(oauthClientId).get();
  const data = doc.data();
  return data && millis(data.expiresAt) > deps.now().getTime() ? data : null;
}

export interface AuthorizeResult {
  /** Where to send the browser: the door's consent page or the client. */
  location: string;
}

/**
 * The authorization endpoint. A request that names a bad client or redirect
 * URI fails here, never redirecting; any later problem goes back to the
 * client's redirect URI as an OAuth error.
 */
export async function authorize(deps: OAuthDeps, door: OAuthDoor,
  issuer: string, query: Record<string, unknown>): Promise<AuthorizeResult> {
  const client = await liveClient(deps, door, query.client_id);
  if (!client) throw new OAuthError(400, "invalid_client", "Unknown client.");
  if (await door.blocked?.(deps.db, client)) throw blockedClient(door);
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
  const scope = requestedScope(door, query.scope);
  if (scope === null) {
    return back("invalid_scope", `Ask for any of: ${door.scopes.join(" ")}.`);
  }
  const resource = query.resource ?? resourceFor(issuer);
  if (resource !== resourceFor(issuer)) {
    return back("invalid_target", "Unknown resource.");
  }
  const now = deps.now();
  const requestId = opaqueId();
  await deps.db.collection(door.collections.requests).doc(requestId).create({
    ...door.requestFields, schemaVersion: 1, classification: door.classification, requestId,
    oauthClientId: client.oauthClientId, clientName: client.clientName,
    redirectUri, codeChallenge: query.code_challenge, state: state ?? null,
    scope, resource, issuer, status: "pending", decidedBy: null, decidedAt: null, createdAt: Timestamp.fromDate(now),
    expiresAt: at(now, REQUEST_SECONDS),
  });
  return {location: `${issuer}${door.consentPath}?connect=${requestId}`};
}

/** A pending connection request, as its consent page shows it. */
export interface PendingConnection {
  requestId: string;
  clientName: string;
  redirectHost: string;
  expiresAt: string;
  /** The scopes the client asked for. */
  scopes: string[];
}

/**
 * Where the client's address leads, for a person to read. An app's own scheme
 * is named, so `someapp://example.com/cb` can't pass for example.com.
 */
function redirectHost(uri: string): string {
  const url = new URL(uri);
  return ["https:", "http:"].includes(url.protocol) ? url.host :
    `${url.protocol}//${url.host}`;
}

/** The pending request a consent page is showing, or a 404. */
export async function readPendingConnection(deps: OAuthDeps, door: OAuthDoor,
  requestId: string): Promise<PendingConnection> {
  if (!OPAQUE_ID.test(requestId)) {
    throw new OAuthError(404, "not_found", "Connection request not found.");
  }
  const request = (await deps.db.collection(door.collections.requests)
    .doc(requestId).get()).data();
  if (!request || request.status !== "pending" ||
      millis(request.expiresAt) <= deps.now().getTime()) {
    throw new OAuthError(404, "not_found",
      "This connection request has expired or was already answered.");
  }
  if (await clientBlocked(deps, door, request.oauthClientId)) {
    throw blockedClient(door);
  }
  return {requestId, clientName: String(request.clientName),
    redirectHost: redirectHost(String(request.redirectUri)),
    expiresAt: new Date(millis(request.expiresAt)).toISOString(),
    scopes: String(request.scope).split(" ").filter(Boolean)};
}

/**
 * What an approval binds the connection to. The fields are written on the
 * request and on every grant of the approval, so the door reads them back
 * from an access token. Reads run inside the decision's transaction, before
 * any write.
 */
export type ConnectionSubject = (tx: FirebaseFirestore.Transaction,
  request: Data) => Promise<Record<string, unknown>>;

/**
 * A person's answer at the consent page. Approval returns the client's
 * redirect with a single-use code; a denial returns it with access_denied.
 * Either way the request closes.
 */
export async function decideConnection(deps: OAuthDeps, door: OAuthDoor,
  decidedBy: string, input: {requestId: string;
    decision: "approve" | "deny"; subject?: ConnectionSubject}):
  Promise<{redirectUrl: string}> {
  const ref = deps.db.collection(door.collections.requests)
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
      tx.update(ref, {status: "denied", decidedBy,
        decidedAt: Timestamp.fromDate(now)});
      url.searchParams.set("error", "access_denied");
      return {redirectUrl: url.toString()};
    }
    if (!input.subject) {
      throw new OAuthError(409, "invalid_request",
        "An approval must say what the connection acts as.");
    }
    if (await clientBlocked(deps, door, request.oauthClientId)) {
      throw blockedClient(door);
    }
    const subject = await input.subject(tx, request);
    const code = secret();
    tx.update(ref, {...subject, status: "approved", decidedBy,
      decidedAt: Timestamp.fromDate(now)});
    tx.create(deps.db.collection(door.collections.grants).doc(sha256(code)), {
      ...subject, schemaVersion: 1, classification: door.classification,
      grantId: sha256(code), kind: "code", familyId: opaqueId(),
      oauthClientId: request.oauthClientId, approvedBy: decidedBy,
      redirectUri: request.redirectUri, codeChallenge: request.codeChallenge,
      resource: request.resource, issuer: request.issuer, used: false,
      revoked: false, createdAt: Timestamp.fromDate(now),
      expiresAt: at(now, CODE_SECONDS),
    });
    url.searchParams.set("code", code);
    return {redirectUrl: url.toString()};
  });
}

/**
 * The random part of a presented code ("code") or token ("at" for access,
 * "rt" for refresh), or null. A grant is keyed by the hash of that part
 * alone; the door's prefix only labels the token.
 */
function secretOf(door: OAuthDoor, token: unknown,
  kind: "code" | "at" | "rt"): string | null {
  if (typeof token !== "string") return null;
  if (kind === "code") return SECRET.test(token) ? token : null;
  const parts = /^([a-z]{1,8})_(at|rt)_([A-Za-z0-9_-]{43})$/u.exec(token);
  return parts && parts[1] === door.tokenPrefix && parts[2] === kind ?
    parts[3] : null;
}

function grantRef(deps: OAuthDeps, door: OAuthDoor, tokenSecret: string) {
  return deps.db.collection(door.collections.grants).doc(sha256(tokenSecret));
}

/**
 * Revokes every token of one approval (code, access and refresh). Only the
 * ones that still work: a long-lived connection leaves hundreds of used
 * refresh tokens behind, which would fill the limit first. One transaction, so
 * a client that refreshes at the same moment can't keep the pair it gets.
 */
export async function revokeFamily(deps: OAuthDeps, door: OAuthDoor,
  familyId: string): Promise<void> {
  const live = deps.db.collection(door.collections.grants)
    .where("familyId", "==", familyId).where("revoked", "==", false)
    .where("used", "==", false).limit(400);
  await deps.db.runTransaction(async (tx) => {
    for (const doc of (await tx.get(live)).docs) {
      tx.update(doc.ref, {revoked: true});
    }
  });
}

/**
 * Changes the door's own fields on a live connection, such as its scope: on
 * every token of it that still works, so the change holds from the client's
 * next call and in the tokens it refreshes to. `change` sees the newest
 * token's fields and returns the ones to replace. One transaction, as in
 * revokeFamily. Returns false when nothing is connected any more.
 */
export async function updateFamily(deps: OAuthDeps, door: OAuthDoor,
  familyId: string, change: (tx: FirebaseFirestore.Transaction,
    subject: Record<string, unknown>) => Promise<Record<string, unknown>>):
  Promise<boolean> {
  const live = deps.db.collection(door.collections.grants)
    .where("familyId", "==", familyId).where("revoked", "==", false)
    .where("used", "==", false).limit(400);
  return deps.db.runTransaction(async (tx) => {
    const {docs} = await tx.get(live);
    const refresh = docs.map((doc) => doc.data()).find((grant) =>
      grant.kind === "refresh" &&
      millis(grant.expiresAt) > deps.now().getTime());
    if (!refresh) return false;
    const patch = await change(tx, subjectOf(refresh));
    for (const doc of docs) tx.update(doc.ref, patch);
    return true;
  });
}

/** Fields of a grant the OAuth server owns; every other field is the door's. */
const SERVER_FIELDS = new Set(["schemaVersion", "classification", "grantId",
  "kind", "familyId", "oauthClientId", "approvedBy", "redirectUri",
  "codeChallenge", "resource", "issuer", "used", "revoked", "createdAt",
  "expiresAt"]);

function subjectOf(grant: Data): Record<string, unknown> {
  return Object.fromEntries(Object.entries(grant)
    .filter(([key]) => !SERVER_FIELDS.has(key)));
}

function issuePair(tx: FirebaseFirestore.Transaction, deps: OAuthDeps,
  door: OAuthDoor, grant: Data, now: Date) {
  const accessSecret = secret();
  const refreshSecret = secret();
  const common = {...subjectOf(grant), schemaVersion: 1,
    classification: door.classification, familyId: grant.familyId,
    oauthClientId: grant.oauthClientId, approvedBy: grant.approvedBy,
    redirectUri: null, codeChallenge: null, resource: grant.resource,
    issuer: grant.issuer, used: false, revoked: false,
    createdAt: Timestamp.fromDate(now)};
  tx.create(grantRef(deps, door, accessSecret), {...common,
    grantId: sha256(accessSecret), kind: "access",
    expiresAt: at(now, ACCESS_SECONDS)});
  tx.create(grantRef(deps, door, refreshSecret), {...common,
    grantId: sha256(refreshSecret), kind: "refresh",
    expiresAt: at(now, REFRESH_SECONDS)});
  tx.update(deps.db.collection(door.collections.clients)
    .doc(grant.oauthClientId), {lastUsedAt: Timestamp.fromDate(now),
    expiresAt: at(now, CLIENT_IDLE_SECONDS)});
  return {access_token: `${door.tokenPrefix}_at_${accessSecret}`,
    token_type: "Bearer", expires_in: ACCESS_SECONDS,
    refresh_token: `${door.tokenPrefix}_rt_${refreshSecret}`,
    scope: typeof grant.scope === "string" ? grant.scope :
      door.scopes.join(" ")};
}

/**
 * The token endpoint: a code with its PKCE verifier, or a refresh token,
 * for a new access and refresh token. Codes and refresh tokens work once; a
 * second use revokes the whole approval, as OAuth 2.1 asks.
 */
export async function exchangeToken(deps: OAuthDeps, door: OAuthDoor,
  body: Record<string, unknown>): Promise<Record<string, unknown>> {
  const grantType = body.grant_type;
  const presented = grantType === "authorization_code" ? body.code :
    grantType === "refresh_token" ? body.refresh_token : undefined;
  if (grantType !== "authorization_code" && grantType !== "refresh_token") {
    throw new OAuthError(400, "unsupported_grant_type",
      "Use authorization_code or refresh_token.");
  }
  const raw = secretOf(door, presented,
    grantType === "authorization_code" ? "code" : "rt");
  if (!raw) {
    throw new OAuthError(400, "invalid_grant", "Invalid grant.");
  }
  const now = deps.now();
  const ref = grantRef(deps, door, raw);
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
      const client = (await tx.get(deps.db.collection(door.collections.clients)
        .doc(String(grant.oauthClientId)))).data();
      if (!client) throw new OAuthError(400, "invalid_client", "Unknown client.");
      // Before the token is used up, so an unblocked app can go on.
      if (await door.blocked?.(deps.db, client)) throw blockedClient(door);
      tx.update(ref, {used: true});
      return issuePair(tx, deps, door, grant, now);
    });
  } finally {
    if (replayedFamily) await revokeFamily(deps, door, replayedFamily);
  }
}

/** RFC 7009 revocation: any token of an approval ends the approval. */
export async function revokeToken(deps: OAuthDeps, door: OAuthDoor,
  body: Record<string, unknown>): Promise<void> {
  const raw = secretOf(door, body.token, "at") ??
    secretOf(door, body.token, "rt") ?? secretOf(door, body.token, "code");
  if (!raw) return;
  const grant = (await grantRef(deps, door, raw).get()).data();
  if (grant && (body.client_id === undefined ||
      grant.oauthClientId === body.client_id)) {
    await revokeFamily(deps, door, String(grant.familyId));
  }
}

/** A live access token: its approval and the door's own fields. */
export interface AccessGrant {
  familyId: string;
  oauthClientId: string;
  approvedBy: string;
  /** What the door wrote when the connection was approved. */
  subject: Record<string, unknown>;
}

/** The approval a live access token for this resource belongs to, or null. */
export async function accessGrant(deps: OAuthDeps, door: OAuthDoor,
  token: string, resource: string): Promise<AccessGrant | null> {
  const raw = secretOf(door, token, "at");
  if (!raw) return null;
  const grant = (await grantRef(deps, door, raw).get()).data();
  if (!grant || grant.kind !== "access" || grant.revoked === true ||
      millis(grant.expiresAt) <= deps.now().getTime() ||
      grant.resource !== resource ||
      await clientBlocked(deps, door, grant.oauthClientId)) {
    return null;
  }
  return {familyId: String(grant.familyId),
    oauthClientId: String(grant.oauthClientId),
    approvedBy: String(grant.approvedBy), subject: subjectOf(grant)};
}

function respondError(res: DoorResponse, error: unknown): void {
  if (error instanceof OAuthError) {
    res.status(error.status).json({error: error.code,
      error_description: error.message});
    return;
  }
  res.status(503).json({error: "temporarily_unavailable",
    error_description: "The authorization server is unavailable."});
}

function body(req: DoorRequest): Record<string, unknown> {
  return req.body && typeof req.body === "object" && !Array.isArray(req.body) ?
    req.body as Record<string, unknown> : {};
}

/**
 * Serves the metadata and OAuth endpoints. Returns false for any other path,
 * so the door can route it.
 */
export async function handleOAuth(req: DoorRequest, res: DoorResponse,
  deps: OAuthDeps, door: OAuthDoor): Promise<boolean> {
  const issuer = doorIssuer(req, deps, door);
  const path = req.path;
  if (req.method === "GET" &&
      /^\/\.well-known\/oauth-protected-resource(\/mcp)?$/u.test(path)) {
    res.status(200).json(protectedResourceMetadata(door, issuer));
    return true;
  }
  if (req.method === "GET" && (
    /^\/\.well-known\/oauth-authorization-server$/u.test(path) ||
    path === "/.well-known/openid-configuration")) {
    res.status(200).json(authorizationServerMetadata(door, issuer));
    return true;
  }
  if (!path.startsWith("/oauth/")) return false;
  try {
    if (req.method === "POST" && path === "/oauth/register") {
      res.status(201).json(await registerClient(deps, door, body(req)));
    } else if (req.method === "GET" && path === "/oauth/authorize") {
      const result = await authorize(deps, door, issuer,
        req.query as Record<string, unknown>);
      res.redirect(302, result.location);
    } else if (req.method === "POST" && path === "/oauth/token") {
      res.status(200).json(await exchangeToken(deps, door, body(req)));
    } else if (req.method === "POST" && path === "/oauth/revoke") {
      await revokeToken(deps, door, body(req));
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
