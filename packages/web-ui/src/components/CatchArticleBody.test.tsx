import {act, cleanup, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchArticleBody} from "./CatchArticleBody";
import {CatchRoot} from "./CatchRoot";

afterEach(cleanup);

const sections = [
  {id: "first", title: "A first section", paragraphs: ["A first paragraph.", "A second paragraph."], list: ["A ticked line"], tip: {label: "Tip:", text: "A sample tip."}},
  {id: "second", title: "A second section", paragraphs: ["Another paragraph."]},
];

describe("CatchArticleBody", () => {
  it("is an article named by its h1, its sections anchored and named by their h2s", () => {
    const {container} = render(<CatchArticleBody meta="A sample meta line" sections={sections} title="A sample guide" />);
    expect(screen.getByRole("article", {name: "A sample guide"})).toBeTruthy();
    const first = screen.getByRole("region", {name: "A first section"});
    expect(first.id).toBe("first");
    expect(screen.getByRole("heading", {level: 2, name: "A second section"})).toBeTruthy();
    expect(within(first).getAllByRole("paragraph").length).toBeGreaterThanOrEqual(2);
    expect(within(first).getByText("A ticked line")).toBeTruthy();
    expect(within(first).getByText("Tip:").tagName).toBe("STRONG");
    expect(container.querySelector("header")).toBeNull();
    expect(container.querySelector("nav")).toBeNull();
  });

  it("lists the contents in a named navigation landmark linking to each section", () => {
    render(<CatchRoot size="expanded" theme="day"><CatchArticleBody aside={<div data-testid="aside" />} sections={sections} title="Guide" tocLabel="In this sample" /></CatchRoot>);
    const nav = screen.getByRole("navigation", {name: "In this sample"});
    expect(within(nav).getAllByRole("link").map((link) => link.getAttribute("href"))).toEqual(["#first", "#second"]);
    expect(screen.getByTestId("aside")).toBeTruthy();
  });

  it("puts the contents under the headline on a phone, closed until tapped, with the aside after the text", () => {
    render(<CatchRoot size="compact" theme="day"><CatchArticleBody aside={<div data-testid="aside" />} sections={sections} title="Guide" tocLabel="On this page" /></CatchRoot>);
    const contents = screen.getByRole("group") as HTMLDetailsElement;
    expect(contents.open).toBe(false);
    expect(within(contents).getByText("On this page").closest("summary")).not.toBeNull();
    expect([...contents.querySelectorAll("a")].map((link) => link.getAttribute("href"))).toEqual(["#first", "#second"]);
    const follows = (one: Element, other: Element) => Boolean(one.compareDocumentPosition(other) & Node.DOCUMENT_POSITION_FOLLOWING);
    expect(follows(contents, document.getElementById("first")!)).toBe(true);
    expect(follows(document.getElementById("second")!, screen.getByTestId("aside"))).toBe(true);
    expect(document.querySelectorAll("nav")).toHaveLength(1);
  });

  it("names a stage above the section that opens it, and draws a section of ticked lines alone", () => {
    render(<CatchArticleBody sections={[
      {id: "one", title: "Arrival", stage: {title: "On the morning", lead: "A line about it."}, list: ["A ticked line"]},
      {id: "two", title: "Safety", paragraphs: ["A paragraph."]},
    ]} title="Guide" />);
    const first = within(screen.getByRole("region", {name: "Arrival"}));
    expect(first.getByText("On the morning")).toBeTruthy();
    expect(first.getByText("A line about it.")).toBeTruthy();
    expect(first.getByText("A ticked line")).toBeTruthy();
    expect(screen.getAllByRole("heading", {level: 2}).map((heading) => heading.textContent)).toEqual(["Arrival", "Safety"]);
  });

  it("uses h3 section headings under a level-2 headline", () => {
    render(<CatchArticleBody level={2} sections={sections} title="Guide" />);
    expect(screen.getByRole("heading", {level: 3, name: "A first section"})).toBeTruthy();
  });

  it("is one centered column without contents or an aside", () => {
    const {container, rerender} = render(<CatchArticleBody sections={sections} title="Guide" />);
    expect(container.querySelector("[data-side]")).toBeNull();
    rerender(<CatchArticleBody sections={sections} title="Guide" tocLabel="Contents" />);
    expect(container.querySelector("[data-side]")).not.toBeNull();
  });

  it("lists the sections as plain links and marks the one being read", () => {
    render(<CatchRoot size="expanded" theme="day"><CatchArticleBody sections={sections} title="Guide" tocLabel="On this page" /></CatchRoot>);
    const nav = screen.getByRole("navigation", {name: "On this page"});
    const links = within(nav).getAllByRole("link");
    expect(links.map((link) => link.getAttribute("href"))).toEqual(["#first", "#second"]);
    expect(within(nav).queryByRole("button")).toBeNull();
    // The first section's top has passed a third of the way down; the second is still below.
    const place = (sectionId: string, top: number) => {
      document.getElementById(sectionId)!.getBoundingClientRect = () => ({top} as DOMRect);
    };
    place("first", 100);
    place("second", 2000);
    act(() => {window.dispatchEvent(new Event("scroll"));});
    expect(links[0].getAttribute("aria-current")).toBe("location");
    expect(links[1].hasAttribute("aria-current")).toBe(false);
    place("second", 120);
    act(() => {window.dispatchEvent(new Event("scroll"));});
    expect(links[1].getAttribute("aria-current")).toBe("location");
    expect(links[0].hasAttribute("aria-current")).toBe(false);
  });
});
