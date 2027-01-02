import {act, cleanup, fireEvent, render, screen} from "@testing-library/react";
import {renderToString} from "react-dom/server";
import {hydrateRoot} from "react-dom/client";
import {afterEach, beforeEach, expect, test, vi} from "vitest";
import {getMarketingConsent, marketingConsentChangedEvent} from "../../../shared/analytics/analytics";
import {PublicSiteFooter} from "../../../shared/site";
import {marketingConsentPreferencesCopy} from "../../../content/marketingConsent";
import {MarketingConsentBanner} from "./MarketingConsentBanner";

// The page as visitors meet it: the banner, and the footer's "Privacy choices" that reopens it.
const Page = () => <><MarketingConsentBanner /><PublicSiteFooter /></>;
const checkbox = (name: RegExp) => screen.getByRole("checkbox", {name}) as HTMLInputElement;
afterEach(cleanup);
beforeEach(() => {localStorage.clear(); window.dataLayer = [];});

test("Reject is one tap on the first layer and stores the essential choice", () => {
  render(<Page />);
  fireEvent.click(screen.getByRole("button", {name: "Reject"}));
  expect(getMarketingConsent()).toMatchObject({version: 7, choice: "essential", analytics: false, marketing: false});
  expect(screen.queryByRole("complementary")).toBeNull();
  expect(window.dataLayer).not.toContainEqual(expect.arrayContaining(["consent", "update",
    expect.objectContaining({analytics_storage: "granted"})]));
});

test("Allow stores analytics and marketing, and Privacy choices withdraws it in one tap", () => {
  const changed = vi.fn();
  window.addEventListener(marketingConsentChangedEvent, changed);
  render(<Page />);
  fireEvent.click(screen.getByRole("button", {name: "Allow analytics and marketing"}));
  expect(getMarketingConsent()).toMatchObject({version: 7, choice: "accepted", analytics: true, marketing: true});
  expect(window.dataLayer).toContainEqual(["consent", "update", {
    analytics_storage: "granted",
    ad_storage: "granted",
    ad_user_data: "granted",
    ad_personalization: "denied",
  }]);
  fireEvent.click(screen.getByRole("button", {name: "Privacy choices"}));
  expect(screen.getByText(marketingConsentPreferencesCopy.current.accepted)).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Reject"}));
  expect(getMarketingConsent()).toMatchObject({analytics: false, marketing: false});
  expect(changed).toHaveBeenCalledTimes(2);
  window.removeEventListener(marketingConsentChangedEvent, changed);
});

test("the phone's short Allow stores exactly what the whole one does", () => {
  const stored = (name: string) => {
    localStorage.clear();
    window.dataLayer = [];
    render(<Page />);
    fireEvent.click(screen.getByRole("button", {name}));
    const {updatedAt: _updatedAt, ...choice} = JSON.parse(localStorage.getItem("catch_marketing_consent_v7")!);
    cleanup();
    return {choice, sent: window.dataLayer.filter((entry) => Array.isArray(entry) && entry[0] === "consent")};
  };
  expect(stored("Allow")).toEqual(stored("Allow analytics and marketing"));
});

test("Customize starts with nothing ticked and can allow analytics alone", () => {
  render(<Page />);
  fireEvent.click(screen.getByRole("button", {name: "Customize"}));
  expect(checkbox(/Site analytics/u).checked).toBe(false);
  expect(checkbox(/Marketing measurement/u).checked).toBe(false);
  fireEvent.click(checkbox(/Site analytics/u));
  fireEvent.click(screen.getByRole("button", {name: "Save choices"}));
  expect(getMarketingConsent()).toMatchObject({choice: "analytics", analytics: true, marketing: false});
  expect(window.dataLayer).toContainEqual(["consent", "update", {
    analytics_storage: "granted",
    ad_storage: "denied",
    ad_user_data: "denied",
    ad_personalization: "denied",
  }]);
});

test("saving Customize with nothing ticked is the same as Reject", () => {
  render(<Page />);
  fireEvent.click(screen.getByRole("button", {name: "Customize"}));
  fireEvent.click(screen.getByRole("button", {name: "Save choices"}));
  expect(getMarketingConsent()).toMatchObject({choice: "essential", analytics: false, marketing: false});
});

