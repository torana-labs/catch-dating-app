// One check for every mobile number the website and Admin take (issue #2144).
// libphonenumber-js's mobile metadata knows each country's mobile numbers, so a
// number is valid only when it is a mobile number in its country: in India, 10
// digits starting with 6 to 9. Functions run the same check on the server
// (functions/src/platform/contact/mobileNumber.ts). WhatsApp offers no lookup that confirms a number
// is on WhatsApp, so the check stops at format and mobile type.
//
// Its country metadata is about 100 KB, so pages reach it through
// ./catchPhone.ts, which loads this file when a phone field is touched. An
// entry that wants it from the start calls installCatchPhoneLibrary.
import {
  Metadata,
  parsePhoneNumberFromString as coreParse,
  type CountryCode,
} from "libphonenumber-js/core";
import mobileMetadata from "libphonenumber-js/mobile/metadata";
import {
  catchPhoneInternational as international,
  installCatchPhoneChecks,
  type CatchPhoneCheck,
  type CatchPhoneCountryCode,
  type CatchPhoneProblem,
} from "./catchPhone";

const parse = (text: string, defaultCountry?: CountryCode) => coreParse(text, {defaultCountry}, mobileMetadata);

/** How many national digits a mobile number has in a country (India: 10). */
function mobileLengths(countryCode: CountryCode): readonly number[] {
  const metadata = new Metadata(mobileMetadata);
  metadata.selectNumberingPlan(countryCode);
  // The typings leave out the numbering plan's per-type lookup, which the
  // runtime has; the plan's general lengths are the fallback.
  const plan = metadata.numberingPlan as unknown as {
    possibleLengths(): number[];
    type(name: "MOBILE"): {possibleLengths(): number[]} | undefined;
  } | undefined;
  return plan?.type("MOBILE")?.possibleLengths() ?? plan?.possibleLengths() ?? [];
}

/**
 * Check a typed number. A number with a plus (or 00) carries its own country;
 * one without is read in `countryCode`, with the trunk zero people often type
 * dropped. Spaces, dashes, dots and brackets are ignored.
 */
function check(input: string, countryCode: CatchPhoneCountryCode): CatchPhoneCheck {
  const typed = international(input);
  if (!/\d/u.test(typed)) return {status: "invalid", problem: "empty", countryCode};
  const parsed = parse(typed, countryCode);
  const country = parsed?.country ?? countryCode;
  if (parsed?.isValid()) return {status: "valid", e164: parsed.number, countryCode: country};
  // Too short and too long are measured against the country's mobile numbers,
  // not every number it has: eight digits is a valid length for India, but
  // never for an Indian mobile number.
  const lengths = mobileLengths(country);
  const digits = parsed ? parsed.nationalNumber.length : typed.replace(/\D/gu, "").length;
  const problem: CatchPhoneProblem = lengths.length === 0 ? "notMobile" :
    digits < Math.min(...lengths) ? "tooShort" : digits > Math.max(...lengths) ? "tooLong" : "notMobile";
  return {status: "invalid", problem, countryCode: country};
}

/**
 * The country a pasted number names, when it starts with a plus (or 00) and
 * its dialling code is known; the field switches to it.
 */
function countryOf(input: string): CatchPhoneCountryCode | null {
  const typed = international(input);
  if (!typed.startsWith("+")) return null;
  return parse(typed)?.country ?? null;
}

/** A stored E.164 number written for reading, such as "+91 98765 43210". */
function display(e164: string): string {
  return parse(e164)?.formatInternational() ?? e164;
}

/** Puts the full check behind every @catch/web-ui/phone function, now rather than when a phone field is touched. */
export function installCatchPhoneLibrary(): void {
  installCatchPhoneChecks({check, countryOf, display});
}
