// The mobile number check every website and Admin form uses (issue #2144). The
// full check needs each country's numbering metadata (./catchPhoneLibrary.ts),
// which loads when a phone field is touched, so a page with an untouched
// phone field, or none, never downloads it. The functions here stay
// synchronous: they use the full check once it is in, and the plain rules
// below in the moment before, or if it cannot load.
import type {CountryCode} from "libphonenumber-js/core";
import {catchPhoneDialCodes, catchPhoneMainCountry} from "./catchPhoneDialCodes";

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

/** Countries whose mobile numbers start with a zero of their own; elsewhere it is a trunk prefix to drop. */
const zeroStartsNumber: ReadonlySet<CatchPhoneCountryCode> = new Set(["BJ", "CG", "CI", "GA"]);

/** The digits after the dialling code, however an Indian number is typed: 98765..., 098765... or 9198765.... */
function nationalDigits(digits: string, country: CatchPhoneCountryCode, dialCode: string, isInternational: boolean): string {
  const national = isInternational || (country === "IN" && /^0*91[6-9]\d{9}$/u.test(digits)) ? digits.replace(/^0+/u, "").slice(dialCode.length) : digits;
  return zeroStartsNumber.has(country) ? national : national.replace(/^0+/u, "");
}

/**
 * Before the full check is in: an Indian number needs its 10 digits starting
 * 6 to 9, and any other country's a possible length (E.164 allows up to 15
 * digits). It takes every number the full check takes, and some it would
 * refuse; the server runs the full check on every number either way.
 */
const plainChecks: CatchPhoneChecks = {
  check(input, countryCode) {
    const typed = catchPhoneInternational(input);
    const digits = typed.replace(/\D/gu, "");
    if (!digits) return {status: "invalid", problem: "empty", countryCode};
    const country = typed.startsWith("+") ? plainChecks.countryOf(typed) ?? countryCode : countryCode;
    const dialCode = catchPhoneDialCodes.get(country) ?? "";
    const national = nationalDigits(digits, country, dialCode, typed.startsWith("+"));
    const [shortest, longest] = country === "IN" ? [10, 10] : [4, 15 - dialCode.length];
    if (national.length < shortest) return {status: "invalid", problem: "tooShort", countryCode: country};
    if (national.length > longest) return {status: "invalid", problem: "tooLong", countryCode: country};
    if (country === "IN" && !/^[6-9]/u.test(national)) return {status: "invalid", problem: "notMobile", countryCode: country};
    return {status: "valid", e164: `+${dialCode}${national}`, countryCode: country};
  },
  countryOf(input) {
    const typed = catchPhoneInternational(input);
    return typed.startsWith("+") ? catchPhoneMainCountry(typed.replace(/\D/gu, "")) : null;
  },
  display: (e164) => e164.replace(/^\+91(\d{5})(\d{5})$/u, "+91 $1 $2"),
};

let checks = plainChecks;
let loading: Promise<void> | null = null;
const listeners = new Set<() => void>();

/** Whether the full check is in. */
export const catchPhoneReady = () => checks !== plainChecks;

/** Tells a phone field when the full check arrives; returns the way to stop. */
export function onCatchPhoneReady(listener: () => void): () => void {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

/** Called by ./catchPhoneLibrary.ts. @internal */
export function installCatchPhoneChecks(full: CatchPhoneChecks): void {
  checks = full;
  listeners.forEach((listener) => listener());
}

/** Loads the full check, once. A failed load keeps the plain rules and is tried again at the next touch. */
export function loadCatchPhone(): Promise<void> {
  if (catchPhoneReady()) return Promise.resolve();
  loading ??= import("./catchPhoneLibrary").then((library) => library.installCatchPhoneLibrary(), () => {loading = null;});
  return loading;
}

/**
 * Check a typed number. A number with a plus (or 00) carries its own country;
 * one without is read in `countryCode`, with the trunk zero people often type
 * dropped. Spaces, dashes, dots and brackets are ignored.
 */
export function catchPhoneCheck(input: string, countryCode: CatchPhoneCountryCode): CatchPhoneCheck {
  return checks.check(input, countryCode);
}

/** The number as E.164 ("+919876543210"), or null when it is not a valid mobile number. */
export function catchPhoneE164(input: string, countryCode: CatchPhoneCountryCode): string | null {
  const check = catchPhoneCheck(input, countryCode);
  return check.status === "valid" ? check.e164 : null;
}

/**
 * The country a pasted number names, when it starts with a plus (or 00) and
 * its dialling code is known; the field switches to it.
 */
export function catchPhoneCountryOf(input: string): CatchPhoneCountryCode | null {
  return checks.countryOf(input);
}

/** A stored E.164 number written for reading, such as "+91 98765 43210". */
export function catchPhoneDisplay(e164: string): string {
  return checks.display(e164);
}

/** Its dialling code with the plus, such as "+91". */
export function catchPhoneDialCode(countryCode: CatchPhoneCountryCode): string {
  return `+${catchPhoneDialCodes.get(countryCode) ?? ""}`;
}

/** Every country the check knows, named in `locale` and sorted by name. */
export function catchPhoneCountries(locale = "en-IN"): CatchPhoneCountry[] {
  const names = new Intl.DisplayNames([locale], {type: "region", fallback: "code"});
  const collator = new Intl.Collator(locale);
  return [...catchPhoneDialCodes.keys()]
    .map((countryCode) => ({countryCode, name: names.of(countryCode) ?? countryCode, dialCode: catchPhoneDialCode(countryCode)}))
    .sort((left, right) => collator.compare(left.name, right.name));
}
