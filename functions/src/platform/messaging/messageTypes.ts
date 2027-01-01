import type {NotificationPreference} from "../push/notifications";
import type {Channel} from "./channels";
import type {ChannelRule} from "./chooser";

export interface MessageRule extends ChannelRule {
  /** The app setting that turns it off, or null when nothing can. */
  readonly setting: NotificationPreference | null;
  /** Conversations ring every signed-in device; the rest ring the newest. */
  readonly devices: "newest" | "every";
  /** Whether it waits for morning where the person lives; see quietUntil. */
  readonly waitsAtNight?: true;
}

/** The other ways to say something a guest must know once the app can't. */
const beyondTheApp = ["whatsapp", "rcs", "sms", "email"] as const;

/**
 * Every kind of message and how it travels: the one place this is decided.
 * To add a kind, add its row here and send it with sendMessage. A channel in
 * `off` is agreed but not switched on: switching it on starts new messages.
 */
const rules = {
  // About an event the guest holds a place in. Someone who books in the app
  // sees it there, so only a booking made on the web is confirmed.
  bookingConfirmed: {purpose: "service", setting: "eventStatusUpdates",
    legs: [["whatsapp", "email"]], off: ["whatsapp"], devices: "newest"},
  eventCancelled: {purpose: "service", setting: "eventStatusUpdates",
    legs: [["app", ...beyondTheApp]], off: ["whatsapp", "rcs", "sms"],
    devices: "newest"},
  eventChanged: {purpose: "service", setting: "eventStatusUpdates",
    legs: [["app", ...beyondTheApp]], off: ["whatsapp", "rcs", "sms"],
    devices: "newest"},
  eventAnnouncement: {purpose: "update", setting: "eventStatusUpdates",
    legs: [["app"]], off: [], devices: "newest"},
  joinRequestDecision: {purpose: "service", setting: "eventStatusUpdates",
    legs: [["app"]], off: [], devices: "newest"},
  waitlistPlace: {purpose: "service", setting: "eventStatusUpdates",
    legs: [["app"]], off: [], devices: "newest"},
  companionReady: {purpose: "update", setting: "eventStatusUpdates",
    legs: [["app"]], off: [], devices: "newest"},
  // News of their own team, turn or result while the event runs.
  eventRunUpdate: {purpose: "service", setting: "eventStatusUpdates",
    legs: [["app", "email"]], off: [], devices: "newest"},
  // From an organizer the person follows.
  organizerNews: {purpose: "update", setting: "organizerUpdates",
    legs: [["app", "whatsapp"]], off: ["whatsapp"], devices: "newest",
    waitsAtNight: true},
  // What is on in someone's city, on Thursday evening, if they asked for it.
  weeklyRoundup: {purpose: "update", setting: "weeklyRoundup",
    legs: [["app"]], off: [], devices: "newest"},
  // Between people.
  newMatch: {purpose: "update", setting: "matches",
    legs: [["app"]], off: [], devices: "every"},
  chatMessage: {purpose: "update", setting: "messages",
    legs: [["app"]], off: [], devices: "every"},
  eventChatMessage: {purpose: "update", setting: "messages",
    legs: [["app"]], off: [], devices: "every"},
  crossPathsInvitation: {purpose: "update", setting: "crossPathsInvitations",
    legs: [["app"]], off: [], devices: "newest"},
  // Timed by the organizer's moments, and held until morning at night.
  eventReminder: {purpose: "reminder", setting: "eventReminders",
    legs: [["app", "whatsapp"]], off: ["whatsapp"], devices: "newest"},
  programReminder: {purpose: "service", setting: null,
    legs: [["whatsapp"]], off: [], devices: "newest",
    whatsappBeforeAnswer: true},
  programAnnouncement: {purpose: "service", setting: null,
    legs: [["whatsapp"]], off: [], devices: "newest",
    whatsappBeforeAnswer: true, waitsAtNight: true},
  // From an organizer's own WhatsApp number, to people who agreed to it.
  organizerCampaign: {purpose: "marketing", setting: null,
    legs: [["whatsapp"]], off: [], devices: "newest", waitsAtNight: true},
  organizerAutomation: {purpose: "marketing", setting: null,
    legs: [["whatsapp"]], off: [], devices: "newest"},
  followerUpdate: {purpose: "update", setting: null,
    legs: [["whatsapp"]], off: [], devices: "newest", waitsAtNight: true},
  // An answer to someone who wrote, on the channel they wrote on.
  conversationReply: {purpose: "service", setting: null,
    legs: [["whatsapp"]], off: [], devices: "newest",
    whatsappBeforeAnswer: true},
  // A host's own check that their number can send.
  senderTest: {purpose: "service", setting: null,
    legs: [["whatsapp"]], off: [], devices: "newest",
    whatsappBeforeAnswer: true},
  // About a place at an event, for someone who may not have the app.
  applicationApproved: {purpose: "service", setting: null,
    legs: [["whatsapp", "sms"], ["email"]], off: [], devices: "newest"},
  eventDayNotice: {purpose: "service", setting: null,
    legs: [["whatsapp", "rcs", "sms"]], off: [], devices: "newest"},
  // To the organizer's own people.
  staffTask: {purpose: "service", setting: null,
    legs: [["app"]], off: [], devices: "newest"},
  agentApprovalAsked: {purpose: "service", setting: null,
    legs: [["app"]], off: [], devices: "every"},
  agentUnusualReading: {purpose: "security", setting: null,
    legs: [["app"]], off: [], devices: "every"},
  paymentsDisconnected: {purpose: "billing", setting: null,
    legs: [["app"]], off: [], devices: "every"},
  organizerBill: {purpose: "billing", setting: null,
    legs: [["app"], ["email"]], off: [], devices: "every"},
  // From our own number and address. Money goes out on both.
  guestPaymentReceipt: {purpose: "billing", setting: null,
    legs: [["whatsapp"], ["email"]], off: ["whatsapp"], devices: "newest",
    whatsappBeforeAnswer: true},
  paymentRequest: {purpose: "billing", setting: null,
    legs: [["whatsapp"], ["email"]], off: ["whatsapp"], devices: "newest",
    whatsappBeforeAnswer: true},
  hostMembershipRenewalReminder: {purpose: "billing", setting: null,
    legs: [["whatsapp"], ["email"]], off: ["whatsapp", "email"],
    devices: "newest", whatsappBeforeAnswer: true},
  // The organizer ended it: what they pay for stops.
  membershipEnding: {purpose: "billing", setting: null,
    legs: [["app"]], off: [], devices: "newest"},
  // To a host who asked to hear from us.
  hostLeadReply: {purpose: "service", setting: null,
    legs: [["whatsapp"]], off: [], devices: "newest",
    whatsappBeforeAnswer: true},
  // Once, a few days before the drafts they made on the website go, to a
  // host who asked for the link to them on WhatsApp.
  hostDraftsReminder: {purpose: "reminder", setting: null,
    legs: [["whatsapp"]], off: [], devices: "newest",
    whatsappBeforeAnswer: true},
  // Once, to people who asked to be told when we open in their city.
  cityOpening: {purpose: "update", setting: null,
    legs: [["whatsapp"]], off: ["whatsapp"], devices: "newest",
    waitsAtNight: true},
  // To us.
  operatorAlert: {purpose: "service", setting: null,
    legs: [["email"]], off: [], devices: "newest"},
} as const satisfies Record<string, MessageRule>;

export type MessageType = keyof typeof rules;

/** The channels a kind of message lists. */
export type ChannelOf<T extends MessageType> =
  (typeof rules)[T]["legs"][number][number];

export const messageRules: Readonly<Record<MessageType, MessageRule>> = rules;

/** Whether a kind of message may use a channel: it lists it, switched on. */
export function usesChannel(type: MessageType, channel: Channel): boolean {
  const rule = messageRules[type];
  return !rule.off.includes(channel) &&
    rule.legs.some((leg) => leg.includes(channel));
}

const settingTypes: Readonly<Record<NotificationPreference, MessageType>> = {
  matches: "newMatch",
  messages: "chatMessage",
  eventReminders: "eventReminder",
  eventStatusUpdates: "eventAnnouncement",
  organizerUpdates: "organizerNews",
  weeklyRoundup: "weeklyRoundup",
  crossPathsInvitations: "crossPathsInvitation",
};

/**
 * The kind of message an app setting governs, for a moment that names only
 * the setting; null for a setting we don't have.
 */
export function messageTypeForSetting(setting: string): MessageType | null {
  return Object.hasOwn(settingTypes, setting) ?
    settingTypes[setting as NotificationPreference] : null;
}
