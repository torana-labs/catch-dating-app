import {SecretManagerServiceClient} from "@google-cloud/secret-manager";
import {getApp} from "firebase-admin/app";
import {getFirestore, type Firestore} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import {defineString} from "firebase-functions/params";
import {MetaWhatsappProvider} from
  "../../../platform/delivery/organizerWhatsappProvider";
import {BRAND} from "../../../platform/generated/brand";
import {openChannel, type OpenChannel, WHATSAPP_PAUSED} from
  "../../../platform/messaging/openChannel";
import {stoppedChannels} from "../../../platform/messaging/stop";
import type {MessageType as TransactionalType} from "../transactional/model";
import type {CatchTextSender} from "./autoReply";
import {CATCH_TEMPLATES, type CatchTemplateName} from "./catchTemplates";

const SEND_TIMEOUT_MS = 10_000;

// A pinned CATCH_WHATSAPP_ACCESS_TOKEN version. Blank keeps replies off
// while routing still works.
export const autoReplyCredentialVersion = defineString(
  "CATCH_WHATSAPP_AUTOREPLY_CREDENTIAL_VERSION", {default: ""});

/** One credential version of the platform's own number. */
export interface CatchSenderConfig {
  credentialVersion: string;
  graphVersion: string;
  wabaId: string;
  phoneNumberId: string;
}

/** Replaced by tests. */
export interface CatchSenderDeps {
  readSecret?: (version: string) => Promise<string>;
  fetch?: typeof fetch;
  now?: () => number;
  open?: (type: CatchMessageType) => Promise<OpenChannel<"whatsapp"> | null>;
}

/** The kinds of message that go out from our own number. */
export type CatchMessageType = "conversationReply" | "hostLeadReply" |
  "hostDraftsReminder" | TransactionalType;

interface Account {provider: MetaWhatsappProvider; accessToken: string}
const accounts = new Map<string, Promise<Account>>();

/**
 * A text sender for the platform's own WhatsApp number, from a pinned version
 * of its sender token. Null when this environment names no credential version
 * or WhatsApp is stopped, so routing still works and replies are skipped.
 * Ask for one per message, before claiming it: a stop holds from the next.
 */
export async function catchTextSender(config: CatchSenderConfig,
  deps: CatchSenderDeps = {}): Promise<CatchTextSender | null> {
  const open = await openSender("conversationReply", config, deps);
  return open && (async (toE164, body) => (await open.channel.sendText(
    open.provider, {accessToken: open.accessToken,
      phoneNumberId: config.phoneNumberId, toE164, body,
      deadline: open.now() + SEND_TIMEOUT_MS})).providerMessageId);
}

/** One approved-template send to one WhatsApp number; returns its id. */
export type CatchTemplateSender = (toE164: string,
  template: CatchTemplateName, variables: Record<string, string>) =>
  Promise<string>;

/**
 * A template sender for the platform's own number: catchTextSender's rules,
 * for one kind of message.
 */
export async function catchTemplateSender(type: CatchMessageType,
  config: CatchSenderConfig, deps: CatchSenderDeps = {}):
  Promise<CatchTemplateSender | null> {
  const open = await openSender(type, config, deps);
  return open && (async (toE164, template, variables) =>
    (await open.channel.sendTemplate(open.provider, {
      accessToken: open.accessToken, phoneNumberId: config.phoneNumberId,
      toE164, template: CATCH_TEMPLATES[template].snapshot, variables,
      deadline: open.now() + SEND_TIMEOUT_MS})).providerMessageId);
}

async function openSender(type: CatchMessageType, config: CatchSenderConfig,
  deps: CatchSenderDeps) {
  const version = config.credentialVersion.trim();
  if (!version) return null;
  if (!isCatchSenderCredentialVersion(version) ||
      !/^v[1-9][0-9]*\.[0-9]+$/u.test(config.graphVersion)) {
    throw new Error("Catch sender credential is misconfigured.");
  }
  const channel = await (deps.open ??
    ((kind) => openChannel(getFirestore(), kind, "whatsapp")))(type);
  if (!channel) return null;
  const now = deps.now ?? Date.now;
  // Only the real credential is kept, one per version per server.
  const account = deps.readSecret ?
    await readAccount(version, config, deps.readSecret, deps.fetch, now) :
    await sharedAccount(version, config);
  return {channel, now, ...account};
}

