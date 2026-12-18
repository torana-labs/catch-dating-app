import type {Firestore, Transaction} from "firebase-admin/firestore";
import type {CatchTemplateName} from "../../catchMessaging/catchTemplates";
import type {Context, MessageType} from "./model";

/**
 * What a message type gives the bridge. The bridge owns lanes, routes,
 * senders, consent checks, retries and the outbox; a message type only reads
 * its subject and says what the message says in each lane. Adding a message
 * type adds one definition to messageTypes.ts, never a channel-specific
 * sender.
 */
export interface RenderedMessage {
  email: {subject: string; text: string};
  /** An approved template on the platform's own WhatsApp number. */
  whatsapp: {template: CatchTemplateName; variables: Record<string, string>};
}

/** Where the message can go, as the subject knows the recipient. */
export interface Recipient {
  email: string | null;
  phoneE164: string | null;
}

/** A recipient's account, as Firebase Auth has it now. */
export interface AccountContact {
  uid: string;
  /** Only a verified address. */
  email: string | null;
  phoneE164: string | null;
  displayName: string | null;
  disabled: boolean;
}

export type LoadAccountContact = (uid: string) =>
  Promise<AccountContact | null>;

export type ResolvedMessage =
  | {kind: "stop"; reason: string}
  | {kind: "ready"; content: RenderedMessage; recipient: Recipient};

export interface MessageTypeDefinition {
  readonly type: MessageType;
  /**
   * Reads the subject inside the delivery transaction (reads only) and
   * renders it. A stop ends every lane of the message.
   */
  resolve(input: {
    db: Firestore;
    tx: Transaction;
    context: Context;
    now: number;
    account: LoadAccountContact;
  }): Promise<ResolvedMessage>;
}
