import type {MetaTemplateSnapshot} from
  "../../../platform/delivery/organizerWhatsappProvider";
import {BRAND} from "../../../platform/generated/brand";

// The approved WhatsApp templates Catch's own number sends, by name and
// language. Catch's sender token can send messages but cannot read the
// template list, so each one is described here exactly as Meta approved it
// rather than fetched: the name, the language, and where its variables go.
// Every button is static (URL or quick reply), so a send carries no button
// parameters. The text is what the Support thread shows for the send;
// WhatsApp itself renders the approved wording.

export type CatchTemplateName = "city_open" | "event_booking_confirmed" |
  "event_cancelled" | "event_details_changed" | "event_payment_request" |
  "event_starts_soon" |
  "guest_payment_receipt" |
  "guest_refund_receipt" | "host_app_link" | "host_drafts_link" |
  "host_drafts_reminder" | "host_lead_follow_up" |
  "host_lead_welcome" | "host_membership_renewal_reminder" |
  "host_walkthrough_booked";

export interface CatchTemplate {
  name: CatchTemplateName;
  snapshot: MetaTemplateSnapshot;
  /** The conversation subject when the send starts a Support thread. */
  subject: string;
  /** The message text as the Support thread records it. */
  text: (variables: Record<string, string>) => string;
}

function snapshot(name: CatchTemplateName,
  category: MetaTemplateSnapshot["category"], variableNames: string[],
  buttonKinds: MetaTemplateSnapshot["buttonKinds"],
  buttonLabels: string[]): MetaTemplateSnapshot {
  return {
    providerTemplateId: `catch-static-${name}`,
    name,
    language: "en",
    category,
    status: "APPROVED",
    variableNames,
    parameterBindings: variableNames.map((variableName, index) => ({
      variableName, component: "body" as const, position: index + 1,
      buttonIndex: null})),
    hasMediaHeader: false,
    buttonKinds,
    buttonLabels,
    parameterFormat: "POSITIONAL",
  };
}

/** How to stop our WhatsApp messages; an inbound STOP is honored for good. */
const stopLine = `Reply STOP to stop WhatsApp messages from ${BRAND.name}.`;

const hostApp = BRAND.stores.hostAppName;

