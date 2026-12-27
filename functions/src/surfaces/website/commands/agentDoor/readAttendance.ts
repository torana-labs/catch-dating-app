import {HttpsError} from "firebase-functions/v2/https";
import {readEventGuestReport, type EventGuest, type EventGuestReport} from
  "../../../../domain/live/eventGuestReport";
import {BRAND} from "../../../../platform/generated/brand";
import {agentEvent, isoMillis, only, pageLimit, type AgentReadContext,
  type AgentReadHandler, type Data} from "./readKit";
import {AgentDoorRefusal} from "./refusal";

// Who came to an event (README.md, Reads). The report is the Host app's own;
// this read only pages it and names each field that leaves.

const STATUSES = ["all", "checked_in", "no_show", "unresolved",
  "waitlisted"] as const;
type Status = typeof STATUSES[number];
const DEFAULT_LIMIT = 50;
const MAX_LIMIT = 100;

const NOTE = "A no-show counts only once a host recorded it. Unresolved " +
  "guests have a place but nobody has marked them: before the event ends " +
  "they may still arrive, and after it they may have come without a check-in.";

/**
 * The last row of a page by the name it showed, and how many rows with that
 * name came before the next page. It holds no attendee id: an id is a hash
 * that can be made from the guest's phone number.
 */
interface Cursor {
  eventId: string;
  status: Status;
  name: string | null;
  seen: number;
}

function decodeCursor(value: unknown, eventId: string, status: Status):
  Cursor | null {
  if (value === undefined) return null;
  try {
    const cursor = JSON.parse(Buffer.from(String(value), "base64url")
      .toString("utf8")) as Cursor;
    if (cursor.eventId === eventId && cursor.status === status &&
        (cursor.name === null || typeof cursor.name === "string") &&
        Number.isSafeInteger(cursor.seen) && cursor.seen > 0) return cursor;
  } catch {
    // Refused below, like any other cursor this read didn't make.
  }
  throw new AgentDoorRefusal("Send nextCursor from the previous page, with " +
    "the same eventId and status.");
}

/** A guest's name, unless it holds a phone number or an email address. */
function shownName(name: string): string | null {
  const plain = name.normalize("NFKC").replace(/\p{Cf}/gu, "").trim();
  return plain === "" || /\S@\S/u.test(plain) ||
    /\p{Nd}(?:[^\p{L}\p{N}]*\p{Nd}){6,}/u.test(plain) ? null : name.trim();
}

/** Names in order, then the guests whose name isn't shown. */
function compareNames(left: string | null, right: string | null): number {
  if (left === right) return 0;
  if (left === null || right === null) return left === null ? 1 : -1;
  const [a, b] = [left.toLowerCase(), right.toLowerCase()];
  return a === b ? (left < right ? -1 : 1) : a < b ? -1 : 1;
}

async function report(context: AgentReadContext, eventId: string):
  Promise<EventGuestReport> {
  try {
    return await readEventGuestReport(context.db, {
      actorUid: context.memberUid, organizerId: context.organizerId, eventId,
      nowMillis: context.now.getTime()});
  } catch (error) {
    if (error instanceof HttpsError && error.code === "resource-exhausted") {
      throw new AgentDoorRefusal("This event's guest list is too long to " +
        "read here. It works for up to 1,000 guests.");
    }
    // One record the report needs isn't in the shape it requires. Neither the
    // organizer nor the agent can repair it, so the app's advice to refresh
    // the event setup would send them in circles.
    if (error instanceof HttpsError && error.code === "failed-precondition") {
      throw new AgentDoorRefusal("This event's guest records can't be read " +
        "right now, and the organizer can't fix that in the app. If it still " +
        `fails in a few minutes, they should tell ${BRAND.name} support ` +
        "which event it is.");
    }
    throw error;
  }
}

export const getAttendance: AgentReadHandler = async (context, input) => {
  only(input, ["eventId", "status", "limit", "cursor"]);
  const status = (input.status ?? "all") as Status;
  if (!STATUSES.includes(status)) {
    throw new AgentDoorRefusal(`status is one of: ${STATUSES.join(", ")}.`);
  }
  const limit = pageLimit(input, DEFAULT_LIMIT, MAX_LIMIT);
  const {eventId} = await agentEvent(context, input);
  const cursor = decodeCursor(input.cursor, eventId, status);
  const {event, totals, guests} = await report(context, eventId);

  const listed = guests
    .filter((guest) => status === "all" || guest.status === status)
    .map((guest) => ({guest, name: shownName(guest.name)}))
    // The report is in id order, which settles guests who share a name.
    .sort((left, right) => compareNames(left.name, right.name));
  const start = cursor ? listed.filter(({name}) =>
    compareNames(name, cursor.name) < 0).length +
    Math.min(cursor.seen, listed.filter(({name}) =>
      name === cursor.name).length) : 0;
  const page = listed.slice(start, start + limit);
  const end = start + page.length;
  const last = page.at(-1);
  const next: Cursor | null = last && end < listed.length ?
    {eventId, status, name: last.name, seen: listed.slice(0, end)
      .filter(({name}) => name === last.name).length} : null;
  await context.meter.people(page.length);
  return {
    event: {eventId, name: event.name, startsAt: isoMillis(
      event.startsAtMillis), endsAt: isoMillis(event.endsAtMillis),
    isOver: event.isOver, isCancelled: event.isCancelled},
    totals: {guests: totals.guests, places: totals.places,
      checkedIn: totals.checkedIn, noShow: totals.noShow,
      unresolved: totals.unresolved, waitlisted: totals.waitlisted,
      invited: totals.invited, cancelled: totals.cancelled},
    guests: page.map(({guest, name}) => row(guest, name)),
    nextCursor: next ? Buffer.from(JSON.stringify(next))
      .toString("base64url") : null,
    note: NOTE,
  };
};

const row = (guest: EventGuest, name: string | null): Data => ({name,
  status: guest.status, partySize: guest.partySize,
  checkedInAt: isoMillis(guest.checkedInAtMillis)});
