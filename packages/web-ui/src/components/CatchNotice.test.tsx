import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchErrorState} from "./CatchErrorState";
import {CatchGroundProvider} from "./CatchGroundProvider";
import {CatchNotice} from "./CatchNotice";
import {CatchNoticeRegion} from "./CatchNoticeRegion";

afterEach(cleanup);

describe("CatchNotice", () => {
  it("shows the title, message, action and dismiss control", () => {
    const onAction = vi.fn();
    const onDismiss = vi.fn();
    render(<CatchNotice dismissLabel="Dismiss" notice={{actionLabel: "Undo", id: "a", message: "From your page", onAction, title: "Review hidden", tone: "warning"}} onDismiss={onDismiss} />);
    fireEvent.click(screen.getByRole("button", {name: "Undo"}));
    fireEvent.click(screen.getByRole("button", {name: "Dismiss"}));
    expect(onAction).toHaveBeenCalledOnce();
    expect(onDismiss).toHaveBeenCalledOnce();
    expect(screen.getByText("Review hidden").parentElement?.closest("[data-tone]")?.getAttribute("data-tone")).toBe("warning");
  });

  it("opens an arrival as a whole, dismissing it first, and dismisses it on Escape", () => {
    const calls: string[] = [];
    render(<CatchNotice dismissLabel="Dismiss" notice={{id: "b", onOpen: () => calls.push("open"), person: {name: "Kabir Mehta"}, title: "Kabir sent the route"}} onDismiss={() => calls.push("dismiss")} />);
    const arrival = screen.getByRole("button", {name: "Kabir sent the route"});
    expect(screen.queryByRole("button", {name: "Dismiss"})).toBeNull();
    fireEvent.click(arrival);
    fireEvent.keyDown(arrival, {key: "Escape"});
    expect(calls).toEqual(["dismiss", "open", "dismiss"]);
  });

  it("takes the icon of its tone unless the caller names one", async () => {
    const {container, rerender} = render(<CatchNotice dismissLabel="Dismiss" notice={{id: "c", title: "Saved", tone: "success"}} />);
    const glyph = () => container.querySelector("[aria-hidden='true'] svg")?.getAttribute("class") ?? "";
    await waitFor(() => expect(glyph()).toContain("lucide"));
    const check = glyph();
    rerender(<CatchNotice dismissLabel="Dismiss" notice={{id: "c", title: "Saved", tone: "warning"}} />);
    await waitFor(() => expect(glyph()).not.toBe(check));
    expect(glyph()).toContain("lucide");
    rerender(<CatchNotice dismissLabel="Dismiss" notice={{icon: <svg data-testid="own" />, id: "c", title: "Saved", tone: "success"}} />);
    expect(screen.getByTestId("own")).toBeTruthy();
  });

  it("knows the ground it floats over, and the region is a polite live region", () => {
    render(
      <CatchGroundProvider ground="night">
        <CatchNoticeRegion label="Notifications"><CatchNotice dismissLabel="Dismiss" notice={{id: "d", title: "Saved"}} /></CatchNoticeRegion>
      </CatchGroundProvider>,
    );
    const region = screen.getByRole("region", {name: "Notifications"});
    expect(region.getAttribute("aria-live")).toBe("polite");
    expect((region.firstElementChild as HTMLElement).dataset.on).toBe("night");
  });
});

describe("CatchNotice inline recipe", () => {
  it("shows the body alone, in the status tone by default, with a hidden info glyph", () => {
    const {container} = render(<CatchNotice body="Guests pay into your own payout account." recipe="inline" />);
    const block = container.firstElementChild as HTMLElement;
    expect(block.dataset.tone).toBe("status");
    expect(block.getAttribute("aria-live")).toBeNull();
    expect(screen.getByText("Guests pay into your own payout account.").dataset.variant).toBe("body-small");
    expect(block.querySelector("[aria-hidden='true'] svg")).toBeTruthy();
    expect(container.querySelector("button")).toBeNull();
  });

  it("puts the title above the body and takes a caller's icon", () => {
    const {container} = render(<CatchNotice body="Last scan · 7:41 PM" icon={<svg data-testid="glyph" />} recipe="inline" title="Kabir Rao is in" tone="success" />);
    const title = screen.getByText("Kabir Rao is in");
    expect(title.dataset.variant).toBe("title-row");
    expect(title.compareDocumentPosition(screen.getByText("Last scan · 7:41 PM")) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect((container.firstElementChild as HTMLElement).dataset.tone).toBe("success");
    expect(screen.getByTestId("glyph").closest("[aria-hidden='true']")).toBeTruthy();
  });

  it("draws every action as the same button, filled as on a tile, disabled without onPressed", () => {
    const onPressed = vi.fn();
    const {rerender} = render(
      <CatchNotice
        actions={[{label: "Call them", onPressed}, {label: "Tell the planner", onPressed: vi.fn()}]}
        body="No car is there yet."
        recipe="inline"
        title="Kabir landed early"
        tone="warning"
      />,
    );
    for (const button of screen.getAllByRole("button")) {
      expect(button.dataset.size).toBe("sm");
      expect(button.dataset.variant).toBe("secondary");
      expect(button.dataset.on).toBe("tile");
    }
    fireEvent.click(screen.getByRole("button", {name: "Call them"}));
    expect(onPressed).toHaveBeenCalledOnce();
    rerender(<CatchNotice actions={[{label: "Offer places", onPressed: null}]} body="Pick several." recipe="inline" tone="neutral" />);
    expect((screen.getByRole("button", {name: "Offer places"}) as HTMLButtonElement).disabled).toBe(true);
  });

  it("holds a running action's button and takes no second press", () => {
    const onPressed = vi.fn();
    render(<CatchNotice actions={[{label: "Send now", onPressed, status: "loading"}]} body="2 changes wait on this phone." recipe="inline" tone="warning" />);
    fireEvent.click(screen.getByRole("button"));
    expect(onPressed).not.toHaveBeenCalled();
  });

  it("is a polite live region only in the danger tone", () => {
    const {container} = render(<CatchNotice body="That code didn't work." recipe="inline" tone="danger" />);
    expect((container.firstElementChild as HTMLElement).getAttribute("aria-live")).toBe("polite");
  });
});

describe("CatchErrorState", () => {
  it("retries with the caller's label at the mode's size", () => {
    const onRetry = vi.fn();
    render(<CatchErrorState message="Check your connection." mode="compact" onRetry={onRetry} retryLabel="Retry" title="Reviews didn't load" />);
    const retry = screen.getByRole("button", {name: "Retry"});
    expect(retry.dataset.size).toBe("md");
    fireEvent.click(retry);
    expect(onRetry).toHaveBeenCalledOnce();
  });

  it("shows the medallion, title and message without actions", () => {
    const {container} = render(<CatchErrorState message="This event has ended." title="Event not found" />);
    expect(container.querySelector("[data-recipe='error']")).toBeTruthy();
    expect(container.querySelector("button")).toBeNull();
    expect((container.firstElementChild as HTMLElement).dataset.mode).toBe("fullScreen");
  });
});
