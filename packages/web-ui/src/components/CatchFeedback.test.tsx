import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchEmptyState} from "./CatchEmptyState";
import {CatchLoadingIndicator} from "./CatchLoadingIndicator";
import {CatchSkeleton} from "./CatchSkeleton";

afterEach(cleanup);

const root = (container: HTMLElement) => container.firstElementChild as HTMLElement;

describe("CatchLoadingIndicator", () => {
  it("is a named progressbar with a label and decorative without one", () => {
    render(<CatchLoadingIndicator label="Loading events" />);
    expect(screen.getByRole("progressbar", {name: "Loading events"}).querySelectorAll("circle")).toHaveLength(1);
    cleanup();
    const {container} = render(<CatchLoadingIndicator />);
    expect(root(container).getAttribute("aria-hidden")).toBe("true");
  });
});

describe("CatchSkeleton", () => {
  it("draws hidden, sized boxes", () => {
    const {container} = render(<CatchSkeleton height={72} shape="box" width="50%" />);
    const box = root(container);
    expect(box.getAttribute("aria-hidden")).toBe("true");
    expect(box.style.cssText).toContain("height: 72px");
    expect(box.style.cssText).toContain("width: 50%");
  });
});

describe("CatchEmptyState", () => {
  it("stacks the cleared queue's icon, title, message and actions", () => {
    const {container} = render(<CatchEmptyState actions={[<button key="a" type="button">Follow</button>]} kind="done" message="Follow to hear about the next one." title="No upcoming runs" />);
    expect(root(container).dataset.variant).toBe("stacked");
    expect(root(container).querySelector("[data-recipe='empty']")).toBeTruthy();
    expect(root(container).textContent).toBe("No upcoming runsFollow to hear about the next one.Follow");
    expect(root(container).getAttribute("role")).toBeNull();
  });

  it("puts the cleared queue's inline icon in the title line, drops empty text, and announces on request", () => {
    render(<CatchEmptyState announce="polite" kind="done" message="" title="Nothing here yet" variant="inline" />);
    const status = screen.getByRole("status");
    expect(status.getAttribute("aria-live")).toBe("polite");
    expect(status.querySelector("[data-recipe='empty']")).toBeNull();
    expect(status.querySelector("[aria-hidden='true'] svg")).toBeTruthy();
    expect(status.querySelector("p")).toBeNull();
  });
});
