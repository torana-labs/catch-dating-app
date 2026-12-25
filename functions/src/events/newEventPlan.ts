import type {CreateEventCallablePayload} from
  "../shared/generated/createEventCallablePayload";
import type {EventDocument} from
  "../shared/generated/firestoreAdminTypes";

/** What a new event's first live plan offers the change that needs it. */
export interface NewEventPlan {
  exists: boolean;
  create: () => void;
}

/** Builds the plan the defaults ask for and reads for an old one, in the
 * caller's transaction. Live owns the builder; events only calls it.
 */
export type PrepareNewEventPlan = (params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  defaults: CreateEventCallablePayload["eventSuccessDefaults"];
  eventId: string;
  event: EventDocument;
  organizerId: string;
  serverTimestamp?: () => FirebaseFirestore.FieldValue;
}) => Promise<NewEventPlan | null>;
