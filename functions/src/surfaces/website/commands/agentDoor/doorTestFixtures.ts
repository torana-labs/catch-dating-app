
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import type {CallableRequest} from "firebase-functions/v2/https";
import {
  handleOAuth, type DoorRequest, type DoorResponse,
} from "../../../../platform/agentAccess/oauth";
import {BRAND} from "../../../../platform/generated/brand";
import {FakeFirestore} from "../../../../platform/testing/fakeFirestore";
import {AGENT_OAUTH_DOOR, decideAgentConnection} from "./door";
import {handleMcp, type AgentDoorDeps} from "./mcp";

// The organizer door on a fake database, for its tests: two organizers, a
// member who manages both, and an agent connected through the real OAuth.

export const NOW = new Date("2026-12-21T10:00:00.000Z");
export const ISSUER = BRAND.web.origin;
export const REDIRECT = "https://agent.example.test/callback";
export const VERIFIER = "v".repeat(48);
const CHALLENGE = createHash("sha256").update(VERIFIER).digest("base64url");
export const HASH = "a".repeat(64);

export const SCOPES = ["drafts:write",
  "events:read",
  "attendance:read",
  "people:read",
  "people.contacts:read",
  "forms:read",
  "money:read",
  "messages:write",
  "billing:read"];

export type Data = Record<string, unknown>;

export function call(method: string, path: string, options: {body?: unknown;
  query?: Data; headers?: Record<string, string>} = {}) {
  const reply: {status: number; body: unknown; location?: string} =
    {status: 200, body: undefined};
  const req = {method, path, body: options.body ?? {},
    query: options.query ?? {}, protocol: "https",
    headers: {"x-forwarded-host": BRAND.web.domain,
      ...(options.headers ?? {})}} as unknown as DoorRequest;
  const res = {
    status(code: number) {
      reply.status = code; return this;
    },
    json(value: unknown) {
      reply.body = value; return this;
    },
    set() {
      return this;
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

export function fixture() {
  const db = new FakeFirestore({
    "organizers/org-one": {hostUserId: "owner-uid", ownerUserId: "owner-uid",
      hostUserIds: ["owner-uid", "member-uid"], hostProfiles: []},
    "organizers/org-two": {name: "Alder Lane", hostUserId: "member-uid",
      ownerUserId: "member-uid", hostUserIds: ["member-uid"],
      hostProfiles: []},
    "events/event-one": {organizerId: "org-one"},
    "events/event-two": {organizerId: "org-two"},
  });
  const requests: CallableRequest<unknown>[] = [];
  const notices: Data[] = [];
  const disabled = new Set<string>();
  const handler = async (request: CallableRequest<unknown>) => {
    requests.push(request);
    const data = request.data as {mode: string; input: Data};
    return {commandId: "promotion.create-kit",
      status: data.mode === "apply" ? "applied" : "previewed",
      previewHash: HASH, summary: {headline: "2 links", lines: []},
      effects: [], next: [], receiptId: null, result: {}};
  };
  const deps: AgentDoorDeps = {
    db: db as unknown as FirebaseFirestore.Firestore, now: () => NOW,
    accountOf: async (uid) => ({phone: ({"member-uid": "+919800000001",
      "owner-uid": "+919800000002"} as Record<string, string>)[uid] ?? null,
    disabled: disabled.has(uid)}),
    notices: {
      approvalAsked: async (params) => {
        notices.push({kind: "approvalAsked", ...params});
      },
      unusualReading: async (params) => {
        notices.push({kind: "unusualReading", ...params});
      },
    },
    personIdSecret: () => "test-person-id-secret-of-32-chars",
    handlers: {createPromotionKit: handler, importGuestList: handler,
      planEvent: handler, approveEventPlan: handler,
      prepareEventUpdate: handler,
      sortTypedAnswers: handler},
  };
  return {db, deps, requests, notices, disabled};
}

export async function authServer(f: ReturnType<typeof fixture>, method: string,
  path: string, options: Parameters<typeof call>[2] = {}) {
  const request = call(method, path, options);
  assert.equal(await handleOAuth(request.req, request.res, f.deps,
    AGENT_OAUTH_DOOR), true);
  return request.reply;
}

export async function mcp(f: ReturnType<typeof fixture>, token: string,
  method: string, params?: Data) {
  const request = call("POST", "/mcp", {body: {jsonrpc: "2.0", id: 1, method,
    ...(params ? {params} : {})},
  headers: {authorization: `Bearer ${token}`}});
  assert.equal(await handleMcp(request.req, request.res, f.deps), true);
  return request.reply.body as {result?: Data; error?: {code: number}};
}

export async function pending(f: ReturnType<typeof fixture>,
  redirectUri = REDIRECT, name = "Example Agent") {
  const registered = await authServer(f, "POST", "/oauth/register", {body: {
    client_name: name, redirect_uris: [redirectUri]}});
  const clientId = (registered.body as {client_id: string}).client_id;
  const authorized = await authServer(f, "GET", "/oauth/authorize", {query: {
    response_type: "code", client_id: clientId, redirect_uri: redirectUri,
    code_challenge: CHALLENGE, code_challenge_method: "S256", state: "s"}});
  const location = new URL(authorized.location as string);
  assert.equal(location.origin + location.pathname, `${ISSUER}/agents/connect`);
  return {clientId, requestId: location.searchParams.get("connect") as string};
}

export async function connect(f: ReturnType<typeof fixture>,
  scopes = ["drafts:write"], member = "member-uid", organizerId = "org-one",
  redirectUri = REDIRECT, name?: string) {
  const {clientId, requestId} = await pending(f, redirectUri, name);
  const {redirectUrl} = await decideAgentConnection(f.deps, member,
    {requestId, decision: "approve", organizerId, scopes});
  const code = new URL(redirectUrl).searchParams.get("code") as string;
  const token = await authServer(f, "POST", "/oauth/token", {body: {
    grant_type: "authorization_code", code, code_verifier: VERIFIER,
    redirect_uri: redirectUri, client_id: clientId}});
  return {clientId, ...token.body as {access_token: string;
    refresh_token: string; scope: string}};
}

export function toolText(reply: {result?: Data}): string {
  return ((reply.result?.content as Array<{text: string}>)[0]).text;
}
