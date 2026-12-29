import {cleanup, render, screen, within} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it} from "vitest";
import {brand} from "@catch/brand";
import {appMembershipsCopy as copy, membershipCheckoutCopy} from "@content/appMemberships";
import {homePageCopy} from "@content/homePage";
import {isPrivateEventUpdatePath} from "../../../shared/analytics/privateRoutes";
import {AppMembershipsPage, MembershipCheckoutPage} from "./AppMembershipsPage";

// A prepaid membership renewal reminder links /app/memberships?m=<id> (#2717).
// The app opens it on My memberships; this page is for a member it does not
// open for, so it sends them to the app and never reads or shows the id.
const membershipId = "hm_lanternwalks0042";

afterEach(cleanup);
beforeEach(() => window.history.replaceState({}, "", `/app/memberships?m=${membershipId}`));

const band = () => within(screen.getByRole("region", {name: copy.title}));

describe("app memberships page", () => {
  it("says to open the app on the phone, as the page's one h1", () => {
    render(<AppMembershipsPage />);
    expect(screen.getAllByRole("heading", {level: 1}).map((heading) => heading.textContent))
      .toEqual(["Open the app on your phone to renew your membership."]);
    expect(band().getByText(copy.kicker)).toBeTruthy();
    expect(band().getByText(copy.lead)).toBeTruthy();
  });

  it("offers the guest app's store badges, each followed or a coming-soon chip", () => {
    render(<AppMembershipsPage />);
    const {appStore, googlePlay} = homePageCopy.stores;
    for (const [store, href] of [[appStore, brand.stores.consumer.ios], [googlePlay, brand.stores.consumer.android]] as const) {
      if (href) {
        expect(band().getByRole("link", {name: store.accessibleLabel}).getAttribute("href")).toBe(href);
      } else {
        expect(band().getByRole("button", {name: `${store.comingSoon.kicker} ${store.comingSoon.store}`})).toBeTruthy();
      }
    }
  });

  it("never echoes the membership id and keeps the link out of analytics", () => {
    const {container} = render(<AppMembershipsPage />);
    expect(container.innerHTML).not.toContain(membershipId);
    expect(document.title).not.toContain(membershipId);
    for (const path of ["/app/memberships", "/app/memberships/"]) expect(isPrivateEventUpdatePath(path)).toBe(true);
  });
});

describe("membership checkout page", () => {
  // Khalti adds its own words to the address; anyone can edit them.
  const checkoutId = "hmc_AbCdEfGhIjKlMnOpQrSt";
  it.each(["Completed", "User canceled", "Expired"])("says the same after a payment the provider calls %s", (status) => {
    window.history.replaceState({}, "", `/membership/checkout?checkout=${checkoutId}&status=${encodeURIComponent(status)}`);
    const {container} = render(<MembershipCheckoutPage />);
    expect(screen.getAllByRole("heading", {level: 1}).map((heading) => heading.textContent)).toEqual([membershipCheckoutCopy.title]);
    expect(screen.getByText(membershipCheckoutCopy.lead)).toBeTruthy();
    expect(container.innerHTML).not.toContain(checkoutId);
    expect(container.textContent).not.toContain(status);
  });

  it("is kept out of analytics and error reports", () => {
    for (const path of ["/membership/checkout", "/membership/checkout/"]) expect(isPrivateEventUpdatePath(path)).toBe(true);
  });
});
