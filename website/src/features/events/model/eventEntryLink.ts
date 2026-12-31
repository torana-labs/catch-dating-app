const parameter = "team";
const entryIdPattern = /^[a-f0-9]{32}$/u;
const storageKey = (eventId: string) => `catch:event-entry:v1:${eventId}`;

/** The link that brings people into one pair or team. */
export function eventEntryLink(eventId: string, entryId: string): string {
  return `${window.location.origin}/events/${encodeURIComponent(eventId)}/?${parameter}=${entryId}`;
}

/**
 * The pair or team this tab was invited to, or null. Booking leaves the page
 * the link opened, so the tab remembers it until the guest has a team.
 */
export function invitedEntryId(eventId: string): string | null {
  const linked = new URLSearchParams(window.location.search).get(parameter);
  try {
    if (linked && entryIdPattern.test(linked)) {
      window.sessionStorage.setItem(storageKey(eventId), linked);
      return linked;
    }
    const stored = window.sessionStorage.getItem(storageKey(eventId));
    return stored && entryIdPattern.test(stored) ? stored : null;
  } catch {
    // Private windows can refuse storage; the link still works on this page.
    return linked && entryIdPattern.test(linked) ? linked : null;
  }
}
