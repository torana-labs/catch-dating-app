import type {InboxItem, InboxScope, InboxType} from "../api/inboxRepository";
import {replyDeadline} from "./replyDeadline";

export const inboxScopeLabels: Record<Exclude<InboxScope, "working">, string> = {
  waiting: "Waiting", mine: "Mine", snoozed: "Snoozed", done: "Done",
};

export const inboxTypeLabel: Record<InboxType, string> = {
  listing: "Listing", event: "Event", claim: "Claim", enquiry: "Enquiry", lead: "Website lead", access: "Launch access", stuck: "Stuck",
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

/** The colour of an item's wait: a lead goes by its reply deadline, everything else by how long it has waited. */
export function itemTone(item: InboxItem, now: number = Date.now()): "warning" | "danger" | undefined {
  const deadline = replyDeadline(item, now);
  return deadline ? deadline.overdue ? "danger" : deadline.soon ? "warning" : undefined : waitingTone(item.waitingSince, now);
}

/** The note under the queue title: "oldest 3 days · 2 replies overdue · 6 ready to decide". */
export function queueNote(items: readonly InboxItem[], oldestWaitingSince: string | null, now: number = Date.now()) {
  const ready = items.filter((item) => item.state.code === "ready").length;
  const overdue = items.filter((item) => replyDeadline(item, now)?.overdue).length;
  return [oldestWaitingSince ? `oldest ${waitingLabel(oldestWaitingSince, now)}` : null,
    overdue ? `${overdue} ${overdue === 1 ? "reply" : "replies"} overdue` : null,
    ready ? `${ready} ready to decide` : null].filter(Boolean).join(" · ") || null;
}
