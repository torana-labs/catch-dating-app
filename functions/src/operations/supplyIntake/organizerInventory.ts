/* eslint-disable max-len */
import type {Firestore} from "firebase-admin/firestore";
import {
  ORGANIZER_INVENTORY_LIMIT, readOrganizerInventory,
  type OrganizerInventory, type OrganizerReference,
} from "../../organizers/organizerInventory";
import type {SupplyIntakeRequest} from "./runtime";

export type {OrganizerInventory} from "../../organizers/organizerInventory";

/**
 * Reads the inventory for one request, or returns null when the request must
 * not be compared: an event refresh already names the organizer it reads
 * events for, so matching would only find that organizer again.
 */
export async function loadOrganizerInventory(db: Firestore, request: SupplyIntakeRequest,
  toReference: (organizerId: string, document: unknown) => OrganizerReference,
  limit = ORGANIZER_INVENTORY_LIMIT): Promise<OrganizerInventory | null> {
  if (request.kind === "event_refresh") return null;
  return readOrganizerInventory(db, toReference, limit);
}
