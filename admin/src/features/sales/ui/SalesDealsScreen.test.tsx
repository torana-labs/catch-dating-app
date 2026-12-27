import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";
import {SalesDealsScreen, type SalesDealsModel} from "./SalesDealsScreen";

afterEach(cleanup);

const draw = (overrides: Partial<SalesDealsModel>) => render(<SalesDealsScreen onOpenHost={vi.fn()} model={{scope: "team", setScope: vi.fn(),
  search: "", setSearch: vi.fn(), truncated: false, counts: {team: 0, mine: 0}, columns: [{value: "new", label: "New", cards: []}],
  ...overrides} as unknown as SalesDealsModel} />);

it("says deals could not be loaded, without empty stages or a count of 0", () => {
  const retry = vi.fn();
  draw({isFailed: true, retry});
  expect(screen.getByText("Deals could not be loaded")).toBeTruthy();
  expect(screen.queryByText("New")).toBeNull();
  expect(screen.queryByText("0")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  expect(retry).toHaveBeenCalled();
});

it("draws no empty stages while deals load, and draws them once there are none", () => {
  draw({isLoading: true});
  expect(screen.queryByText("New")).toBeNull();
  cleanup();
  draw({});
  expect(screen.getByText("New")).toBeTruthy();
});
