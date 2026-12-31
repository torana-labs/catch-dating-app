import type {Firestore, Transaction} from "firebase-admin/firestore";
import type {CatchTemplateName} from "../catchMessaging/catchTemplates";
import type {Context, Lane, MessageType} from "./model";

/**
 * The messaging bridge's plug-in point. A message type is a subject (one
 * document id), the lanes it can go out in, and a resolve that reads the
 * subject and returns what it says in each of those lanes (the template)
 * and where it goes (the recipient), and a billedTo that says who pays for
 * a WhatsApp one. The bridge owns everything else: lane
 * switches, routes, senders, consent and STOP checks, retries and the
 * send-at-most-once outbox. No message type has its own sender.
 *
 * Adding a message type:
 * 1. add its name to MessageType in
 *    contracts/shared/transactional_messages.schema.json;
 * 2. write its MessageTypeDefinition beside the code that owns its subject;
 * 3. list it in messageTypes.ts and give it lane switches in config.ts;
 * 4. enqueue it with prepareTransactionalMessages (enqueue.ts) in the same
 *    transaction that writes its subject.
 */
export interface RenderedMessage {
  email?: {subject: string; text: string};
  /** An approved template on the platform's own WhatsApp number. */
  whatsapp?: {template: CatchTemplateName; variables: Record<string, string>};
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
  | {
    kind: "ready"; content: RenderedMessage; recipient: Recipient;
    /** The subject is the person's own request for this WhatsApp message. */
    askedForWhatsapp?: true;
  };

/** The organizer a message was sent for, and the event it was about. */
export interface BilledTo {
  organizerId: string;
  eventId: string | null;
}

export interface MessageTypeDefinition {
  readonly type: MessageType;
  /** The lanes this type renders; a lane it leaves out is never queued. */
  readonly lanes: readonly Lane[];
  /**
   * Reads the subject inside the delivery transaction (reads only) and
   * renders it for every lane in lanes. A stop ends every lane of the
   * message.
   */
  resolve(input: {
    db: Firestore;
    tx: Transaction;
    context: Context;
    now: number;
    account: LoadAccountContact;
  }): Promise<ResolvedMessage>;
  /**
   * Who pays what WhatsApp charges for the message: an organizer, or "us" for
   * a message of our own. Read after it was sent, so it answers whatever has
   * happened to the subject since; null only when the subject no longer says.
   */
  billedTo(input: {db: Firestore; context: Context}):
    Promise<BilledTo | "us" | null>;
}
