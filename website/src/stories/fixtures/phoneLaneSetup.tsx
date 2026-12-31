import {CatchField} from "@catch/web-ui";
import {activePhoneCountry} from "@content/markets";
import {phoneFieldCopy} from "@content/phoneField";
import {installCatchPhoneLibrary} from "@catch/web-ui/phone-library";
import {cleanup, render, screen} from "@testing-library/react";
import {beforeAll} from "vitest";

/*
 * The phone field's lane loads on first use and its number check when the field
 * is touched, so a test would otherwise meet an inert box and the plain rules.
 * Each test file loads both once here; web-ui's own tests cover the wait.
 */
installCatchPhoneLibrary();
beforeAll(async () => {
  // Server-side tests run without a DOM and render no fields.
  if (typeof document === "undefined") return;
  render(<CatchField copy={phoneFieldCopy} countryCode={activePhoneCountry} recipe="phone" title={phoneFieldCopy.country} />);
  await screen.findByRole("button", {name: new RegExp(phoneFieldCopy.country, "u")});
  cleanup();
});
