import {fieldCurrency} from "@catch/web-data/money";
import {activeMarket} from "./index";

export {fieldCurrency, formatMinorAmount} from "@catch/web-data/money";

/** The active market's money, for a field that takes an amount to its smallest coin. */
export const marketCurrency = fieldCurrency(activeMarket.currencyCode);
/** The same money in whole rupees, for sums that leave paise out: the field counts rupees. */
export const wholeMarketCurrency = {...marketCurrency, decimals: 0};
