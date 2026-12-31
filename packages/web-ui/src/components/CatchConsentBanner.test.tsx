import {StrictMode} from "react";
import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchConsentBanner, type CatchConsentBannerProps} from "./CatchConsentBanner";

afterEach(cleanup);

function props(overrides: Partial<CatchConsentBannerProps> = {}): CatchConsentBannerProps {
  return {
    allow: {label: "Allow all", onPressed: vi.fn()},
    customize: {
      label: "Customize",
      title: "Choose cookies",
      essential: "Essential cookies are always on.",
      categories: [
        {id: "analytics", label: "Analytics", description: "Pages and clicks."},
        {id: "marketing", label: "Marketing", description: "Ads. Includes analytics.", includes: "analytics"},
      ],
      selected: [],
      saveLabel: "Save choices",
      backLabel: "Back",
      onSave: vi.fn(),
    },
    details: "Essential cookies keep the site working.",
    detailsLabel: "Details",
    label: "Cookie choices",
    reject: {label: "Reject", onPressed: vi.fn()},
    summary: "Allow cookies so we can measure the site.",
    ...overrides,
  };
}

describe("CatchConsentBanner", () => {
  it("shows the summary, keeps the statement in the page and offers Allow, Reject and Customize on the first layer", () => {
    const shown = props();
    render(<CatchConsentBanner {...shown} />);
    expect(screen.getByRole("complementary", {name: "Cookie choices"})).toBeTruthy();
    expect(screen.getByText("Essential cookies keep the site working.")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Reject"}));
    expect(shown.reject.onPressed).toHaveBeenCalledTimes(1);
    fireEvent.click(screen.getByRole("button", {name: "Allow all"}));
    expect(shown.allow.onPressed).toHaveBeenCalledTimes(1);
    expect(screen.getByRole("button", {name: "Customize"})).toBeTruthy();
  });

  it("draws Allow filled and Reject outlined at the same size, as buttons", () => {
    render(<CatchConsentBanner {...props()} />);
    const allow = screen.getByRole("button", {name: "Allow all"});
    const reject = screen.getByRole("button", {name: "Reject"});
    expect(allow.getAttribute("data-variant")).toBe("primary");
    expect(reject.getAttribute("data-variant")).toBe("secondary");
    expect(reject.getAttribute("data-size")).toBe(allow.getAttribute("data-size"));
    expect(reject.tagName).toBe("BUTTON");
  });

  it("opens Customize with nothing ticked and saves only what was ticked", () => {
    const shown = props();
    render(<CatchConsentBanner {...shown} />);
    fireEvent.click(screen.getByRole("button", {name: "Customize"}));
    const analytics = screen.getByRole("checkbox", {name: /Analytics/u}) as HTMLInputElement;
    const marketing = screen.getByRole("checkbox", {name: /Marketing/u}) as HTMLInputElement;
    expect(analytics.checked).toBe(false);
    expect(marketing.checked).toBe(false);
    fireEvent.click(analytics);
    fireEvent.click(screen.getByRole("button", {name: "Save choices"}));
    expect(shown.customize.onSave).toHaveBeenCalledWith(["analytics"]);
  });

  it("ticks and locks what a ticked category includes, and puts it back as it was when that one is cleared", () => {
    render(<CatchConsentBanner {...props()} />);
    fireEvent.click(screen.getByRole("button", {name: "Customize"}));
    const analytics = () => screen.getByRole("checkbox", {name: /Analytics/u}) as HTMLInputElement;
    const marketing = screen.getByRole("checkbox", {name: /Marketing/u});
    // Analytics unticked before: ticking marketing ticks and locks it, clearing marketing unticks it again.
    fireEvent.click(marketing);
    expect(analytics().checked).toBe(true);
    expect(analytics().disabled).toBe(true);
    fireEvent.click(marketing);
    expect(analytics().checked).toBe(false);
    expect(analytics().disabled).toBe(false);
    // Analytics ticked before: it stays ticked once marketing is cleared.
    fireEvent.click(analytics());
    fireEvent.click(marketing);
    fireEvent.click(marketing);
    expect(analytics().checked).toBe(true);
    expect(analytics().disabled).toBe(false);
  });

  it("puts analytics back under StrictMode, which runs state updaters twice", () => {
    render(<StrictMode><CatchConsentBanner {...props()} /></StrictMode>);
    fireEvent.click(screen.getByRole("button", {name: "Customize"}));
    const analytics = () => screen.getByRole("checkbox", {name: /Analytics/u}) as HTMLInputElement;
    const marketing = screen.getByRole("checkbox", {name: /Marketing/u});
    fireEvent.click(marketing);
    expect(analytics().checked).toBe(true);
    fireEvent.click(marketing);
    expect(analytics().checked).toBe(false);
    fireEvent.click(analytics());
    fireEvent.click(marketing);
    fireEvent.click(marketing);
    expect(analytics().checked).toBe(true);
  });

  it("marks a locked category so its words stay readable, while the box reads as ticked and unavailable", () => {
    render(<CatchConsentBanner {...props()} />);
    fireEvent.click(screen.getByRole("button", {name: "Customize"}));
    fireEvent.click(screen.getByRole("checkbox", {name: /Marketing/u}));
    const analytics = screen.getByRole("checkbox", {name: /Analytics/u}) as HTMLInputElement;
    expect(analytics.checked).toBe(true);
    expect(analytics.disabled).toBe(true);
    expect(analytics.closest("[data-locked]")).not.toBeNull();
    expect(screen.getByRole("checkbox", {name: /Marketing/u}).closest("[data-locked]")).toBeNull();
  });

  it("keeps Allow and Reject together in the footer, outside the text that scrolls", () => {
    const {container} = render(<CatchConsentBanner {...props()} />);
    const allow = screen.getByRole("button", {name: "Allow all"});
    const reject = screen.getByRole("button", {name: "Reject"});
    const footer = allow.closest("aside > div:last-child");
    expect(footer).not.toBeNull();
    expect(footer?.contains(reject)).toBe(true);
    expect(footer?.contains(container.querySelector("details"))).toBe(false);
  });

  it("keeps the choice in force when marketing is cleared after opening on it", () => {
    render(<CatchConsentBanner {...props()} customize={{...props().customize, selected: ["analytics", "marketing"]}} />);
    fireEvent.click(screen.getByRole("button", {name: "Customize"}));
    fireEvent.click(screen.getByRole("checkbox", {name: /Marketing/u}));
    expect((screen.getByRole("checkbox", {name: /Analytics/u}) as HTMLInputElement).checked).toBe(true);
  });

  it("draws a new Back button rather than reusing Reject's", () => {
    render(<CatchConsentBanner {...props()} />);
    const reject = screen.getByRole("button", {name: "Reject"});
    fireEvent.click(screen.getByRole("button", {name: "Customize"}));
    const back = screen.getByRole("button", {name: "Back"});
    expect(back).not.toBe(reject);
    expect(back.getAttribute("data-variant")).toBe("quiet");
  });

  it("has a phone form of the first layer: a short line, a short Allow beside the same Reject, and the statement under Customize", () => {
    const allow = {label: "Allow all", shortLabel: "Allow", onPressed: vi.fn()};
    const shown = props({allow, shortSummary: "Allow cookies?"});
    const {container} = render(<CatchConsentBanner {...shown} />);
    const first = container.querySelector("aside")!;
    expect(screen.getByText("Allow cookies?").closest("div")?.className).toContain("phoneOnly");
    expect(screen.getByText(shown.summary).closest("div")?.className).toContain("wideOnly");
    const short = screen.getByRole("button", {name: "Allow"});
    expect(short.dataset).toMatchObject({variant: "primary", size: screen.getByRole("button", {name: "Reject"}).dataset.size});
    fireEvent.click(short);
    fireEvent.click(screen.getByRole("button", {name: "Allow all"}));
    expect(allow.onPressed).toHaveBeenCalledTimes(2);
    expect(first.querySelector("details")?.closest("[class*=wideOnly]")).not.toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Customize"}));
    expect(first.querySelector("details")?.closest("[class*=phoneOnly]")).not.toBeNull();
    expect(first.querySelector("details")?.textContent).toContain(shown.details);
  });

  it("draws Details at the small accordion size", () => {
    const {container} = render(<CatchConsentBanner {...props()} />);
    expect(container.querySelector("details")?.parentElement?.getAttribute("data-size")).toBe("sm");
  });

  it("opens Customize on the choice in force and names it on the first layer", () => {
    render(<CatchConsentBanner {...props({status: "Your choice now: analytics."})}
      customize={{...props().customize, selected: ["analytics"]}} />);
    expect(screen.getByText("Your choice now: analytics.")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Customize"}));
    expect((screen.getByRole("checkbox", {name: /Analytics/u}) as HTMLInputElement).checked).toBe(true);
    fireEvent.click(screen.getByRole("button", {name: "Back"}));
    expect(screen.getByRole("button", {name: "Reject"})).toBeTruthy();
  });

  it("keeps focus inside the banner when the view changes", () => {
    render(<CatchConsentBanner {...props()} />);
    fireEvent.click(screen.getByRole("button", {name: "Customize"}));
    expect(document.activeElement).toBe(screen.getByRole("complementary", {name: "Cookie choices"}));
  });

  it("marks the page while open so phones can pad it, and clears the mark on close", () => {
    const {unmount} = render(<CatchConsentBanner {...props()} />);
    expect(document.documentElement.hasAttribute("data-catch-consent-open")).toBe(true);
    unmount();
    expect(document.documentElement.hasAttribute("data-catch-consent-open")).toBe(false);
    expect(document.documentElement.style.getPropertyValue("--catch-consent-banner-height")).toBe("");
  });

  it("takes focus when asked", () => {
    render(<CatchConsentBanner {...props()} takeFocus />);
    expect(document.activeElement).toBe(screen.getByRole("complementary", {name: "Cookie choices"}));
  });
});