export const CATCH_TEMPLATES: Readonly<Record<CatchTemplateName,
  CatchTemplate>> = Object.freeze({
    // Guest receipts, sent on the organizer's behalf by the messaging bridge
    // (functions/src/domain/messaging/guestReceipts). Off until Meta approves them
    // and GUEST_RECEIPT_WHATSAPP_ENABLED is on.
    guest_payment_receipt: {
      name: "guest_payment_receipt",
      snapshot: snapshot("guest_payment_receipt", "UTILITY",
        ["first_name", "organizer_name", "item_name", "amount", "reference"],
        [], []),
      subject: "Payment receipt",
      text: (variables) => `Hi ${variables.first_name}, ` +
        `${variables.organizer_name} received your payment of ` +
        `${variables.amount} for ${variables.item_name}. Reference: ` +
        `${variables.reference}. ${BRAND.name} sends this receipt on their ` +
        "behalf.",
    },
    guest_refund_receipt: {
      name: "guest_refund_receipt",
      snapshot: snapshot("guest_refund_receipt", "UTILITY",
        ["first_name", "organizer_name", "item_name", "amount",
          "refunded_total"], [], []),
      subject: "Refund receipt",
      text: (variables) => `Hi ${variables.first_name}, ` +
        `${variables.organizer_name} refunded ${variables.amount} of your ` +
        `payment for ${variables.item_name} (${variables.refunded_total} ` +
        "refunded in all). Your bank or card provider decides when it " +
        `reaches your account. ${BRAND.name} sends this receipt on their ` +
        "behalf.",
    },
    // Prepaid membership renewal reminders, sent on the organizer's behalf
    // by the messaging bridge (functions/src/domain/messaging/
    // hostMembershipRenewals). Off until Meta approves it and
    // HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED is on. The renewal
    // link is a body variable: every period needs a fresh checkout.
    host_membership_renewal_reminder: {
      name: "host_membership_renewal_reminder",
      snapshot: snapshot("host_membership_renewal_reminder", "UTILITY",
        ["first_name", "plan_name", "organizer_name", "amount",
          "renewal_date", "renew_link"], [], []),
      subject: "Membership renewal",
      text: (variables) => `Hi ${variables.first_name}, it's time to ` +
        `renew your ${variables.plan_name} membership with ` +
        `${variables.organizer_name} (${variables.amount}). Renewal date: ` +
        `${variables.renewal_date}. ${BRAND.name} sends this reminder on ` +
        `their behalf. Renew here: ${variables.renew_link}`,
    },
    // How to pay an event offer on the organizer's own payment link, sent on
    // their behalf by the messaging bridge (functions/src/domain/messaging/
    // paymentRequests). Off until Meta approves it and
    // PAYMENT_REQUEST_WHATSAPP_ENABLED is on.
    event_payment_request: {
      name: "event_payment_request",
      snapshot: snapshot("event_payment_request", "UTILITY",
        ["first_name", "organizer_name", "event_name", "amount", "pay_by",
          "pay_link"], [], []),
      subject: "Payment request",
      text: (variables) => `Hi ${variables.first_name}, ` +
        `${variables.organizer_name} is offering you a spot at ` +
        `${variables.event_name}. To take it, pay them ` +
        `${variables.amount} by ${variables.pay_by}: ` +
        `${variables.pay_link}. ${BRAND.name} sends this request on their ` +
        "behalf.",
    },
    // News of a guest's own event, for guests the app can't reach
    // (functions/src/domain/messaging/eventNotices). Off until Meta approves
    // them and EVENT_NOTICE_WHATSAPP_ENABLED (or, for the reminder,
    // EVENT_REMINDER_WHATSAPP_ENABLED) is on. docs/whatsapp_templates.md
    // holds what to submit.
    event_booking_confirmed: {
      name: "event_booking_confirmed",
      snapshot: snapshot("event_booking_confirmed", "UTILITY",
        ["first_name", "event_name", "event_time", "event_place",
          "event_link", "organizer_name"], [], []),
      subject: "Booking confirmed",
      text: (variables) => `Hi ${variables.first_name}, you're booked. ` +
        `Your place at ${variables.event_name} is confirmed: ` +
        `${variables.event_time} at ${variables.event_place}. See your ` +
        `event: ${variables.event_link}\n\n` +
        `${BRAND.name} sends this for ${variables.organizer_name}. ` +
        `${stopLine}`,
    },
    event_details_changed: {
      name: "event_details_changed",
      snapshot: snapshot("event_details_changed", "UTILITY",
        ["first_name", "event_name", "event_time", "event_place",
          "event_link", "organizer_name"], [], []),
      subject: "Event details changed",
      text: (variables) => `Hi ${variables.first_name}, the details of ` +
        `${variables.event_name} have changed. It is now on ` +
        `${variables.event_time} at ${variables.event_place}. See your ` +
        `event: ${variables.event_link}\n\n${BRAND.name} sends this for ` +
        `${variables.organizer_name}. ${stopLine}`,
    },
    event_cancelled: {
      name: "event_cancelled",
      snapshot: snapshot("event_cancelled", "UTILITY",
        ["first_name", "event_name", "event_time", "event_place",
          "organizer_name"], [], []),
      subject: "Event cancelled",
      text: (variables) => `Hi ${variables.first_name}, ` +
        `${variables.event_name} on ${variables.event_time} at ` +
        `${variables.event_place} has been cancelled. ${BRAND.name} sends ` +
        `this for ${variables.organizer_name}. For questions about the ` +
        `event, contact them directly. ${stopLine}`,
    },
    event_starts_soon: {
      name: "event_starts_soon",
      snapshot: snapshot("event_starts_soon", "UTILITY",
        ["first_name", "event_name", "event_time", "event_place",
          "event_link", "organizer_name"], [], []),
      subject: "Event reminder",
      text: (variables) => `Hi ${variables.first_name}, ` +
        `${variables.event_name} starts soon: ${variables.event_time} at ` +
        `${variables.event_place}. See your event: ` +
        `${variables.event_link}\n\n${BRAND.name} sends this for ` +
        `${variables.organizer_name}. ${stopLine}`,
    },
    // To people who asked to hear when we open in their city, once
    // (functions/src/domain/sales/cityOpenings). Off until Meta approves it
    // and CITY_OPENING_WHATSAPP_ENABLED is on.
    city_open: {
      name: "city_open",
      snapshot: snapshot("city_open", "MARKETING",
        ["city", "city_link"], [], []),
      subject: "We're open in your city",
      text: (variables) => `${BRAND.name} is now open in ` +
        `${variables.city}. You asked us to message you the day we opened. ` +
        `See what's on: ${variables.city_link}\n\nThis is the only message ` +
        `we'll send about it. ${stopLine}`,
    },
    host_app_link: {
      name: "host_app_link",
      snapshot: snapshot("host_app_link", "UTILITY", [], ["URL", "URL"],
        ["iPhone", "Android"]),
      subject: `${hostApp} app link`,
      text: () => `Here's the ${hostApp} link you asked for. Tap below to ` +
        "download it, then reply here if you'd like help setting up your " +
        "first event. [Buttons: iPhone, Android]",
    },
    // The link to the drafts a host made with the website's try-it tools, and
    // the one reminder before they are deleted (functions/src/surfaces/website/
    // commands/tryItDraftsWhatsapp.ts). Off until Meta approves them and
    // CATCH_WHATSAPP_DRAFTS_LINK_ENABLED and
    // CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED are on.
    host_drafts_link: {
      name: "host_drafts_link",
      snapshot: snapshot("host_drafts_link", "UTILITY", ["organizer_name"],
        ["URL"], ["Open my drafts"]),
      subject: "Drafts link",
      text: (variables) => "Here's the link to your private drafts for " +
        `${variables.organizer_name}. Open it on any phone or computer and ` +
        "confirm this number with a code. Nobody else can see them until " +
        "you publish. [Button: Open my drafts]",
    },
    host_drafts_reminder: {
      name: "host_drafts_reminder",
      snapshot: snapshot("host_drafts_reminder", "UTILITY",
        ["organizer_name", "keep_until"], ["URL"], ["Open my drafts"]),
      subject: "Drafts reminder",
      text: (variables) => "We're keeping your private drafts for " +
        `${variables.organizer_name} until ${variables.keep_until}, then ` +
        "they're deleted. To keep them, open your drafts below, or sign in " +
        `to ${hostApp} with this number. [Button: Open my drafts]`,
    },
    host_lead_follow_up: {
      name: "host_lead_follow_up",
      snapshot: snapshot("host_lead_follow_up", "MARKETING", ["first_name"],
        ["QUICK_REPLY", "QUICK_REPLY"], ["Book a walkthrough", "Not now"]),
      subject: `${hostApp} follow-up`,
      text: (variables) => `Hi ${variables.first_name}, thanks for asking ` +
        `about ${hostApp}, and sorry we missed you. Would a 15-minute ` +
        "walkthrough help? Reply with a time that suits you. " +
        "[Buttons: Book a walkthrough, Not now]",
    },
    host_lead_welcome: {
      name: "host_lead_welcome",
      snapshot: snapshot("host_lead_welcome", "UTILITY", ["first_name"],
        ["URL"], ["Book a walkthrough"]),
      subject: `${hostApp} welcome`,
      text: (variables) => `Hi ${variables.first_name}, thanks for asking ` +
        `about ${hostApp}. What kind of events do you run? Reply here and ` +
        "we'll help you set up your first one, or book a 15-minute " +
        "walkthrough below. [Button: Book a walkthrough]",
    },
    host_walkthrough_booked: {
      name: "host_walkthrough_booked",
      snapshot: snapshot("host_walkthrough_booked", "UTILITY",
        ["first_name", "slot_time"], [], []),
      subject: `${hostApp} walkthrough`,
      text: (variables) => `Hi ${variables.first_name}, your ${hostApp} ` +
        `walkthrough is booked for ${variables.slot_time} (India time). ` +
        "We'll message you here just before it starts. Need a different " +
        "time? Reply to this message.",
    },
  });

const FIRST_NAME_LIMIT = 40;

/**
 * A template's {{1}} name: the first word of the lead's name, or "there".
 * Punctuation at either end is dropped ("Asha," reads "Asha"), and a word
 * with no letter in it is not a name.
 * @param {unknown} fullName The name the lead typed.
 * @return {string} A first name, or "there".
 */
export function leadFirstName(fullName: unknown): string {
  if (typeof fullName !== "string") return "there";
  const first = fullName.replace(/[\p{Cc}]/gu, " ").trim().split(/\s+/u)[0] ??
    "";
  const word = first.replace(/^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$/gu, "");
  if (!/\p{L}/u.test(word)) return "there";
  return [...word].slice(0, FIRST_NAME_LIMIT).join("");
}
