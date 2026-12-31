import * as admin from "firebase-admin";
import type {Message as FcmMessage} from "firebase-admin/messaging";
import type {GupshupSmsTransport} from "../delivery/gupshupSmsTransport";
import type {MetaWhatsappProvider} from
  "../delivery/organizerWhatsappProvider";
import type {TransactionalEmailProvider} from "../email/emailProvider";
import {buildFcmMessage, type FcmParams} from "../push/notifications";
import type {Channel} from "./channels";
import {messageRules, type ChannelOf, type MessageType} from
  "./messageTypes";
import {stoppedChannels} from "./stop";

/** Hands one encoded push to Google and returns its id. */
export type HandPush = (push: FcmMessage) => Promise<string>;

/** What someone answering a guest sees while WhatsApp is stopped. */
export const WHATSAPP_PAUSED = "WhatsApp messages are paused right now. " +
  "Your reply wasn’t sent. Try again later.";

type Send<P, M extends keyof P> = P[M] extends
  (...args: infer A) => infer R ?
  (provider: Pick<P, M>, ...args: A) => R : never;

/** What each channel can do once it is open. */
export interface OpenChannels {
  app: {
    /** Encodes a push, so a sender can do it before claiming the send. */
    encode(push: FcmParams): FcmMessage;
    /** Rings one device. A lost answer throws: never send it again. */
    ring: HandPush;
  };
  whatsapp: {
    sendTemplate: Send<MetaWhatsappProvider, "sendTemplate">;
    sendText: Send<MetaWhatsappProvider, "sendText">;
  };
  sms: {submit: Send<GupshupSmsTransport, "submit">};
  rcs: {
    sendText<I, O>(provider: {sendText(message: I): Promise<O>}, message: I):
      Promise<O>;
  };
  email: {submit: Send<TransactionalEmailProvider, "submit">};
}

export type OpenChannel<C extends Channel> = OpenChannels[C];

const channels: OpenChannels = {
  app: {
    encode: buildFcmMessage,
    ring: (push) => admin.messaging().send(push),
  },
  whatsapp: {
    sendTemplate: (provider, message) => provider.sendTemplate(message),
    sendText: (provider, message) => provider.sendText(message),
  },
  sms: {
    submit: (transport, ...message) => transport.submit(...message),
  },
  rcs: {sendText: (provider, message) => provider.sendText(message)},
  email: {submit: (provider, message) => provider.submit(message)},
};

/**
 * Opens a channel for one kind of message, or returns null when the kind has
 * it switched off or staff have stopped it. This is the only way to a
 * provider for a sender that keeps its own record of each attempt (consent,
 * budget, at most one send); everything else uses sendMessage. Open it before
 * reserving the attempt, so a stop holds the message instead of using it up.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {MessageType} type The kind of message.
 * @param {Channel} channel A channel in that kind's row.
 * @return {Promise<OpenChannel | null>} The channel, when it may be used.
 */
export async function openChannel<T extends MessageType,
  C extends ChannelOf<T>>(
  db: FirebaseFirestore.Firestore, type: T, channel: C,
): Promise<OpenChannel<C> | null> {
  if (messageRules[type].off.includes(channel)) return null;
  if ((await stoppedChannels(db)).has(channel)) return null;
  return channels[channel];
}
