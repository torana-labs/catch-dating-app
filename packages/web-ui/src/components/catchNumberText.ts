/** What a money field needs to know of a currency; `fieldCurrency` in @catch/web-data reads it from the catalog. */
export interface CatchCurrency {
  symbol: string;
  decimals: number;
  /** Digits group the Indian way, 1,48,000, and not 148,000. */
  lakhs: boolean;
}

interface NumberShape {
  decimals: number;
  signed: boolean;
  currency?: CatchCurrency;
}

/** The digits before the point in a currency's groups. A number that isn't money stays as it is. */
function grouped(plain: string, currency: CatchCurrency | undefined): string {
  if (!currency) return plain;
  const [whole = "", ...part] = plain.split(".");
  return [whole.replace(currency.lakhs ? /(\d)(?=(\d\d)*\d{3}$)/gu : /(\d)(?=(\d{3})+$)/gu, "$1,"), ...part].join(".");
}

const plain = (text: string) => text.replace(/[,\s]/gu, "");

/** The number in a box's text, or null while there is none. */
export function typedNumber(text: string): number | null {
  const number = Number.parseFloat(plain(text));
  return Number.isNaN(number) ? null : number;
}

/** A number as its box shows it. */
export function groupedNumber(value: number | null, {decimals, currency}: NumberShape): string {
  if (value === null || !Number.isFinite(value)) return "";
  return grouped(Number.isInteger(value) ? value.toFixed(0) : currency ? value.toFixed(decimals) : String(Number(value.toFixed(decimals))), currency);
}

/**
 * Lets a number be typed digit by digit, drops the commas and spaces of a pasted one, and groups money as it goes.
 * Anything else leaves the box as it was. The caret stays at the same digit.
 */
export function typeNumber(before: string, next: string, caret: number, shape: NumberShape): {text: string; caret: number} {
  let text = plain(next);
  let passed = plain(next.slice(0, caret)).length;
  const fits = new RegExp(`^${shape.signed ? "-?" : ""}\\d{0,12}${shape.decimals ? `(\\.\\d{0,${shape.decimals}})?` : ""}$`, "u");
  if (!fits.test(text)) return {text: before, caret: Math.max(0, caret - Math.max(0, next.length - before.length))};
  if (next.length < before.length && text === plain(before) && passed > 0) {
    // Only a comma was deleted, and it would come straight back, so the digit before it goes instead.
    text = text.slice(0, passed - 1) + text.slice(passed);
    passed -= 1;
  }
  const shown = grouped(text, shape.currency);
  let at = 0;
  for (let count = 0; count < passed; at += 1) if (shown[at] !== ",") count += 1;
  return {text: shown, caret: at};
}
