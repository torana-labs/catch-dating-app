import type {ReadModelRow} from "../../../shared/firebase/firebaseReadModels";

/** One coming event, as Your organizer lists it. */
export interface HomeEvent {
  readonly eventId: string;
  readonly name: string | null;
  /** YYYY-MM-DD and HH:MM, where the event is. */
  readonly localDate: string;
  readonly localStartTime: string;
}

const record = (value: unknown): Record<string, unknown> =>
  value && typeof value === "object" && !Array.isArray(value) ? value as Record<string, unknown> : {};
const text = (value: unknown): string | null => typeof value === "string" && value.trim() ? value : null;

/** Private drafts from hostEventSummaries rows. */
export const homeDrafts = (rows: readonly ReadModelRow[]): HomeEvent[] => rows.map(({id, data}) => {
  const row = record(data.row);
  return {eventId: text(data.eventId) ?? id, name: text(row.name), localDate: text(row.localDate) ?? "", localStartTime: text(row.localStartTime) ?? ""};
});

/** Published events from their own documents. */
export const homeEvents = (rows: readonly ReadModelRow[]): HomeEvent[] => rows.map(({id, data}) =>
  ({eventId: id, name: text(data.name), localDate: text(data.eventLocalDate) ?? "", localStartTime: text(data.eventLocalStartTime) ?? ""}));

/** The organizer's page while guests can open it; null while it is private or its address isn't ready. */
export function publicPageHref(row: Record<string, unknown> | null): string | null {
  const path = text(row?.publicPagePath);
  return row?.appVisibility === "discoverable" && path && /^\/organizers\/[A-Za-z0-9/_-]+$/u.test(path) ? path : null;
}

/** The organizer a link names (?organizerId=), or null. */
export function linkedOrganizerId(search: string): string | null {
  const id = new URLSearchParams(search).get("organizerId");
  return id && /^[A-Za-z0-9_-]{1,180}$/u.test(id) ? id : null;
}
