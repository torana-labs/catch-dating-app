import {FieldValue} from "firebase-admin/firestore";
/* eslint-disable max-len */
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import type {Firestore} from "firebase-admin/firestore";
import type {ImportDeps} from "../admin/sales/imports";
import type {DoorRequest, DoorResponse} from "../platform/agentAccess/oauth";
import {assistantDeps} from "./dispatch";
import type {AssistantGatewayDeps} from "./gateway";
import {handleMcp} from "./mcp";
import {
  decideConnectionRequest, handleOAuth, readConnectionRequest, type StaffCaller,
} from "./oauth";

// The MCP door as an outside app meets it, for emulator tests: register,
// get the Owner's approval, then list and call tools.

type Data = Record<string, unknown>;
const HOST = "admin.example.test";

function call(method: string, path: string, options: {body?: unknown;
  query?: Data; token?: string} = {}) {
  const reply = {status: 200, body: undefined as unknown, location: ""};
  const req = {method, path, body: options.body ?? {},
    query: options.query ?? {}, protocol: "https",
    headers: {"x-forwarded-host": HOST, ...(options.token ?
      {authorization: `Bearer ${options.token}`} : {})}} as unknown as
    DoorRequest;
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

export interface TestDoor {
  db: Firestore;
  now: () => Date;
  ownerUid: string;
  /** Stands in for the do-not-list check of an added host. */
  importSuppression?: ImportDeps["suppression"];
}

const clear = async () => ({state: "clear" as const});
const doorDeps = ({db, now, ownerUid, importSuppression = clear}: TestDoor):
  AssistantGatewayDeps & {allowedHosts: string[]} => ({
  ...assistantDeps({db, now, outreachSuppression: clear,
    importDeps: {suppression: importSuppression},
    verifyIdToken: async () => {
      throw new Error("the MCP door never reads Firebase ID tokens");
    },
    getUser: async (uid) => ({disabled: false,
      customClaims: uid === ownerUid ? {adminOwner: true} : {}})}),
  allowedHosts: [HOST]});
export const oauthDeps = (door: TestDoor) => ({db: door.db, now: door.now,
  allowedHosts: [HOST], getUser: doorDeps(door).getUser,
  ensureAccount: async () => undefined});

/** An Owner answering in Admin. */
export const owner = (uid = "owner-uid"): StaffCaller =>
  ({uid, roles: ["adminOwner"]});

export type StartedConnection = Awaited<ReturnType<typeof startConnection>>;

/** An app asks to connect, the way a real one does. */
export async function startConnection(
  deps: Parameters<typeof handleOAuth>[2]) {
  const verifier = "v".repeat(48);
  const redirect = "https://client.example.test/callback";
  const registered = call("POST", "/oauth/register", {body: {
    client_name: "Example Assistant", redirect_uris: [redirect],
    token_endpoint_auth_method: "none"}});
  await handleOAuth(registered.req, registered.res, deps);
  const clientId = (registered.reply.body as {client_id: string}).client_id;
  const authorized = call("GET", "/oauth/authorize", {query: {
    response_type: "code", client_id: clientId, redirect_uri: redirect,
    code_challenge: createHash("sha256").update(verifier).digest("base64url"),
    code_challenge_method: "S256", state: "state-1", scope: "sales.assistant",
    resource: `https://${HOST}/mcp`}});
  await handleOAuth(authorized.req, authorized.res, deps);
  const requestId = new URL(authorized.reply.location).searchParams
    .get("connect") as string;
  /** Trades the approved redirect for an access token. */
  const redeem = async (redirectUrl: string): Promise<string> => {
    const token = call("POST", "/oauth/token", {body: {
      grant_type: "authorization_code", code_verifier: verifier,
      code: new URL(redirectUrl).searchParams.get("code"),
      redirect_uri: redirect, client_id: clientId}});
    await handleOAuth(token.req, token.res, deps);
    return (token.reply.body as {access_token: string}).access_token;
  };
  return {requestId, redeem, call};
}

/** Connects an app with the Owner's approval. */
export async function connect(door: TestDoor,
  access: Parameters<typeof decideConnectionRequest>[2]["access"]) {
  const deps = oauthDeps(door);
  const {requestId, redeem} = await startConnection(deps);
  await readConnectionRequest(deps, owner(door.ownerUid), requestId);
  const {redirectUrl} = await decideConnectionRequest(deps,
    owner(door.ownerUid), {requestId, decision: "approve", access});
  return redeem(redirectUrl);
}

/** A connected assistant: calls tools and keeps every answer it was given. */
export function assistant(door: TestDoor, token: string) {
  const answers: string[] = [];
  const rpc = async (method: string, params: Data = {}) => {
    const request = call("POST", "/mcp", {token,
      body: {jsonrpc: "2.0", id: 1, method, params}});
    assert.equal(await handleMcp(request.req, request.res, doorDeps(door)), true);
    answers.push(JSON.stringify(request.reply.body));
    return (request.reply.body as {result: Data}).result;
  };
  const tool = async (name: string, args: Data = {}) => {
    const result = await rpc("tools/call", {name, arguments: args});
    assert.notEqual(result.isError, true, `${name}: ${
      JSON.stringify(result.content)}`);
    return result.structuredContent as Data;
  };
  const refused = async (name: string, args: Data = {}) => {
    const result = await rpc("tools/call", {name, arguments: args});
    assert.equal(result.isError, true, `${name} should be refused`);
    const [{text}] = result.content as Array<{text: string}>;
    const error = JSON.parse(text) as {code: string; remedy: string};
    assert.ok(error.remedy, `${error.code} says what to do`);
    return error.code;
  };
  const names = async () => ((await rpc("tools/list")).tools as
    Array<{name: string}>).map((entry) => entry.name);
  return {tool, refused, names, answers};
}

/** A merging write as Firestore applies it, with increments resolved. */
export function merged(stored: Record<string, unknown> | undefined,
  patch: Record<string, unknown>): Record<string, unknown> {
  const next = {...stored};
  for (const [key, value] of Object.entries(patch)) {
    next[key] = value instanceof FieldValue ?
      Number(next[key] ?? 0) + (value as unknown as {operand: number}).operand :
      value;
  }
  return next;
}
