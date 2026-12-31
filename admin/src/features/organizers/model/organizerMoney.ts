import {formatHomeAmount} from "../../../shared/config/money";

/**
 * A commission cap or other billing amount in whole units of the home
 * currency, from the market catalog: "₹10,000".
 */
export function formatBillingAmount(minor: number): string {
  return formatHomeAmount(minor, {whole: true});
}
