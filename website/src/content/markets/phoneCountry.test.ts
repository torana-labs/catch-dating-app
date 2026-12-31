import {describe, expect, it} from "vitest";
import {catchPhoneCountries} from "@catch/web-ui/phone";
import {activeMarket, activePhoneCountry} from "./index";

describe("activePhoneCountry", () => {
  it("is the site's country, and one the mobile number check knows", () => {
    expect(activePhoneCountry).toBe(activeMarket.countryCode);
    expect(catchPhoneCountries("en").map(({countryCode}) => countryCode)).toContain(activePhoneCountry);
  });
});
