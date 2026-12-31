import {defineBoolean, defineString} from "firebase-functions/params";
import {usesChannel} from "../../../platform/messaging/messageTypes";
import {messageTypes} from "./messageTypes";
import type {Lane, MessageType} from "./model";

/**
 * Which lanes each message type sends in, and the platform's WhatsApp
 * number. platform/messaging/messageTypes.ts says which channels a type has
 * and which are off everywhere; these switches turn the rest on one
 * environment at a time:
 * email also needs the transactional email credential in
 * billingNoticeSettings/platform, and WhatsApp needs the platform number's
 * replies switched on and the type's templates approved by Meta.
 */
export interface BridgeConfig {
  /** A type or lane that is left out is off. */
  lanes: Readonly<Partial<Record<MessageType,
    Readonly<Partial<Record<Lane, boolean>>>>>>;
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
  return messageTypes[type].lanes.filter((lane) =>
    config.lanes[type]?.[lane] === true && (lane !== "whatsapp" || config.catchWhatsapp !== null));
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
// News of a running event, for guests the app can't reach
// (eventRunUpdates/tellGuests.ts).
const eventRunUpdateEmail = defineBoolean("EVENT_RUN_UPDATE_EMAIL_ENABLED",
  {default: false});
// That a guest's place is booked, and that their event changed or was
// cancelled, for guests the app can't reach (eventNotices/tellPeople.ts).
const eventNoticeEmail = defineBoolean("EVENT_NOTICE_EMAIL_ENABLED",
  {default: false});
const eventNoticeWhatsapp = defineBoolean("EVENT_NOTICE_WHATSAPP_ENABLED",
  {default: false});
const eventReminderWhatsapp = defineBoolean(
  "EVENT_REMINDER_WHATSAPP_ENABLED", {default: false});
// "We're open in your city", to people who asked for it
// (sales/cityOpenings).
const cityOpeningWhatsapp = defineBoolean("CITY_OPENING_WHATSAPP_ENABLED",
  {default: false});
const repliesEnabled = defineBoolean("CATCH_WHATSAPP_REPLIES_ENABLED",
  {default: false});
const wabaId = defineString("CATCH_WHATSAPP_WABA_ID", {default: ""});
const phoneNumberId = defineString("CATCH_WHATSAPP_PHONE_NUMBER_ID",
  {default: ""});

const on = (type: MessageType, lane: Lane, param: {value(): boolean}) =>
  usesChannel(type, lane) && param.value();

const eventNotice = (type: MessageType) => ({
  email: on(type, "email", eventNoticeEmail),
  whatsapp: on(type, "whatsapp", eventNoticeWhatsapp),
});

export function bridgeConfig(): BridgeConfig {
  const waba = wabaId.value().trim();
  const number = phoneNumberId.value().trim();
  const whatsappReady = repliesEnabled.value() &&
    /^[0-9]{1,32}$/u.test(waba) && /^[0-9]{1,32}$/u.test(number);
  return {
    lanes: {
      guestPaymentReceipt: {
        email: on("guestPaymentReceipt", "email", receiptEmail),
        whatsapp: on("guestPaymentReceipt", "whatsapp", receiptWhatsapp),
      },
      hostMembershipRenewalReminder: {
        email: on("hostMembershipRenewalReminder", "email", renewalEmail),
        whatsapp: on("hostMembershipRenewalReminder", "whatsapp", renewalWhatsapp),
      },
      paymentRequest: {
        email: on("paymentRequest", "email", paymentRequestEmail),
        whatsapp: on("paymentRequest", "whatsapp", paymentRequestWhatsapp),
      },
      eventRunUpdate: {
        email: on("eventRunUpdate", "email", eventRunUpdateEmail),
        whatsapp: false,
      },
      bookingConfirmed: eventNotice("bookingConfirmed"),
      eventChanged: eventNotice("eventChanged"),
      eventCancelled: eventNotice("eventCancelled"),
      eventReminder: {
        email: false,
        whatsapp: on("eventReminder", "whatsapp", eventReminderWhatsapp),
      },
      cityOpening: {
        email: false,
        whatsapp: on("cityOpening", "whatsapp", cityOpeningWhatsapp),
      },
    },
    catchWhatsapp: whatsappReady ?
      {wabaId: waba, phoneNumberId: number} :
      null,
  };
}
