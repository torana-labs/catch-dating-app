import type {
  EventAttendeeDocument,
  EventBookingDocument,
  EventDocument,
  EventRunUpdateDocument,
} from "../../../platform/generated/firestoreAdminTypes";

/** Someone to tell about an event: an account, a guest-list row, or both. */
export interface Person {
  uid: string | null;
  attendeeId: string | null;
  /** The email and phone the guest list holds, for a guest without a
   * confirmed one on an account. */
  email: string | null;
  phoneE164: string | null;
}

/** News about an event as such, rather than about how it is run. */
export type NoticeKind = Extract<EventRunUpdateDocument["kind"],
  "booked" | "changed" | "cancelled" | "reminder">;

/** The kind of message each piece of news is, which decides how it travels. */
export const noticeTypes = {
  booked: "bookingConfirmed",
  changed: "eventChanged",
  cancelled: "eventCancelled",
  reminder: "eventReminder",
} as const satisfies Record<NoticeKind, string>;

/** The app's own name for the same news: its words, and its list in the app. */
export const appNotices = {
  booked: "eventSignup",
  changed: "eventUpdated",
  cancelled: "eventCancelled",
  reminder: "eventReminder",
} as const satisfies Record<NoticeKind, string>;

type Row = Pick<EventAttendeeDocument, "status" | "source" | "linkedUid" |
  "cancelledAt">;
type Booking = Pick<EventBookingDocument, "status" | "cancelledAt">;
type Place = "held" | "waiting" | null;

/**
 * Whether the guest booked through us. A guest the host brought from another
 * booking platform hears from the host, until they sign in to their place.
 */
function bookedWithUs({source, linkedUid}: Row): boolean {
  return Boolean(linkedUid) || source === "webOtp" ||
    source === "catchBooking";
}

/** The place a guest-list row holds. */
export function rowPlace(row: Pick<Row, "status">): Place {
  return row.status === "registered" || row.status === "checkedIn" ?
    "held" : row.status === "waitlisted" ? "waiting" : null;
}

/** The place a booking holds. */
export function bookingPlace(booking: Pick<Booking, "status">): Place {
  return booking.status === "signedUp" ? "held" :
    booking.status === "waitlisted" ? "waiting" : null;
}

/** The refund and the cancellation are timed by different clocks. */
const CLOCKS_DIFFER_MILLIS = 60_000;

/**
 * Whether the place went because the event was cancelled: refunding a
 * cancelled event gives its places back, often before anyone has been told.
 */
function lostToCancellation(place: Row | Booking, event: EventDocument) {
  const at = place.cancelledAt?.toMillis();
  const cancelled = event.cancelledAt?.toMillis();
  return place.status === "cancelled" && event.status === "cancelled" &&
    at !== undefined && cancelled !== undefined && at >= cancelled - CLOCKS_DIFFER_MILLIS;
}

/**
 * Everyone who holds or waits for a place at an event, once each. A guest who
 * booked on the web may have no profile and no booking record, only a row on
 * the guest list; an app booking may have a booking and no row.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} eventId The event.
 * @param {EventDocument} event The event as it is now.
 * @return {Promise<Person[]>} The people.
 */
export async function peopleWithPlaces(
  db: FirebaseFirestore.Firestore, eventId: string, event: EventDocument
): Promise<Person[]> {
  const [rows, bookings] = await Promise.all([
    db.collection("eventAttendees").where("eventId", "==", eventId).get(),
    db.collection("eventBookings").where("eventId", "==", eventId).get(),
  ]);
  const people = new Map<string, Person>();
  for (const doc of rows.docs) {
    const row = doc.data() as EventAttendeeDocument;
    if (!bookedWithUs(row) ||
        !rowPlace(row) && !lostToCancellation(row, event)) continue;
    const uid = row.linkedUid ?? null;
    const key = uid ?? `guest:${doc.id}`;
    if (!people.has(key)) {
      people.set(key, {uid, attendeeId: doc.id, email: row.email ?? null,
        phoneE164: row.phoneE164 ?? null});
    }
  }
  for (const doc of bookings.docs) {
    const booking = doc.data() as EventBookingDocument;
    const {uid} = booking;
    if (typeof uid !== "string" || !uid || people.has(uid) ||
        !bookingPlace(booking) && !lostToCancellation(booking, event)) {
      continue;
    }
    people.set(uid, {uid, attendeeId: null, email: null, phoneE164: null});
  }
  return [...people.values()];
}
