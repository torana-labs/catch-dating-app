import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchAdminLoadBoundary} from "./CatchAdminLoadBoundary";

afterEach(cleanup);

describe("CatchAdminLoadBoundary", () => {
  it("shows grey rows, not the empty state, while loading", () => {
    const children = vi.fn(() => "Rows");
    render(<CatchAdminLoadBoundary state="loading" what="the inbox" onRetry={vi.fn()} empty="Nothing here">{children}</CatchAdminLoadBoundary>);
    expect(screen.getByRole("progressbar", {name: "Loading the inbox"})).toBeTruthy();
    expect(screen.queryByText("Nothing here")).toBeNull();
    expect(children).not.toHaveBeenCalled();
  });

  it("says what failed and why, with Try again, never the empty state", () => {
    const retry = vi.fn();
    render(<CatchAdminLoadBoundary state="error" what="payment issues" error="The server is busy." onRetry={retry} empty="Nothing here">Rows</CatchAdminLoadBoundary>);
    expect(screen.getByText("Payment issues could not be loaded")).toBeTruthy();
    expect(screen.getByText("The server is busy.")).toBeTruthy();
    expect(screen.queryByText("Nothing here")).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(retry).toHaveBeenCalledOnce();
  });

  it("shows the empty state only once loaded, and the content otherwise", () => {
    const view = render(<CatchAdminLoadBoundary state="ready" what="bills" onRetry={vi.fn()} empty="Nothing here">Rows</CatchAdminLoadBoundary>);
    expect(screen.getByText("Nothing here")).toBeTruthy();
    view.rerender(<CatchAdminLoadBoundary state="ready" what="bills" onRetry={vi.fn()} empty={null}>{() => "Rows"}</CatchAdminLoadBoundary>);
    expect(screen.getByText("Rows")).toBeTruthy();
  });
});
