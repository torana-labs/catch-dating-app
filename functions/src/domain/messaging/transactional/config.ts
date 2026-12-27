import {defineBoolean, defineString} from "firebase-functions/params";
import {messageTypes} from "./messageTypes";
import type {Lane, MessageType} from "./model";

/**
 * Which lanes each message type sends in, and the platform's WhatsApp
 * number. Every lane is off until the owner turns it on for an environment:
 * email also needs the transactional email credential in
 * billingNoticeSettings/platform, and WhatsApp needs the platform number's
 * replies switched on and the type's templates approved by Meta.
 */
export interface BridgeConfig {
  lanes: Readonly<Record<MessageType, Readonly<Record<Lane, boolean>>>>;
  /** The platform's own number, or null while its sends are off. */
  catchWhatsapp: {wabaId: string; phoneNumberId: string} | null;
}

/**
 * The lanes a message of this type is queued in now: ones the type renders,
 * that are switched on, and whose sender is set up.
 * @param {BridgeConfig} config Config.
 * @param {MessageType} type Message type.
 * @return {Lane[]} Lanes, often none.
 */
export function lanesFor(config: BridgeConfig, type: MessageType): Lane[] {
  const lanes = config.lanes[type];
  return messageTypes[type].lanes.filter((lane) =>
    lanes[lane] && (lane !== "whatsapp" || config.catchWhatsapp !== null));
}

const receiptEmail = defineBoolean("GUEST_RECEIPT_EMAIL_ENABLED",
  {default: false});
const receiptWhatsapp = defineBoolean("GUEST_RECEIPT_WHATSAPP_ENABLED",
  {default: false});
// Prepaid membership renewal reminders (domain/payments/hostMemberships/renewals.ts). They
// link to the app's My memberships screen (/app/memberships). Keep both off
// until its renewal action (#3193) ships in a consumer build.
const renewalEmail = defineBoolean(
  "HOST_MEMBERSHIP_RENEWAL_REMINDER_EMAIL_ENABLED", {default: false});
const renewalWhatsapp = defineBoolean(
  "HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED", {default: false});
// How to pay an event offer off-checkout, when the host asks for it to be
// sent (paymentRequests/sendPaymentRequest.ts).
const paymentRequestEmail = defineBoolean("PAYMENT_REQUEST_EMAIL_ENABLED",
  {default: false});
const paymentRequestWhatsapp = defineBoolean(
  "PAYMENT_REQUEST_WHATSAPP_ENABLED", {default: false});
const repliesEnabled = defineBoolean("CATCH_WHATSAPP_REPLIES_ENABLED",
  {default: false});
const wabaId = defineString("CATCH_WHATSAPP_WABA_ID", {default: ""});
const phoneNumberId = defineString("CATCH_WHATSAPP_PHONE_NUMBER_ID",
  {default: ""});

export function bridgeConfig(): BridgeConfig {
  const waba = wabaId.value().trim();
  const number = phoneNumberId.value().trim();
  const whatsappReady = repliesEnabled.value() &&
    /^[0-9]{1,32}$/u.test(waba) && /^[0-9]{1,32}$/u.test(number);
  return {
    lanes: {
      guestPaymentReceipt: {
        email: receiptEmail.value(),
        whatsapp: receiptWhatsapp.value(),
      },
      hostMembershipRenewalReminder: {
        email: renewalEmail.value(),
        whatsapp: renewalWhatsapp.value(),
      },
      paymentRequest: {
        email: paymentRequestEmail.value(),
        whatsapp: paymentRequestWhatsapp.value(),
      },
    },
    catchWhatsapp: whatsappReady ?
      {wabaId: waba, phoneNumberId: number} :
      null,
  };
}
