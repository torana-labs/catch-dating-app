import {cleanup, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {linkUnavailableCopy as copy} from "@content/linkUnavailable";
import {LinkUnavailablePage} from "./LinkUnavailablePage";

afterEach(cleanup);

describe("the page for a link that didn't open", () => {
  it("says so as the page's one h1, then offers events and help", () => {
    render(<LinkUnavailablePage />);
    expect(screen.getAllByRole("heading", {level: 1}).map((heading) => heading.textContent)).toEqual([copy.title]);
    const band = within(screen.getByRole("region", {name: copy.title}));
    expect(band.getByText(copy.lead)).toBeTruthy();
    for (const {label, href} of [copy.explore, copy.help]) {
      expect(band.getByRole("link", {name: label}).getAttribute("href")).toBe(href);
    }
  });
});
