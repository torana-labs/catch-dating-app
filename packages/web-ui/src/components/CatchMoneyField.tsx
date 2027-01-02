"use client";

import {CatchNumberField} from "./CatchNumberField";
import type {CatchCurrency} from "./catchNumberText";
import type {CatchTypedFieldProps} from "./catchTypedField";

export interface CatchMoneyFieldProps extends CatchTypedFieldProps {
  currency: CatchCurrency;
  /** In the currency's smallest coin: ₹499 is 49900. Null is an empty box, which is not the same as free. */
  amount: number | null;
  /** Hears the amount in the smallest coin. Null locks the field. */
  onChanged: ((amount: number | null) => void) | null;
  hint?: string;
}

/**
 * Flutter's CatchMoneyField on the web: an amount a person types, after its currency's sign and with its digits grouped
 * as it is typed: "₹1,48,000". Amounts count the smallest coin both ways, so none is ever rounded.
 */
export function CatchMoneyField({currency, amount, onChanged, ...field}: CatchMoneyFieldProps) {
  const coins = 10 ** currency.decimals;
  return <CatchNumberField {...field} currency={currency} decimals={currency.decimals}
    onChanged={onChanged && ((typed) => onChanged(typed === null ? null : Math.round(typed * coins)))}
    value={amount === null ? null : amount / coins} />;
}
