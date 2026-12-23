import type {Firestore, Transaction} from "firebase-admin/firestore";
import type {MetaWhatsappProvider, OrganizerTokenStore} from
  "../../platform/delivery/organizerWhatsappProvider";
import type {Message} from "firebase-admin/messaging";
import type {ResolvedRecipient} from "../../moments/momentDocuments";
import type {AnchorFacts, MomentAction, MomentDefinition, RunRecord} from
  "../../moments/momentModel";
import type {SuppressionReason} from "../../moments/momentPolicy";

/*
 * What the moments runner needs from programmes, which own the durable
 * sends to a programme's guests and staff. Programmes implement these; the
 * runner journals their outcomes.
 */

/** How the runner should journal a durable-delivery outcome. */
export type ProgramReminderOutcome =
  | {kind: "sent"}
  | {kind: "suppressed"; reason: SuppressionReason}
  /** Transient withholding — the run should re-fire, not mark sent. */
  | {kind: "retry"; reason: string};

export interface ProgramActivityRequest {
  moment: MomentDefinition;
  run: RunRecord;
  facts: AnchorFacts;
  recipient: ResolvedRecipient;
  copy: {title: string; body: string};
}

export type ProgramActivityOutcome =
  | {kind: "sent"; deliveryMessageId: string;
    deliveryState: "accepted" | "unknown" | "delivered" | "read"}
  | {kind: "suppressed"; reason: SuppressionReason;
    deliveryMessageId?: string; activityRecorded?: true}
  | {kind: "retry"; reason: string; notBefore?: number};

export interface ProgramReminderRequest {
  moment: MomentDefinition;
  run: RunRecord;
  facts: AnchorFacts;
  recipient: ResolvedRecipient;
  action: Extract<MomentAction, {kind: "sendTemplate"}>;
}

export type ProgramFcmSender = (message: Message) => Promise<string>;

/** Reconciles a run's journal with the programme's delivery records. */
export interface ProgramActivityJournals {
  /** Repairs the journal from committed delivery receipts. */
  recover: (db: Firestore, run: RunRecord,
    dayKey: (programId: string, at: number) => string | Promise<string>) =>
    Promise<number>;
  /** False while a send is still in flight or missing from the journal. */
  canClose: (tx: Transaction, db: Firestore, run: RunRecord, now: number) =>
    Promise<boolean>;
  /** Whether every attempt behind this journal row was proven unsent. */
  canRetry: (db: Firestore, run: RunRecord, recipientKey: string,
    messageId: unknown, programId: string, organizerId: string | null,
    now: number) => Promise<boolean>;
}

export interface ProgramMomentSends {
  deliverReminder: (params: ProgramReminderRequest & {
    db: Firestore;
    provider: MetaWhatsappProvider;
    credentials: OrganizerTokenStore;
    now: () => number;
  }) => Promise<ProgramReminderOutcome>;
  deliverActivity: (params: ProgramActivityRequest & {
    db: Firestore;
    now: () => number;
    send: ProgramFcmSender;
  }) => Promise<ProgramActivityOutcome>;
  journals: ProgramActivityJournals;
}
