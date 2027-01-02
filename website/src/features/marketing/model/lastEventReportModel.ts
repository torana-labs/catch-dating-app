import {activeMarket} from "@content/markets";
import {formatPricingMoney, hostFeeQuote, type HostFeeQuote} from "@content/pricing";

/**
 * The numbers-only report on /product/reports-and-payouts/ (the
 * lastEventReport custom section): from what the host types about their last
 * event (tickets sold, the ticket price, how many came) and what their
 * current ticketing tool charges, the event's ticket sales, its show-up
 * rate, {brand}'s fee on it (content/pricing.ts's hostFeeQuote, as every
 * pricing page works it out) and the difference. Nothing is sent or stored:
 * every figure is worked out here from the host's inputs and the fee model.
 */

/** The largest number each field takes; more is refused, not clamped, so the host sees why. */
export const lastEventInputLimits = {
  sold: 100_000,
  /** The ticket price, in paise. */
  price: 100_000_000,
  /** The current tool's fee, as a percentage of ticket sales. */
  feePercent: 100,
  /** The current tool's fee on each ticket, in paise. */
  feePerTicket: 1_000_000,
} as const;

/** What the host typed; null is a field they have not filled in. */
export interface LastEventInputs {
  readonly sold: number | null;
  /** The ticket price in paise; 0 is a free event. */
  readonly price: number | null;
  readonly came: number | null;
  /** The current tool's fee as a percentage of ticket sales, up to two decimals; empty when it has none. */
  readonly feePercent: number | null;
  /** The current tool's fee on each ticket sold, in paise; empty when it has none. */
  readonly feePerTicket: number | null;
}

export type LastEventField = keyof LastEventInputs;

/** Why a field cannot be used as typed. */
export type LastEventFieldProblem = "tooLarge" | "cameMoreThanSold";

/** Every figure the report shows, before formatting. */
export interface LastEventFigures {
  readonly sold: number;
  /** In paise, as typed. */
  readonly price: number;
  readonly came: number;
  /** The event's ticket sales: tickets sold × the ticket price, in rupees. */
  readonly sales: number;
  /** A free event: nothing sold for money, so no {brand} fee. */
  readonly free: boolean;
  /** Who came, as a share of tickets sold, in percent; null when no tickets were sold. */
  readonly showUpRate: number | null;
  /** {brand}'s fee on this event's sales alone, after the trial (hostFeeQuote). */
  readonly catchQuote: HostFeeQuote;
  /** What the host says their current tool charged on this event, in whole rupees; null until they enter its fee. */
  readonly currentFee: number | null;
  /** The current tool's fee less {brand}'s: positive when {brand}'s is lower. Null until the current fee is entered. */
  readonly difference: number | null;
}

/** The fields' problems, the figures once the three event numbers are entered and usable, or neither while a field is empty. */
export interface LastEventReport {
  readonly problems: Partial<Record<LastEventField, LastEventFieldProblem>>;
  readonly figures: LastEventFigures | null;
}

/**
 * The current tool's fee on the event, in whole rupees: its percentage of
 * the ticket sales plus its amount on each ticket sold, worked in paise and
 * rounded to the nearest rupee.
 */
export function currentToolFee(sales: number, sold: number, feePercent: number, feePerTicket: number): number {
  const paise = Math.round(sales * feePercent) + sold * feePerTicket;
  return Math.round(paise / 100);
}

/** The report for what the host typed. */
export function lastEventReport(inputs: LastEventInputs): LastEventReport {
  const {sold, price, came, feePercent, feePerTicket} = inputs;
  const most: Record<LastEventField, number> = {...lastEventInputLimits, came: lastEventInputLimits.sold};
  const problems: Partial<Record<LastEventField, LastEventFieldProblem>> = {};
  for (const [field, max] of Object.entries(most) as [LastEventField, number][]) {
    if ((inputs[field] ?? 0) > max) problems[field] = "tooLarge";
  }
  if (sold !== null && came !== null && came > sold) problems.came = "cameMoreThanSold";
  if (Object.keys(problems).length > 0 || sold === null || price === null || came === null) return {problems, figures: null};
  const sales = (sold * price) / 100;
  const catchQuote = hostFeeQuote(sales);
  const currentFee = feePercent === null && feePerTicket === null ? null : currentToolFee(sales, sold, feePercent ?? 0, feePerTicket ?? 0);
  return {
    problems,
    figures: {
      sold, price, came, sales,
      free: price === 0,
      showUpRate: sold > 0 ? (came / sold) * 100 : null,
      catchQuote,
      currentFee,
      difference: currentFee === null ? null : currentFee - catchQuote.fee,
    },
  };
}

const counts = new Intl.NumberFormat(activeMarket.locale, {maximumFractionDigits: 0});

/** A count in the market's digits: "52", "1,00,000". */
export function formatLastEventCount(count: number): string {
  return counts.format(Number.isFinite(count) ? count : 0);
}

/** An amount in whole rupees, as every pricing figure on the site is formatted: "₹20,800", "₹1,20,000". */
export function formatLastEventMoney(amount: number): string {
  return formatPricingMoney(Number.isFinite(amount) ? Math.round(amount) : 0);
}

/** A show-up rate as a whole percentage, rounded down so 51 of 52 never reads as everyone: "88%", "98%". */
export function formatShowUpRate(rate: number): string {
  return `${Math.floor(Number.isFinite(rate) ? Math.max(0, Math.min(100, rate)) : 0)}%`;
}
