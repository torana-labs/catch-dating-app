import type {
  OrganizerCampaignDocument,
  OrganizerCampaignRecipientDocument,
  ProgramGuestDocument,
} from "../../platform/generated/firestoreAdminTypes";

/*
 * What campaigns need from programmes to message a programme's guests:
 * who a selection reaches, and a guest's current phone.
 */

/**
 * The programme recipient written onto the campaign recipient document.
 * messagingConsent is the approve-time snapshot; dispatch re-reads the
 * household for a live grant check.
 */
export type ProgramAudienceRecipient = NonNullable<
  OrganizerCampaignRecipientDocument["programRecipient"]
> & {
  /** Null when nobody in the recipient has a phone to send to. */
  phoneE164: string | null;
  /** They haven't answered, and the host hasn't confirmed that they agreed. */
  unconfirmed: boolean;
};

export type ReadProgramAudience = (params: {
  db: FirebaseFirestore.Firestore;
  organizerId: string;
  source: OrganizerCampaignDocument["recipientSource"];
  tx?: FirebaseFirestore.Transaction;
}) => Promise<ProgramAudienceRecipient[]>;

/** The phone the organizer may use for this guest, under its field rules. */
export type ReadProgramGuestPhone = (params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  programId: string;
  organizerId: string;
  guestId: string;
  guest: ProgramGuestDocument;
}) => Promise<string | null>;
