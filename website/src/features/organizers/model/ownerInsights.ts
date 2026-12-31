import {ownerViewCopy} from "../../../content/ownerView";
import type {OwnerViewData} from "./ownerViewTypes";

const copy = ownerViewCopy.insights;

/** Two weeks against the two before fit in the 30 days the page already reads. */
const half = 14;
/** Fewer visits than this in either half swing too much to call a change. */
const visitsWorthComparing = 20;
/** Fewer clicks than this say nothing about where people come from. */
const clicksWorthNaming = 10;

export interface OwnerInsightLines {
  trend: {title: string; body: string} | null;
  /** The largest source and the most clicked link, in a sentence each. */
  summary: string | null;
  clickRate: string | null;
}

/** What the last 30 days add up to, in words, each line only when the numbers can carry it. */
export function ownerInsightLines({insights, links}: Pick<OwnerViewData, "insights" | "links">): OwnerInsightLines {
  const {totals} = insights;
  const enough = totals.linkClicks >= clicksWorthNaming;
  // Both lists come largest first. "Most" needs more than half.
  const source = insights.sources[0];
  const named = enough && source && source.clicks * 2 > totals.linkClicks ? copy.topSource[source.source] : null;
  const top = enough ? insights.links[0] : undefined;
  // A link the owner has since removed has no name to say.
  const link = top && links.find((item) => item.id === top.linkId);
  return {
    trend: trendOf(insights),
    summary: [named, link && top ? copy.topLink(link.label, top.clicks) : null].filter(Boolean).join(" ") || null,
    clickRate: enough && totals.visits > 0 ? copy.perHundredVisits(Math.round((totals.linkClicks / totals.visits) * 100)) : null,
  };
}

/**
 * Visits in the last 14 counted days against the 14 before. It ends on the
 * last day the nightly roll-up reached, so a late roll-up is not read as a
 * fall, and waits until the page was already being visited when the earlier
 * half began, so a new page is not read as a rise.
 */
function trendOf({days, updatedThrough}: OwnerViewData["insights"]): OwnerInsightLines["trend"] {
  const end = days.findIndex((day) => day.date === updatedThrough) + 1;
  if (end < 2 * half) return null;
  const visits = (from: number, to: number) => days.slice(from, to).reduce((sum, day) => sum + day.visits, 0);
  const start = end - 2 * half;
  const before = visits(start, start + half);
  const recent = visits(start + half, end);
  if (Math.min(before, recent) < visitsWorthComparing || visits(0, start + 3) === 0) return null;
  const percent = Math.round(((recent - before) / before) * 100);
  return {title: copy.trendTitle(percent), body: copy.trendBody(recent, before)};
}
