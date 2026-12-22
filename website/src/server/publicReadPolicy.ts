/** Path and id checks for the public page reads; publication is decided by the read models. */
export function publicDocumentId(value: unknown): value is string {
  return typeof value === "string" && /^[A-Za-z0-9][A-Za-z0-9_-]{0,179}$/u.test(value);
}

export function organizerPath(value: unknown): value is string {
  return typeof value === "string" && value.length <= 240 &&
    /^\/organizers\/(?:[a-z0-9-]+\/){1,2}$/u.test(value);
}

/**
 * The record an address the apps used to share names. They sent record ids:
 * `/organizers/<organizer id>` and `/organizers/<organizer id>/events/<event id>`.
 * Those links are in chats and bios for good, so they keep resolving.
 */
export function appSharedRecord(pathname: string): {organizerId: string; eventId: string | null} | null {
  const match = /^\/organizers\/([^/]+)(?:\/events\/([^/]+))?\/?$/u.exec(pathname);
  if (!match) return null;
  const [, organizerId, eventId = null] = match;
  if (!publicDocumentId(organizerId) || (eventId !== null && !publicDocumentId(eventId))) return null;
  return {organizerId, eventId};
}

export {publicJsonLd} from "../shared/next/publicJsonLd.ts";
