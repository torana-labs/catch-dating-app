import type {CountryCode} from "libphonenumber-js/core";

/** An ISO 3166-1 alpha-2 country code, such as "IN". */
export type CatchPhoneCountryCode = CountryCode;

/** Why a number was refused, so the field can say what is wrong. */
export type CatchPhoneProblem = "empty" | "tooShort" | "tooLong" | "notMobile";

export type CatchPhoneCheck =
  | {readonly status: "valid"; readonly e164: string; readonly countryCode: CatchPhoneCountryCode}
  | {readonly status: "invalid"; readonly problem: CatchPhoneProblem; readonly countryCode: CatchPhoneCountryCode};

export interface CatchPhoneCountry {
  readonly countryCode: CatchPhoneCountryCode;
  /** The country's name in the given locale. */
  readonly name: string;
  /** Its dialling code with the plus, such as "+91". */
  readonly dialCode: string;
}

/** What the full check answers. @internal */
export interface CatchPhoneChecks {
  check(input: string, countryCode: CatchPhoneCountryCode): CatchPhoneCheck;
  countryOf(input: string): CatchPhoneCountryCode | null;
  display(e164: string): string;
}

/** "00" is how most of the world dials out; treat it as the plus. @internal */
export function catchPhoneInternational(typed: string): string {
  const trimmed = typed.trim();
  return trimmed.startsWith("00") ? `+${trimmed.slice(2)}` : trimmed;
}
