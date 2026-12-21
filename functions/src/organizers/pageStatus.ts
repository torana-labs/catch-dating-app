/**
 * Publish states in which an organizer's public page is off the site
 * (contracts/firestore/organizers.schema.json, publicPage.publishStatus).
 * A takedown sets one of them; anything that shows the organizer to a
 * stranger, a listing or a sales pitch, stops at either.
 */
export const ORGANIZER_PAGE_OFF_STATUSES: readonly string[] =
  ["suppressed", "removed"];

/** Whether an organizer document's public page is off the site. */
export function organizerPageOff(organizer: unknown): boolean {
  if (!organizer || typeof organizer !== "object") return false;
  const page = (organizer as {publicPage?: unknown}).publicPage;
  if (!page || typeof page !== "object") return false;
  const status = (page as {publishStatus?: unknown}).publishStatus;
  return typeof status === "string" &&
    ORGANIZER_PAGE_OFF_STATUSES.includes(status);
}
