import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchScreenPreview} from "./CatchScreenPreview";

afterEach(cleanup);

const focusable = "a, button, input, select, textarea, [tabindex], [contenteditable]";

describe("CatchScreenPreview", () => {
  it("is one image named by its label, with nothing in it that takes focus", () => {
    const {container} = render(
      <CatchScreenPreview
        qr="SAMPLE-01"
        rows={[{title: "Sample row", subtitle: "Second line", tag: "Done", tone: "success"}]}
        semanticsLabel="A sample screen"
        title="Sample screen"
      />,
    );
    const image = screen.getByRole("img", {name: "A sample screen"});
    expect(image.tagName).toBe("DIV");
    expect(container.querySelectorAll(focusable)).toHaveLength(0);
  });

  it("draws a card's parts in order: pill, title, subtitle, rows", () => {
    render(
      <CatchScreenPreview
        label="Pill"
        rows={[{title: "Row title", value: "38"}]}
        semanticsLabel="Card"
        subtitle="Subtitle"
        title="Title"
      />,
    );
    const order = ["Pill", "Title", "Subtitle", "Row title", "38"].map((text) => screen.getByText(text));
    for (let index = 1; index < order.length; index += 1) {
      expect(order[index - 1].compareDocumentPosition(order[index]) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    }
  });

  it("frames an image in a phone or tablet and keeps it decorative", () => {
    const {container, rerender} = render(<CatchScreenPreview image="/phone.png" kind="phone" semanticsLabel="Phone screen" />);
    expect(container.querySelector("[data-kind='phone'] img")!.getAttribute("alt")).toBe("");
    rerender(<CatchScreenPreview image="/tablet.png" kind="tablet" semanticsLabel="Tablet screen" tilt="left" />);
    expect(container.querySelector("[data-kind='tablet']")).not.toBeNull();
    expect(screen.getByRole("img", {name: "Tablet screen"})).toBeTruthy();
  });

  it("puts the card on a phone screen for phonecard", () => {
    const {container} = render(<CatchScreenPreview kind="phonecard" semanticsLabel="On a phone" title="Phone card" />);
    expect(container.querySelector("[data-kind='phone']")!.textContent).toContain("Phone card");
  });

  it("draws a photo with its tag", () => {
    render(<CatchScreenPreview image="/photo.jpg" kind="photo" semanticsLabel="Photo" tag="Sample tag" />);
    expect(screen.getByText("Sample tag")).toBeTruthy();
  });

  it("keeps the day theme on any band and takes a tilt and a flat card", () => {
    const {container} = render(<CatchScreenPreview flat semanticsLabel="Card" tilt="right" title="Flat" />);
    expect(screen.getByRole("img").getAttribute("data-catch-theme")).toBe("light");
    const card = container.querySelector<HTMLElement>("[data-ground='white']")!;
    expect(card.dataset).toMatchObject({tilt: "right", flat: ""});
  });

  it("draws a poster where a card has no cover, and never both", () => {
    const poster = {label: "Quiz night", ground: "yellow"} as const;
    const {container, rerender} = render(<CatchScreenPreview poster={poster} semanticsLabel="Card" title="Pub quiz" />);
    expect(screen.getByText("Quiz night").closest("[data-ground='yellow']")).not.toBeNull();
    rerender(<CatchScreenPreview cover="/photo.jpg" poster={poster} semanticsLabel="Card" title="Pub quiz" />);
    expect(container.querySelector("img")).not.toBeNull();
    expect(screen.queryByText("Quiz night")).toBeNull();
  });
});
