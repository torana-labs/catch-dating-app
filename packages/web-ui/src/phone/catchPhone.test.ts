// @vitest-environment node
import {type CountryCode, getCountries, getCountryCallingCode} from "libphonenumber-js/core";
import mobileMetadata from "libphonenumber-js/mobile/metadata";
import {describe, expect, it, vi} from "vitest";
import {catchPhoneDialCodes, catchPhoneMainCountry} from "./catchPhoneDialCodes";
import {
  catchPhoneCheck,
  catchPhoneCountries,
  catchPhoneCountryOf,
  catchPhoneDialCode,
  catchPhoneDisplay,
  catchPhoneE164,
} from "./catchPhone";

describe("catchPhoneCheck", () => {
  it("accepts an Indian mobile number however it is typed", () => {
    for (const typed of ["98765 43210", "098765-43210", "(987) 654 3210", "+91 98765 43210", "0091 9876543210"]) {
      expect(catchPhoneE164(typed, "IN"), typed).toBe("+919876543210");
    }
  });

  it("refuses the eight-digit number the old shape check let through", () => {
    // The old check turned 12345678 into +9112345678 and accepted it.
    expect(catchPhoneCheck("12345678", "IN")).toEqual({status: "invalid", problem: "tooShort", countryCode: "IN"});
  });

  it("says what is wrong: empty, too short, too long, or not a mobile number", () => {
    expect(catchPhoneCheck("  ", "IN")).toMatchObject({problem: "empty"});
    expect(catchPhoneCheck("98765", "IN")).toMatchObject({problem: "tooShort"});
    expect(catchPhoneCheck("98765432101234", "IN")).toMatchObject({problem: "tooLong"});
    // Ten digits, but an Indian mobile number starts with 6 to 9.
    expect(catchPhoneCheck("1234567890", "IN")).toMatchObject({problem: "notMobile"});
  });

  it("reads a number with a plus in its own country, whatever the default", () => {
    expect(catchPhoneCheck("+61 412 345 678", "IN")).toEqual({status: "valid", e164: "+61412345678", countryCode: "AU"});
    expect(catchPhoneCheck("0412 345 678", "AU")).toEqual({status: "valid", e164: "+61412345678", countryCode: "AU"});
  });

  it("refuses a landline, since WhatsApp needs a mobile number", () => {
    // A Sydney landline: valid as a number, not as a mobile one.
    expect(catchPhoneCheck("02 9374 4000", "AU")).toMatchObject({status: "invalid", problem: "notMobile"});
  });
});

describe("catchPhone helpers", () => {
  it("finds the country a pasted number names", () => {
    expect(catchPhoneCountryOf("+977 980-1234567")).toBe("NP");
    expect(catchPhoneCountryOf("0061 412 345 678")).toBe("AU");
    expect(catchPhoneCountryOf("98765 43210")).toBeNull();
  });

  it("writes a stored number for reading and names dialling codes", () => {
    expect(catchPhoneDisplay("+919876543210")).toBe("+91 98765 43210");
    expect(catchPhoneDialCode("IN")).toBe("+91");
  });

  it("lists every country by name with its dialling code", () => {
    const countries = catchPhoneCountries("en-IN");
    expect(countries.length).toBeGreaterThan(200);
    expect(countries.find((country) => country.countryCode === "IN")).toEqual({countryCode: "IN", name: "India", dialCode: "+91"});
    const names = countries.map((country) => country.name);
    expect(names).toEqual([...names].sort((left, right) => left.localeCompare(right, "en-IN")));
  });
});

describe("catchPhone before its country data has loaded", () => {
  const untouched = async () => {
    vi.resetModules();
    const phone = await import("./catchPhone");
    expect(phone.catchPhoneReady()).toBe(false);
    return phone;
  };

  it("knows the library's countries and dialling codes without it", () => {
    const written = Object.fromEntries(catchPhoneDialCodes);
    expect(written).toEqual(Object.fromEntries(getCountries(mobileMetadata).map((code) => [code, getCountryCallingCode(code, mobileMetadata)])));
    for (const [dialCode, countries] of Object.entries(mobileMetadata.country_calling_codes as Record<string, CountryCode[]>)) {
      expect(catchPhoneMainCountry(dialCode), dialCode).toBe(countries[0]);
    }
  });

  it("reads Indian numbers as the full check does", async () => {
    const phone = await untouched();
    for (const typed of ["98765 43210", "098765-43210", "(987) 654 3210", "+91 98765 43210", "0091 9876543210", "919876543210",
      "12345678", "  ", "98765", "98765432101234", "1234567890"]) {
      expect(phone.catchPhoneCheck(typed, "IN"), typed).toEqual(catchPhoneCheck(typed, "IN"));
    }
    expect(phone.catchPhoneDisplay("+919876543210")).toBe("+91 98765 43210");
  });

  it("never refuses a mobile number the full check takes", async () => {
    const phone = await untouched();
    const {default: examples} = await import("libphonenumber-js/mobile/examples");
    for (const [code, national] of Object.entries(examples) as [CountryCode, string][]) {
      const international = `+${catchPhoneDialCodes.get(code)}${national}`;
      const full = catchPhoneCheck(international, "IN");
      if (full.status !== "valid") continue;
      expect(phone.catchPhoneCheck(international, "IN"), code).toMatchObject({status: "valid", e164: full.e164});
      expect(phone.catchPhoneCheck(national, code), code).toMatchObject({status: "valid", e164: full.e164});
    }
  });

  it("uses the full check once loaded, tells whoever waits, and loads it once", async () => {
    const phone = await untouched();
    const told = vi.fn();
    const stop = phone.onCatchPhoneReady(told);
    // A landline: only the full check knows.
    expect(phone.catchPhoneE164("+61 2 9374 4000", "IN")).not.toBeNull();
    await Promise.all([phone.loadCatchPhone(), phone.loadCatchPhone()]);
    expect(told).toHaveBeenCalledTimes(1);
    expect(phone.catchPhoneE164("+61 2 9374 4000", "IN")).toBeNull();
    stop();
  });
});
