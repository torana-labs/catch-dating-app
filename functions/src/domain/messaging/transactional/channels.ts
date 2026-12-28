import * as admin from "firebase-admin";
import {
  assertTransactionalEmail,
  type EmailSubmission,
  type TransactionalEmail,
} from "../../../platform/email/emailProvider";
import {platformEmailProvider, type EmailSettings} from
  "../../../platform/email/platformEmailProvider";
import {openChannel} from "../../../platform/messaging/openChannel";
import {MetaProviderError} from
  "../../../platform/delivery/organizerWhatsappProvider";
import {
  catchReplyTemplateSender,
  type CatchTemplateSender,
} from "../catchMessaging/catchSender";
import type {MessageType} from "./model";
import type {RenderedMessage, LoadAccountContact} from "./registry";

export type {EmailSettings};

/** What one send came to, in the delivery core's terms. */
export type Submission =
  | {kind: "accepted"; providerMessageId: string}
  | {kind: "unknown"}
  | {kind: "notSent"}
  | {kind: "failed"; classification: "technical" | "policy"};

/** The senders behind each route. Tests replace them. */
export interface Channels {
  email(settings: EmailSettings, type: MessageType):
    Promise<((message: TransactionalEmail) => Promise<EmailSubmission>) |
      null>;
  whatsapp(scope: {wabaId: string; phoneNumberId: string}, type: MessageType):
    Promise<CatchTemplateSender | null>;
}

export const defaultChannels: Channels = {
  email: async (settings, type) => {
    const [email, provider] = await Promise.all([
      openChannel(admin.firestore(), type, "email"),
      platformEmailProvider(settings)]);
    return email && provider &&
      ((message) => email.submit(provider, message));
  },
  whatsapp: (scope, type) => catchReplyTemplateSender(type)(scope),
};

/** Firebase Auth's view of a recipient's account. */
export const loadAccountContact: LoadAccountContact = async (uid) => {
  try {
    const user = await admin.auth().getUser(uid);
    return {
      uid: user.uid,
      email: user.email && user.emailVerified ? user.email : null,
      phoneE164: user.phoneNumber ?? null,
      displayName: user.displayName ?? null,
      disabled: user.disabled,
    };
  } catch (error) {
    if ((error as {code?: string}).code === "auth/user-not-found") {
      return null;
    }
    throw error;
  }
};

/**
 * Sends one email lane. The intent id is the provider's idempotency key, so
 * a retry after a lost answer cannot deliver twice.
 * @param {object} input Sender, settings, content, address, key, deadline.
 * @return {Promise<Submission>} The outcome.
 */
export async function submitEmail(input: {
  channels: Channels;
  type: MessageType;
  settings: EmailSettings;
  content: NonNullable<RenderedMessage["email"]>;
  to: string;
  idempotencyKey: string;
  deadline: number;
}): Promise<Submission> {
  const send = await input.channels.email(input.settings, input.type)
    .catch(() => null);
  if (!send) return {kind: "notSent"};
  const message: TransactionalEmail = {
    from: input.settings.from,
    to: input.to,
    subject: input.content.subject.slice(0, 200),
    text: input.content.text,
    idempotencyKey: input.idempotencyKey.replace(/[^A-Za-z0-9_-]/gu, "-")
      .slice(0, 160),
    deadlineMillis: input.deadline,
  };
  assertTransactionalEmail(message);
  let result: EmailSubmission;
  try {
    result = await send(message);
  } catch {
    // The idempotency key makes a resend safe, so a thrown send is retried.
    return {kind: "failed", classification: "technical"};
  }
  switch (result.kind) {
  case "accepted":
    return result;
  case "deferred":
    return {kind: "failed", classification: "technical"};
  case "rejected":
    return {kind: "failed", classification: "policy"};
  case "withheld":
    return {kind: "notSent"};
  default:
    return {kind: "unknown"};
  }
}

/**
 * Sends one WhatsApp lane from the platform's number. WhatsApp has no
 * idempotency key, so only a send WhatsApp never received is retried.
 * @param {object} input Sender, scope, template, number.
 * @return {Promise<Submission>} The outcome.
 */
export async function submitWhatsapp(input: {
  channels: Channels;
  type: MessageType;
  scope: {wabaId: string; phoneNumberId: string};
  content: NonNullable<RenderedMessage["whatsapp"]>;
  to: string;
}): Promise<Submission> {
  const send = await input.channels.whatsapp(input.scope, input.type)
    .catch(() => null);
  if (!send) return {kind: "notSent"};
  try {
    const providerMessageId = await send(input.to, input.content.template,
      input.content.variables);
    return {kind: "accepted", providerMessageId};
  } catch (error) {
    if (error instanceof MetaProviderError) {
      if (error.disposition === "requestNotSent") return {kind: "notSent"};
      if (error.httpStatus !== null) {
        return {kind: "failed", classification: "policy"};
      }
    }
    return {kind: "unknown"};
  }
}
