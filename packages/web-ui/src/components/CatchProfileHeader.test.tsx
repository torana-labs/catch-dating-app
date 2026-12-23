import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchProfileHeader} from "./CatchProfileHeader";

afterEach(cleanup);

describe("CatchProfileHeader", () => {
  it("names the profile in a heading with its seal, headline, meta and stats", () => {
    const {container} = render(
      <CatchProfileHeader
        coverAlt="Runners at sunset"
        coverUrl="/cover.jpg"
        headline="Social runs on the sea face."
        meta="Bandra West, Mumbai"
        monogram="LL"
        monogramGround="coral"
        name="Lantern Lane Runners"
        stats={[{label: "followers", value: "2,140"}, {label: "events hosted", value: "12"}]}
        verifiedLabel="Claimed by the organiser"
      />,
    );
    expect(screen.getByRole("heading", {level: 1, name: "Lantern Lane Runners"})).toBeTruthy();
    expect(screen.getByRole("img", {name: "Claimed by the organiser"})).toBeTruthy();
    expect(screen.getByRole("img", {name: "Runners at sunset"}).getAttribute("src")).toBe("/cover.jpg");
    expect(screen.getByText("Social runs on the sea face.")).toBeTruthy();
    expect(screen.getByText("Bandra West, Mumbai")).toBeTruthy();
    expect(container.querySelector("p:last-of-type")?.textContent).toBe("2,140 followers12 events hosted");
    // The monogram repeats the name, so it is hidden from assistive tech.
    expect(container.querySelector("[data-initials='LL']")?.closest("[aria-hidden='true']")).toBeTruthy();
  });

  it("sits the monogram on a ground cover without a photo and shows a tag instead of a seal", () => {
    const {container} = render(<CatchProfileHeader coverGround="mint" name="Harbour Line Run Club" tag="Built from public pages · not claimed yet" />);
    expect(container.querySelector("[data-ground='mint']")).toBeTruthy();
    expect(screen.queryByRole("img")).toBeNull();
    expect(screen.getByText("Built from public pages · not claimed yet")).toBeTruthy();
    expect(container.querySelector("[data-initials='HL']")).toBeTruthy();
  });

  it("lays the hero out with the copy before its actions and the badges under the name", () => {
    const {container} = render(
      <CatchProfileHeader
        actions={<button type="button">Follow</button>}
        badges={<span>Women-led</span>}
        kicker="Run club · Bandra West, Mumbai"
        layout="hero"
        logoUrl="/logo.jpg"
        name="Lantern Lane Runners"
        stats={[{label: "from 120 reviews", value: "4.8"}, {label: "followers", value: "2,140"}]}
      />,
    );
    expect(container.firstElementChild?.getAttribute("data-layout")).toBe("hero");
    const name = screen.getByRole("heading", {level: 1, name: "Lantern Lane Runners"});
    const badge = screen.getByText("Women-led");
    const follow = screen.getByRole("button", {name: "Follow"});
    expect(name.compareDocumentPosition(badge) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(badge.compareDocumentPosition(follow) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    const kicker = screen.getByText("Run club · Bandra West, Mumbai");
    expect(kicker.compareDocumentPosition(name) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    // The numbers are one line that breaks only between them.
    expect(screen.getByText("4.8 from 120 reviews · 2,140 followers")).toBeTruthy();
    // Outside a root the page is compact, so the hero's logo takes its 96px phone step.
    expect(container.querySelector("[style*='--catch-avatar-size: 96px']")).toBeTruthy();
  });

  it("puts the hero's heading in the color without a photo, and no initials without a logo", () => {
    const {container, rerender} = render(<CatchProfileHeader coverGround="mint" layout="hero" name="Harbour Line Run Club" verifiedLabel="Verified" />);
    const heading = screen.getByRole("heading", {level: 1});
    expect(heading.closest("[data-ground='mint']")).toBeTruthy();
    expect(container.querySelector("[data-initials]")).toBeNull();
    // The seal is in the heading, on the line of its last word.
    expect(heading.contains(screen.getByRole("img", {name: "Verified"}))).toBe(true);
    rerender(<CatchProfileHeader coverUrl="/cover.jpg" layout="hero" name="Harbour Line Run Club" />);
    expect(screen.getByRole("heading", {level: 1}).closest("[data-ground]")).toBeNull();
  });

  it("shows the logo picture in place of the monogram, and the initials if it fails to load", () => {
    const {container} = render(<CatchProfileHeader logoUrl="/logo.jpg" monogram="LL" name="Lantern Lane Runners" />);
    const logo = container.querySelector("img[src='/logo.jpg']");
    // A circle would cut the corners off a logo.
    expect(logo?.closest("[data-variant='square']")).toBeTruthy();
    expect(logo?.closest("[aria-hidden='true']")).toBeTruthy();
    expect(container.querySelector("[data-initials]")).toBeNull();
    fireEvent.error(logo!);
    expect(container.querySelector("img")).toBeNull();
    expect(container.querySelector("[data-initials='LL']")).toBeTruthy();
  });

  it("renders the caller's actions under the identity", () => {
    render(<CatchProfileHeader actions={<button type="button">Follow</button>} name="Lantern Lane Runners" nameElement="h2" />);
    expect(screen.getByRole("heading", {level: 2})).toBeTruthy();
    expect(screen.getByRole("button", {name: "Follow"})).toBeTruthy();
  });
});
