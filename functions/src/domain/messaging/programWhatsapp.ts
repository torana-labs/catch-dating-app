import type {OrganizerMessagingWebhookEventDocument} from
  "../../platform/generated/firestoreAdminTypes";

/** What an organizer's WhatsApp webhook hands to programmes. */
export interface ProgramWhatsappSteps {
  /** A STOP answering a campaign is the household's explicit decline. */
  recordHouseholdStop: (db: FirebaseFirestore.Firestore,
    householdId: string, now: FirebaseFirestore.Timestamp) => Promise<void>;
  /**
   * Puts a guest's message in their programme's inbox before any CRM
   * matching. Anything but "routed" continues to the organizer's contacts.
   */
  routeInbound: (db: FirebaseFirestore.Firestore,
    event: OrganizerMessagingWebhookEventDocument,
    now: FirebaseFirestore.Timestamp) =>
    Promise<{kind: "routed" | "stop" | "notProgramme"}>;
}
