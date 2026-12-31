import type {DocumentReference, DocumentSnapshot, Firestore} from
  "firebase-admin/firestore";
import {
  catchWithdrewAllWhatsapp,
  contactPermissionRef,
  contactPermissionStatus,
  readContactPermission,
} from "../../../platform/contact/contactPermissions";
import type {Permission} from "../../../platform/messaging/chooser";
import {CATCH_ENDPOINT_STOPS} from "../catchMessaging/whatsappEndpointStops";
import {catchEndpointHash, catchStopId} from
  "../catchMessaging/whatsappReply";

/**
 * What a person said about WhatsApp from our own number. STOP to that number
 * and a withdrawal of all its WhatsApp are a no. Turning only our marketing
 * off is not a no to a message about their own booking, and not a yes either.
 * @param {Function} read Reads one document, in a transaction or not.
 * @param {Firestore} db Firestore.
 * @param {object} person Our number, their account and the number to message.
 * @return {Promise<Permission>} Granted, unknown or stopped.
 */
export async function ourWhatsappPermission(
  read: (ref: DocumentReference) => Promise<DocumentSnapshot>,
  db: Firestore,
  {scope, uid, phoneE164}: {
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
  if (stop.exists || permission !== null &&
      await catchWithdrewAllWhatsapp(read, db, permission)) return "stopped";
  return contactPermissionStatus(permission, "whatsapp:marketing",
    phoneE164) === "optedIn" ? "granted" : "unknown";
}
