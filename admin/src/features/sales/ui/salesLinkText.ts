import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {SalesLinkNotice, SalesLinkOpens} from "../api/salesIntelligenceTypes";

const noLink: Record<SalesLinkNotice, string> = {
  untracked_link_in_text: "None. The words already link to our site, so opens can't be recorded.",
  too_long: "None. The message is too long to add one.",
};

/** Whether a message carries a tracked link, or why not. Undefined from a server that doesn't say yet. */
export function salesLinkText(link: string | null | undefined, notice: SalesLinkNotice | null | undefined): string | undefined {
  if (link === undefined) return undefined;
  if (link) return "At the end of the message. Opens are recorded once it's approved.";
  return notice ? noLink[notice] : "None. Opens aren't recorded for this message.";
}

const times = (count: number, one: string, many: string) => count === 0 ? null : `${count} ${count === 1 ? one : many}`;

/**
 * What was recorded for a message's link. It says that someone opened the link we sent, never that the host did,
 * and keeps automatic checks apart so none reads as a person.
 */
export function salesLinkOpensText(opens: SalesLinkOpens): string {
  const last = opens.lastPersonAt ? `, last on ${shortDateLabel(opens.lastPersonAt)}` : "";
  const parts = [
    opens.person === 0 ? null : `Someone likely opened it ${opens.person === 1 ? "once" : `${opens.person} times`}${last}`,
    times(opens.unclear, "open that may be an automatic check", "opens that may be automatic checks"),
    times(opens.beforeSent, "open before it was marked sent", "opens before it was marked sent"),
    times(opens.automatic, "likely automatic check", "likely automatic checks"),
  ].filter((part) => part !== null);
  if (!parts.length) return "No opens recorded";
  if (opens.person === 0) parts.unshift("No likely person yet");
  return `${parts.join(" · ")}${opens.capped ? ". Later opens weren't recorded." : ""}`;
}
