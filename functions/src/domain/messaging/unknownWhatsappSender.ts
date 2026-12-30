import {readRecords} from
  "../../platform/records/checkedReads";
import {validateOrganizerContactDocument} from
  "../../platform/generated/validators/organizerContactDocument";

// Someone can write to an organizer's number before any campaign has: a
// receipt, a refund or a payment request leaves no record of the number they
// answer from. Their message belongs to the one person who has that number,
// and otherwise to a sender nobody has named yet.

const UNKNOWN_SENDER = /^unknown_[a-f0-9]{40}$/u;

/**
 * Stands in for a contact on the conversation of a number that belongs to
 * nobody in this organizer's people, or to several of them.
 */
export function unknownWhatsappSenderId(endpointHash: string): string {
  return `unknown_${endpointHash.slice(0, 40)}`;
}

/** Whether a conversation's contact id stands for an unknown sender. */
export function isUnknownWhatsappSender(contactId: string): boolean {
  return UNKNOWN_SENDER.test(contactId);
}

/** People sharing a number are few; this many already says "several". */
const SHARED_NUMBER_LIMIT = 10;

/** The one person of this organizer with this number, or null. */
export async function contactWithWhatsappNumber(
  db: FirebaseFirestore.Firestore, organizerId: string, phoneE164: string,
): Promise<string | null> {
  const found = await db.collection("organizerContacts")
    .where("organizerId", "==", organizerId)
    .where("phoneE164", "==", phoneE164)
    .limit(SHARED_NUMBER_LIMIT).get();
  // A full page may hide more people, so it never settles on one.
  if (found.size === SHARED_NUMBER_LIMIT) return null;
  const contacts = readRecords(found.docs, validateOrganizerContactDocument);
  // A damaged record could be a second person, so the number stays unknown.
  if (contacts.length < found.size) return null;
  const people = contacts.filter(({data: contact}) =>
    !contact.deletedAt && !contact.hiddenAt &&
      !contact.mergedIntoContactId && contact.identityState !== "merged");
  return people.length === 1 ? people[0].snap.id : null;
}
