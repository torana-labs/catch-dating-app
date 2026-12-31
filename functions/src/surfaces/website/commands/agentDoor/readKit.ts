import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {checkRateLimit, type RateLimitConfig} from "../../../../platform/callables/rateLimit";
import type {PersonIds} from "./personIds";
import {AgentDoorRefusal} from "./refusal";
import {isProgramEvent} from "../../../../platform/records/programEvents";

// What every agent read shares (README.md, Reads): the member and organizer
// it runs as, the daily limits it counts against and its input checks.

export type Data = Record<string, unknown>;

/** Counts what a read is about to return, before it returns it. */
export interface AgentReadMeter {
  /**
   * People whose records the answer holds. Refuses past the connection's
   * daily limit, so call it after reading and before returning.
   */
  people(count: number): Promise<void>;
  /** One export file. Refuses past the connection's daily limit. */
  exportFile(): Promise<void>;
}

export interface AgentReadContext {
  db: FirebaseFirestore.Firestore;
  now: Date;
  /** The organizer the agent is connected to; never from the agent. */
  organizerId: string;
  /** The team member who connected the agent, as checked for this call. */
  memberUid: string;
  /** The scopes the member granted. The door already checked the read's own. */
  scopes: ReadonlySet<string>;
  meter: AgentReadMeter;
  /** People's ids as this organizer's agents see them. */
  personIds: PersonIds;
}

export type AgentReadHandler = (context: AgentReadContext, input: Data) =>
  Promise<Data>;

/**
 * The app's own limits, counted apart for agents, so a busy agent never
 * locks the member it runs as out of the app.
 */
export const agentRateLimit = ((db: FirebaseFirestore.Firestore, uid: string,
  action: string, limit: RateLimitConfig) =>
  checkRateLimit(db, uid, `agent_${action}`, limit)) as typeof checkRateLimit;

/** Phone numbers and emails, in any read that can hold them. */
export const CONTACT_DETAILS_SCOPE = "people.contacts:read";

export const text = (value: unknown): string | null =>
  typeof value === "string" && value.trim() !== "" ? value : null;
export const count = (value: unknown): number =>
  Number.isInteger(value) && (value as number) > 0 ? value as number : 0;
export const iso = (value: unknown): string | null =>
  value instanceof Timestamp ? value.toDate().toISOString() : null;
export const isoMillis = (value: number | null | undefined): string | null =>
  typeof value === "number" ? new Date(value).toISOString() : null;

export function only(input: Data, allowed: string[]): void {
  const extra = Object.keys(input).find((key) => !allowed.includes(key));
  if (extra) throw new AgentDoorRefusal(`Unknown input: ${extra}.`);
}

/** The input's page size, or the read's default. */
export function pageLimit(input: Data, fallback: number, max: number): number {
  const limit = input.limit ?? fallback;
  if (!Number.isInteger(limit) || (limit as number) < 1 ||
      (limit as number) > max) {
    throw new AgentDoorRefusal(`limit is 1 to ${max}.`);
  }
  return limit as number;
}

/** A document id the agent sent under `field`, or a refusal naming it. */
export function idInput(input: Data, field: string, refusal: string): string {
  const id = input[field];
  if (typeof id !== "string" || !/^[^/]{1,180}$/u.test(id)) {
    throw new AgentDoorRefusal(refusal);
  }
  return id;
}

/** One of the connected organizer's events, or a refusal. */
export async function agentEvent(context: AgentReadContext, input: Data):
  Promise<{eventId: string; event: Data}> {
  const eventId = idInput(input, "eventId", "Name the event.");
  const event = (await context.db.collection("events").doc(eventId).get())
    .data();
  if (!event || isProgramEvent(event) ||
      event.organizerId !== context.organizerId) {
    throw new AgentDoorRefusal(
      "That event isn't one of this organizer's events.");
  }
  return {eventId, event};
}

/** A request to one of the app's own handlers, as the connected member. */
export function memberRequest(context: AgentReadContext, data: Data):
  CallableRequest<unknown> {
  const {memberUid} = context;
  return {auth: {uid: memberUid, token: {uid: memberUid}}, data,
    rawRequest: {headers: {}}, acceptsStreaming: false,
  } as unknown as CallableRequest<unknown>;
}
