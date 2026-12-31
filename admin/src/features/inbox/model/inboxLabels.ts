import type {InboxItem, InboxPage, InboxScope, InboxType} from "../api/inboxRepository";
import {usualReplyLabel} from "./leadReply";
import {replyDeadline} from "./replyDeadline";

export const inboxScopeLabels: Record<Exclude<InboxScope, "working" | "followUps">, string> = {
  waiting: "Waiting", mine: "Mine", snoozed: "Snoozed", done: "Done",
};

export const inboxTypeLabel: Record<InboxType, string> = {
  listing: "Listing", event: "Event", claim: "Claim", enquiry: "Enquiry", lead: "Lead", access: "Launch access", stuck: "Stuck",
  takedown: "Listing request",
};

const hour = 3_600_000;

/** How long an item has waited, as the queue says it: "3 days", "20 hours", "Just now". */
export function waitingLabel(since: string, now: number = Date.now()): string {
  const hours = Math.max(0, Math.floor((now - Date.parse(since)) / hour));
  if (hours < 1) return "Just now";
  if (hours < 48) return `${hours} ${hours === 1 ? "hour" : "hours"}`;
  const days = Math.floor(hours / 24);
  return `${days} days`;
}

/** Two days waiting is late; three is overdue. */
export function waitingTone(since: string, now: number = Date.now()): "warning" | "danger" | undefined {
  const hours = (now - Date.parse(since)) / hour;
  return hours >= 72 ? "danger" : hours >= 48 ? "warning" : undefined;
}

/** The color of an item's wait: a lead goes by its reply deadline until it is answered, everything else by how long it has waited. */
export function itemTone(item: InboxItem, now: number = Date.now()): "warning" | "danger" | undefined {
  if (item.firstReply) return undefined;
  const deadline = replyDeadline(item, now);
  return deadline ? deadline.overdue ? "danger" : deadline.soon ? "warning" : undefined : waitingTone(item.waitingSince, now);
}

/**
 * The note under the queue title: "oldest 3 days · 2 replies overdue · usual reply 2 hr this week".
 * Its counts come from the server, so they cover every item and not only the page.
 */
export function queueNote(oldestWaitingSince: string | null, replies: InboxPage["replies"] | null, now: number = Date.now()) {
  const overdue = replies?.overdue ?? 0;
  return [oldestWaitingSince ? `oldest ${waitingLabel(oldestWaitingSince, now)}` : null,
    overdue ? `${overdue} ${overdue === 1 ? "reply" : "replies"} overdue` : null,
    usualReplyLabel(replies)].filter(Boolean).join(" · ") || null;
}
