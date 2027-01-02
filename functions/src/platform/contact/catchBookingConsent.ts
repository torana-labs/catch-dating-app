import {createHash} from "node:crypto";
import {BRAND} from "../generated/brand";

/**
 * The words people say yes to for booking messages from our own WhatsApp
 * number, by version. The app and the website show them and send the version;
 * the receipt keeps the hash. Never change a version that was offered: add
 * one, and list it in grant_booking_messages_permission_payload.
 */
const catchBookingConsentCopy = {
  "catch-booking-whatsapp-v1":
    `Send me WhatsApp messages from ${BRAND.name} about my bookings: ` +
    "confirmations, changes and reminders. Optional.",
} as const;

/** What a yes to this version is stored with. */
export function catchBookingConsentCopyHash(
  version: keyof typeof catchBookingConsentCopy): string {
  return createHash("sha256").update([version, "whatsapp", "eventOperations",
    catchBookingConsentCopy[version]].join("|")).digest("hex");
}
