import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {afterEach, expect, it, vi} from "vitest";
import {AdminShellFrame} from "./AdminShellFrame";
import type {AdminAreaContext} from "./adminAreaKit";

vi.mock("./adminAreas", () => ({
  adminAreas: {now: {label: "Needs you", icon: "today", path: "/now", render: () => <p>The page</p>}},
}));
afterEach(cleanup);

it("keeps what the last action did in view, and lets it be dismissed", () => {
  const setError = vi.fn();
  const setNotice = vi.fn();
  const context = {setError, setNotice, navigate: vi.fn()} as unknown as Omit<AdminAreaContext, "navigation" | "areaLabel">;
  render(<QueryClientProvider client={new QueryClient()}>
    <AdminShellFrame account={{userLabel: "Asha", jobLabel: "Owner", environment: "dev", isSigningOut: false}} context={context}
      currentNav="now" error="The token exchange was refused." headerNote="Live" navigation={[]} notice="It works." />
  </QueryClientProvider>);
  // The region is fixed above the bottom edge, so a result shows wherever the page is scrolled to.
  const results = within(screen.getByRole("region", {name: "Results"}));
  expect(results.getByText("The token exchange was refused.")).toBeTruthy();
  expect(results.getByText("It works.")).toBeTruthy();
  const [error, notice] = results.getAllByRole("button", {name: "Dismiss"});
  fireEvent.click(error);
  expect(setError).toHaveBeenCalledWith(null);
  fireEvent.click(notice);
  expect(setNotice).toHaveBeenCalledWith(null);
});
