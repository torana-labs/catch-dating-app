import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchConsentBanner} from "./CatchConsentBanner";

afterEach(cleanup);

const props = {
  details: "Essential cookies keep the site working.",
  detailsLabel: "Details",
  label: "Cookie choices",
  summary: "Choose which cookies the site can use.",
};

describe("CatchConsentBanner", () => {
  it("shows the summary, keeps the statement in the page and reports a choice", () => {
    const essential = vi.fn();
    render(<CatchConsentBanner {...props} choices={[{label: "Essential only", onPressed: essential}, {label: "Allow analytics", onPressed: vi.fn()}]} />);
    expect(screen.getByRole("complementary", {name: "Cookie choices"})).toBeTruthy();
    expect(screen.getByText("Essential cookies keep the site working.")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Essential only"}));
    expect(essential).toHaveBeenCalledTimes(1);
  });

  it("marks the page while open so phones can pad it, and clears the mark on close", () => {
    const {unmount} = render(<CatchConsentBanner {...props} choices={[]} />);
    expect(document.documentElement.hasAttribute("data-catch-consent-open")).toBe(true);
    unmount();
    expect(document.documentElement.hasAttribute("data-catch-consent-open")).toBe(false);
    expect(document.documentElement.style.getPropertyValue("--catch-consent-banner-height")).toBe("");
  });

  it("takes focus when asked", () => {
    render(<CatchConsentBanner {...props} choices={[]} takeFocus />);
    expect(document.activeElement).toBe(screen.getByRole("complementary", {name: "Cookie choices"}));
  });
});
