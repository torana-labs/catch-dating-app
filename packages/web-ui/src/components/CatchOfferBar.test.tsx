import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";
import {CatchOfferBar, CatchOfferBarChoice} from "./CatchOfferBar";

afterEach(cleanup);

it("reads as one sentence with its note and a plain link", () => {
  const pressed = vi.fn();
  render(<CatchOfferBar action={{href: "#start", label: "Claim a place", onPressed: pressed}} label="Founding places" lead="Founding hosts in Mumbai"
    note="38 of 50 places left">get 90 days free.</CatchOfferBar>);
  expect(screen.getByRole("complementary", {name: "Founding places"}).textContent)
    .toBe("Founding hosts in Mumbai get 90 days free.38 of 50 places leftClaim a place");
  const link = screen.getByRole("link", {name: "Claim a place"});
  expect(link.getAttribute("href")).toBe("#start");
  fireEvent.click(link);
  expect(pressed).toHaveBeenCalledTimes(1);
});

it("draws no link or note it was not given", () => {
  render(<CatchOfferBar label="Founding places" lead="Founding hosts">get 90 days free.</CatchOfferBar>);
  expect(screen.queryByRole("link")).toBeNull();
  expect(screen.getByRole("complementary").querySelectorAll("p")).toHaveLength(0);
});

it("names a choice by its value and what pressing it does", () => {
  const pressed = vi.fn();
  render(<CatchOfferBarChoice label="change city" onPressed={pressed} open={false} value="Mumbai" />);
  const choice = screen.getByRole("button", {name: "Mumbai, change city"});
  expect(choice.getAttribute("aria-expanded")).toBe("false");
  fireEvent.click(choice);
  expect(pressed).toHaveBeenCalledTimes(1);
});
