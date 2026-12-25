import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchKickerText} from "./CatchKickerText";
afterEach(cleanup);
describe("CatchKickerText", () => {
  it("uppercases Unicode text without dropping the supplied content", () => {
    render(<CatchKickerText label="München · 5 km" />);
    expect(screen.getByText("MÜNCHEN · 5 KM")).toBeDefined();
  });
  it("keeps the default single line and md recipe", () => {
    render(<CatchKickerText label="Tonight" />);
    const element = screen.getByText("TONIGHT");
    expect(element.getAttribute("data-variant")).toBe("md");
    expect(element.hasAttribute("data-clamped")).toBe(true);
    expect(element.style.getPropertyValue("--catch-kicker-lines")).toBe("1");
  });
  it("accepts existing variants, explicit lines and native alignment", () => {
    render(<CatchKickerText label="Field section" variant="fieldSection" maxLines={2} textAlign="end" />);
    const element = screen.getByText("FIELD SECTION");
    expect(element.getAttribute("data-variant")).toBe("fieldSection");
    expect(element.style.getPropertyValue("--catch-kicker-lines")).toBe("2");
    expect(element.style.textAlign).toBe("end");
  });
  it("leaves null maxLines uncapped and preserves the complete label", () => {
    render(<CatchKickerText label="A long section label that is allowed to wrap" maxLines={null} />);
    expect(screen.getByText("A LONG SECTION LABEL THAT IS ALLOWED TO WRAP").hasAttribute("data-clamped")).toBe(false);
  });
  for (const maxLines of [0, -1, 1.5, Number.POSITIVE_INFINITY]) {
    it(`rejects invalid native line count ${maxLines}`, () => {
      expect(() => CatchKickerText({label: "Example", maxLines})).toThrow("positive integer or null");
    });
  }
  it("resolves named theme colours without accepting raw CSS", () => {
    render(<CatchKickerText label="Warning" color="danger" />);
    expect(screen.getByText("WARNING").style.color).toBe("var(--catch-theme-danger)");
    expect(() => CatchKickerText({label: "Bad", color: "#f00" as never})).toThrow("theme role");
  });
});
