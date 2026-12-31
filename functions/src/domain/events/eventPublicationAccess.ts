/**
 * Publication is independent of operational lifecycle and booking provenance:
 * only an explicitly published event is public; anything else fails closed.
 * This predicate grants no organizer, booking, payment or attendee authority.
 */
export function isEventPubliclyAccessible(event: object): boolean {
  return (event as {publicationState?: unknown}).publicationState ===
    "published";
}

/** The meeting place's name as guests read it, or null without one. */
export function eventLocationName(event: {
  meetingLocation?: {name?: string} | null;
  meetingPoint?: string | null;
}): string | null {
  const name = event.meetingLocation?.name?.trim() ||
    event.meetingPoint?.trim();
  return name ? name.slice(0, 240) : null;
}