test("marketing measurement includes site analytics, as the stored choice requires", () => {
  render(<Page />);
  fireEvent.click(screen.getByRole("button", {name: "Customize"}));
  fireEvent.click(checkbox(/Marketing measurement/u));
  expect(checkbox(/Site analytics/u).checked).toBe(true);
  expect(checkbox(/Site analytics/u).getAttribute("aria-disabled")).toBe("true");
  fireEvent.click(screen.getByRole("button", {name: "Save choices"}));
  expect(getMarketingConsent()).toMatchObject({choice: "accepted", analytics: true, marketing: true});
});

test("Privacy choices reopens the banner with focus, names the choice in force and opens Customize on it", () => {
  render(<Page />);
  fireEvent.click(screen.getByRole("button", {name: "Customize"}));
  fireEvent.click(checkbox(/Site analytics/u));
  fireEvent.click(screen.getByRole("button", {name: "Save choices"}));
  expect(screen.queryByRole("complementary")).toBeNull();
  expect(document.documentElement.hasAttribute("data-catch-consent-open")).toBe(false);
  fireEvent.click(screen.getByRole("button", {name: "Privacy choices"}));
  const banner = screen.getByRole("complementary", {name: "Analytics consent"});
  expect(document.activeElement).toBe(banner);
  expect(banner.textContent).toContain(marketingConsentPreferencesCopy.current.analytics);
  fireEvent.click(screen.getByRole("button", {name: "Customize"}));
  expect(checkbox(/Site analytics/u).checked).toBe(true);
  expect(checkbox(/Marketing measurement/u).checked).toBe(false);
});

test("a legacy accepted choice asks again and sibling-tab revocation refreshes the UI", () => {
  localStorage.setItem("catch_marketing_consent_v1", JSON.stringify({choice: "accepted", analytics: true,
    marketing: true, updatedAt: new Date().toISOString()}));
  render(<Page />);
  expect(screen.getByRole("button", {name: "Allow analytics and marketing"})).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Reject"}));
  expect(screen.queryByRole("complementary")).toBeNull();
  expect(screen.getByRole("button", {name: "Privacy choices"})).toBeTruthy();
  fireEvent(window, new Event(marketingConsentChangedEvent));
  expect(getMarketingConsent()?.marketing).toBe(false);
});

test("Next serves initial consent content and hydrates an existing choice without escalating it", async () => {
  localStorage.setItem("catch_marketing_consent_v7", JSON.stringify({version: 7, measurementMode: "first_party_tags", choice: "essential",
    analytics: false, marketing: false, updatedAt: new Date().toISOString()}));
  const html = renderToString(<MarketingConsentBanner serverRendered />);
  expect(html).toContain("Reject");
  const container = document.createElement("div");
  container.innerHTML = html; document.body.append(container);
  const errors: unknown[] = [];
  let root: ReturnType<typeof hydrateRoot>;
  await act(async () => {root = hydrateRoot(container, <MarketingConsentBanner serverRendered />,
    {onRecoverableError: error => errors.push(error)});});
  expect(container.textContent).toBe("");
  expect(getMarketingConsent()).toMatchObject({analytics: false, marketing: false});
  expect(errors).toEqual([]);
  await act(async () => root.unmount()); container.remove();
});

test("the banner leads with one line, keeps the whole statement under Details and promotes only Allow", () => {
  render(<Page />);
  const banner = screen.getByRole("complementary", {name: "Analytics consent"});
  expect(banner.textContent).toContain(marketingConsentPreferencesCopy.summary);
  const details = banner.querySelector("details");
  expect(details?.open).toBe(false);
  expect(details?.querySelector("summary")?.textContent).toBe("Details");
  expect(details?.textContent).toContain(marketingConsentPreferencesCopy.body);
  // The first layer's order: Allow (whole, and the short one a phone shows instead), then Reject at the same size, then Customize.
  const choices = screen.getAllByRole("button").filter((button) => banner.contains(button));
  expect(choices.map((button) => button.textContent)).toEqual(["Allow analytics and marketing", "Allow", "Reject", "Customize"]);
  expect(choices.filter((button) => button.getAttribute("data-variant") === "primary")).toHaveLength(2);
  expect(choices[2].getAttribute("data-size")).toBe(choices[0].getAttribute("data-size"));
});
