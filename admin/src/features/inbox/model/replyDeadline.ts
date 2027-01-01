import {weekdayDayMonthTime} from "@catch/web-data/dates";

const HOUR = 60 * 60 * 1000;

export interface ReplyDeadline {
  at: number;
  /** India time: "Mon, 26 Oct, 6:00 pm". */
  text: string;
  overdue: boolean;
  /** Under two hours left. */
  soon: boolean;
}

/** When staff owe this lead its first reply, or null when nobody waits for one. The server works the time out. */
export function replyDeadline(item: {replyDueAt?: string | null}, now: number = Date.now()): ReplyDeadline | null {
  if (!item.replyDueAt) return null;
  const at = Date.parse(item.replyDueAt);
  const overdue = now > at;
  const when = weekdayDayMonthTime(at, "Asia/Kolkata");
  return {at, overdue, soon: !overdue && at - now < 2 * HOUR, text: when};
}
