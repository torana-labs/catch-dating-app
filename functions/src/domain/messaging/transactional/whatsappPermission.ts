import type {DocumentReference, DocumentSnapshot, Firestore} from
  "firebase-admin/firestore";
import {
  catchWithdrewAllWhatsapp,
  contactPermissionRef,
  contactPermissionStatus,
  readContactPermission,
} from "../../../platform/contact/contactPermissions";
import {permissionFrom} from
  "../../../platform/messaging/channelRefusal";
import type {Permission} from "../../../platform/messaging/chooser";
import type {MessageType} from
  "../../../platform/messaging/messageTypes";
import {CATCH_ENDPOINT_STOPS} from "../catchMessaging/whatsappEndpointStops";
import {catchEndpointHash, catchStopId} from
  "../catchMessaging/whatsappReply";

/** From our number, but not about a booking of the person's own. */
const NOT_ABOUT_A_BOOKING: ReadonlySet<MessageType> =
  new Set<MessageType>(["cityOpening", "hostMembershipRenewalReminder"]);

/**
 * What a person said about a message from our own WhatsApp number. STOP to
 * that number and a withdrawal of all its WhatsApp are a no. Messages about
 * their own bookings have a question of their own (catchBookingConsent), and
 * the latest answer to it counts. An answer about our offers is neither a yes
 * nor a no to them.
 * @param {Function} read Reads one document, in a transaction or not.
 * @param {Firestore} db Firestore.
 * @param {object} person The message, our number, their account and number.
 * @return {Promise<Permission>} Granted, unknown or stopped.
 */
export async function ourWhatsappPermission(
  read: (ref: DocumentReference) => Promise<DocumentSnapshot>,
  db: Firestore,
  {type, scope, uid, phoneE164}: {
    type: MessageType;
    scope: {wabaId: string; phoneNumberId: string};
    uid: string | null;
    phoneE164: string;
  },
): Promise<Permission> {
  const sender = {kind: "catch" as const};
  const [stop, stored] = await Promise.all([
    read(db.collection(CATCH_ENDPOINT_STOPS)
      .doc(catchStopId(scope, catchEndpointHash(phoneE164)))),
    uid ? read(contactPermissionRef(db, uid, sender)) : null,
  ]);
  const permission = stored ?
    readContactPermission(stored.data(), sender) : null;
  if (stop.exists) return "stopped";
  const said = NOT_ABOUT_A_BOOKING.has(type) ? "unknown" :
    contactPermissionStatus(permission, "whatsapp:eventOperations", phoneE164);
  // Said after any withdrawal: one of everything answers this question too.
  if (said !== "unknown") return permissionFrom(said);
  return permission !== null &&
    await catchWithdrewAllWhatsapp(read, db, permission) ?
    "stopped" : "unknown";
}
