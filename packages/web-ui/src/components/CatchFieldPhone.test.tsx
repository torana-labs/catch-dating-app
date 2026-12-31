import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {useState} from "react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";

const copy = {
  country: "Country code", search: "Search countries", noMatches: "No country matches", close: "Close",
  problems: {tooShort: "Too short for {country}", tooLong: "Too long for {country}", notMobile: "Not a mobile number in {country}"},
};

afterEach(cleanup);
beforeEach(() => vi.resetModules());

/** A phone field on a page whose number check has not loaded, as every page opens. */
async function untouchedField(initial = "") {
  const {CatchField} = await import("./CatchField");
  const phone = await import("../phone");
  function Field() {
    const [value, setValue] = useState(initial);
    return <CatchField copy={copy} countryCode="IN" onChanged={setValue} recipe="phone" title="Phone" value={value} />;
  }
  render(<Field />);
  // The lane is its own chunk; its box takes the place of the inert one.
  await screen.findByRole("button", {name: /^Country code: /});
  return phone;
}

describe("a phone field before its number check has loaded", () => {
  it("draws its dialling code and country without the check, and loads it when the field is focused", async () => {
    const phone = await untouchedField();
    expect(screen.getByRole("button").getAttribute("aria-label")).toBe("Country code: India +91");
    expect(phone.catchPhoneReady()).toBe(false);
    fireEvent.focus(screen.getByRole("textbox"));
    await waitFor(() => expect(phone.catchPhoneReady()).toBe(true));
  });

  it("loads it for a number that is already there, and moves to its country", async () => {
    // +1 is the United States' until the check reads the area code: 604 is Vancouver.
    const phone = await untouchedField("+1 604 555 0123");
    await waitFor(() => expect(phone.catchPhoneReady()).toBe(true));
    await screen.findByRole("button", {name: "Country code: Canada +1"});
  });

  it("corrects what it said about a number left before the check arrived", async () => {
    const phone = await untouchedField();
    const box = screen.getByRole("textbox");
    // A landline, which only the full check can tell from a mobile number.
    fireEvent.change(box, {target: {value: "+61 2 9374 4000"}});
    fireEvent.blur(box);
    await phone.loadCatchPhone();
    await screen.findByText("Not a mobile number in Australia");
  });
});