function sharedAccount(version: string, config: CatchSenderConfig):
  Promise<Account> {
  const key = JSON.stringify([version, config.graphVersion, config.wabaId,
    config.phoneNumberId]);
  const held = accounts.get(key);
  if (held) return held;
  const account = readAccount(version, config, readPinnedSecret);
  accounts.set(key, account);
  account.catch(() => accounts.delete(key));
  return account;
}

async function readAccount(version: string, config: CatchSenderConfig,
  readSecret: (version: string) => Promise<string>,
  send: typeof fetch = (...args) => fetch(...args),
  now: () => number = Date.now): Promise<Account> {
  const accessToken = parseCatchSenderCredential(await readSecret(version),
    config);
  return {accessToken, provider: new MetaWhatsappProvider({appId: "",
    appSecret: "", configId: "", graphVersion: config.graphVersion}, send,
  now)};
}

const replyCredential = defineString(
  "CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION", {default: ""});
const replyGraph = defineString("CATCH_WHATSAPP_REPLY_GRAPH_VERSION",
  {default: ""});

type Scope = Pick<CatchSenderConfig, "wabaId" | "phoneNumberId">;
const replyConfig = ({wabaId, phoneNumberId}: Scope): CatchSenderConfig =>
  ({credentialVersion: replyCredential.value().trim(),
    graphVersion: replyGraph.value().trim(), wabaId, phoneNumberId});

/** What a staff member sees when our number has no sender for them. */
export async function noCatchSender(db: Firestore): Promise<HttpsError> {
  return new HttpsError("unavailable",
    (await stoppedChannels(db)).has("whatsapp") ? WHATSAPP_PAUSED :
      `${BRAND.name}'s WhatsApp sender isn't set up in this environment.`);
}

/** Our number's template sender for one kind, from the reply credential. */
export function catchReplyTemplateSender(type: CatchMessageType):
  (scope: Scope) => Promise<CatchTemplateSender | null> {
  return (scope) => catchTemplateSender(type, replyConfig(scope));
}

/** Our number's text sender, from the reply credential. */
export function catchReplyTextSender(scope: Scope):
  Promise<CatchTextSender | null> {
  return catchTextSender(replyConfig(scope));
}

async function readPinnedSecret(version: string): Promise<string> {
  const project = getApp().options.projectId || process.env.GCLOUD_PROJECT;
  if (!project || !version.startsWith(`projects/${project}/secrets/`)) {
    throw new Error("Catch credential project mismatch");
  }
  const [value] = await new SecretManagerServiceClient()
    .accessSecretVersion({name: version});
  const data = value.payload?.data;
  if (!data) throw new Error("Catch credential unavailable");
  return typeof data === "string" ? data : Buffer.from(data).toString("utf8");
}

/**
 * The access token in a pinned `catch.whatsapp-sender-token/v1` secret,
 * bound to exactly this WABA and phone number; anything else throws.
 */
function parseCatchSenderCredential(raw: string,
  scope: {wabaId: string; phoneNumberId: string}): string {
  if (raw.length > 8192) throw new Error("Invalid credential size");
  const value = JSON.parse(raw);
  if (!value || typeof value !== "object" || Array.isArray(value) ||
      Object.keys(value).sort().join(",") !==
        "accessToken,phoneNumberId,schema,wabaId" ||
      value.schema !== "catch.whatsapp-sender-token/v1" ||
      value.wabaId !== scope.wabaId ||
      value.phoneNumberId !== scope.phoneNumberId ||
      typeof value.accessToken !== "string" || !value.accessToken ||
      value.accessToken.length > 4096 || /\s/u.test(value.accessToken)) {
    throw new Error("Invalid credential binding");
  }
  return value.accessToken;
}

/** A pinned secret version resource for the Catch sender token. */
function isCatchSenderCredentialVersion(value: string): boolean {
  const parts = value.split("/");
  return parts.length === 6 && parts[0] === "projects" &&
    /^[A-Za-z0-9:-]+$/u.test(parts[1]) && parts[2] === "secrets" &&
    parts[3] === "CATCH_WHATSAPP_ACCESS_TOKEN" && parts[4] === "versions" &&
    /^[1-9][0-9]*$/u.test(parts[5]) && !/\s/u.test(value);
}
