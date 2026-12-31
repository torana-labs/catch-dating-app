import type {InboxItem, InboxPage} from "../api/inboxRepository";

/** WhatsApp with the message typed in and ready to read over. Nothing sends until the person presses send there. */
export function whatsappUrl(phone: string, message: string): string {
  return `https://wa.me/${phone.replace(/\D/gu, "")}?text=${encodeURIComponent(message)}`;
}

/** Working time as people say it: "20 min", "2 hr 10 min", "14 hr". */
export function workingTimeLabel(minutes: number): string {
  const hours = Math.floor(minutes / 60);
  const rest = minutes % 60;
  return hours === 0 ? `${rest} min` : rest && hours < 10 ? `${hours} hr ${rest} min` : `${hours} hr`;
}

/** The week's usual first reply in working time, or null when nobody was answered or the server doesn't say. */
export function usualReplyLabel(replies: InboxPage["replies"] | null): string | null {
  return replies && replies.weekMedianMinutes !== null ?
    `usual reply ${workingTimeLabel(replies.weekMedianMinutes)} this week` : null;
}

/** Who has an item: "You", their name, "A teammate" when the team list has no name, or null for nobody. */
export function assigneeLabel(item: Pick<InboxItem, "assigneeUid" | "assigneeName">, uid: string | null): string | null {
  return !item.assigneeUid ? null : item.assigneeUid === uid ? "You" : item.assigneeName ?? "A teammate";
}

const istOffset = "+05:30";

/** A picked day as a moment: 10 in the morning in India, or 6 in the evening for today. */
export function followUpMoment(day: string, now: number = Date.now()): string | null {
  if (!/^\d{4}-\d{2}-\d{2}$/u.test(day)) return null;
  const morning = Date.parse(`${day}T10:00:00${istOffset}`);
  if (Number.isNaN(morning)) return null;
  const at = morning > now ? morning : Date.parse(`${day}T18:00:00${istOffset}`);
  return at > now ? new Date(at).toISOString() : null;
}

/** "Thu, 5 Nov" in India. */
export function followUpDay(at: string): string {
  return new Intl.DateTimeFormat("en-IN", {weekday: "short", day: "numeric", month: "short", timeZone: "Asia/Kolkata"}).format(new Date(at));
}
