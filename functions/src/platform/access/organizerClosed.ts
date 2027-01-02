import {HttpsError} from "firebase-functions/v2/https";

/** Whether an organizer's owner closed it, or staff archived it. */
export function organizerIsClosed(organizer: unknown): boolean {
  const {archived, status} = (organizer ?? {}) as
    {archived?: unknown; status?: unknown};
  return archived === true || status === "archived";
}

/** Refuses anything new for a closed organizer. */
export function assertOrganizerOpen(organizer: unknown): void {
  if (organizerIsClosed(organizer)) {
    throw new HttpsError("failed-precondition",
      "This organizer has closed.", {reason: "organizerClosed"});
  }
}
