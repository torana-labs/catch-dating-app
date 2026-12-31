import type {HostStartFormat} from "../../../content/hostStart";

/** A new event as the host types it. */
export interface NewEventFields {
  readonly format: HostStartFormat | null;
  readonly name: string;
  readonly date: string;
  readonly time: string;
  readonly place: string;
}
export const emptyNewEvent: NewEventFields = {format: null, name: "", date: "", time: "", place: ""};

export type NewEventProblem = "formatRequired" | "nameRequired" | "dateRequired" | "datePast" | "timeRequired";
export type NewEventProblems = Partial<Record<keyof NewEventFields, NewEventProblem>>;

/** YYYY-MM-DD on the reader's own calendar. */
export function localDay(at: Date): string {
  return `${at.getFullYear()}-${String(at.getMonth() + 1).padStart(2, "0")}-${String(at.getDate()).padStart(2, "0")}`;
}

/**
 * What is missing. A passed day is caught here; a passed hour today depends on
 * the event's city, so the command says that.
 */
export function newEventProblems({format, name, date, time}: NewEventFields, now: Date): NewEventProblems {
  return {
    ...(format ? {} : {format: "formatRequired" as const}),
    ...(name.trim() ? {} : {name: "nameRequired" as const}),
    ...(!/^\d{4}-\d{2}-\d{2}$/u.test(date) ? {date: "dateRequired" as const} : date < localDay(now) ? {date: "datePast" as const} : {}),
    ...(/^\d{2}:\d{2}$/u.test(time) ? {} : {time: "timeRequired" as const}),
  };
}

/** The draft a new event became, for the step after it. */
export interface SavedDraft {
  readonly eventId: string;
  readonly name: string;
  readonly localDate: string;
  readonly localStartTime: string;
  /** Read from a link, so it is tidied up with an unused page after 30 days. */
  readonly imported: boolean;
}
