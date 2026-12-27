import type {NotificationPreference} from "../push/notifications";
import type {ChannelRule} from "./chooser";

export interface MessageRule extends ChannelRule {
  /** The app setting that turns it off, or null when nothing can. */
  readonly setting: NotificationPreference | null;
  /** Conversations ring every signed-in device; the rest ring the newest. */
  readonly devices: "newest" | "every";
}

/** The other ways to say something a guest must know once the app can't. */
const beyondTheApp = ["whatsapp", "rcs", "sms", "email"] as const;

/**
 * Every kind of message and how it travels: the one place this is decided.
 * To add a kind, add its row here and send it with sendMessage. A channel in
 * `off` is agreed but not switched on: switching it on starts new messages.
 */
const rules = {
  // About an event the guest holds a place in.
  eventCancelled: {purpose: "service", setting: "eventStatusUpdates",
    legs: [["app", ...beyondTheApp]], off: beyondTheApp, devices: "newest"},
  eventChanged: {purpose: "service", setting: "eventStatusUpdates",
    legs: [["app", ...beyondTheApp]], off: beyondTheApp, devices: "newest"},
  eventAnnouncement: {purpose: "update", setting: "eventStatusUpdates",
    legs: [["app"]], off: [], devices: "newest"},
  joinRequestDecision: {purpose: "service", setting: "eventStatusUpdates",
    legs: [["app"]], off: [], devices: "newest"},
  waitlistPlace: {purpose: "service", setting: "eventStatusUpdates",
    legs: [["app"]], off: [], devices: "newest"},
  companionReady: {purpose: "update", setting: "eventStatusUpdates",
    legs: [["app"]], off: [], devices: "newest"},
  // From an organizer the person follows.
  organizerNews: {purpose: "update", setting: "organizerUpdates",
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
} as const satisfies Record<string, MessageRule>;

export type MessageType = keyof typeof rules;

export const messageRules: Readonly<Record<MessageType, MessageRule>> = rules;
