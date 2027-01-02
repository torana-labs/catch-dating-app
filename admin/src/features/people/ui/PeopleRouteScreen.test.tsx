import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleUserAnalyticsReport} from "../../../shared/api/sampleData";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {findPeople, loadPersonActivity} from "../api/peopleRepository";
import {PeopleRouteScreen} from "./PeopleRouteScreen";

vi.mock("../api/peopleRepository", async (importOriginal) => ({
  findPeople: vi.fn((await importOriginal<typeof import("../api/peopleRepository")>()).findPeople),
  loadPersonActivity: vi.fn(async (query) => sampleUserAnalyticsReport(query)),
}));

const load = vi.mocked(loadPersonActivity);

afterEach(() => {
  cleanup();
  load.mockClear();
});

async function findPerson(canReadActivity: boolean) {
  const {wrapper: Wrapper} = createQueryHarness();
  render(<Wrapper><PeopleRouteScreen canReadActivity={canReadActivity}
    onOpenSafety={vi.fn()} /></Wrapper>);
  fireEvent.change(screen.getByPlaceholderText("Name, phone or user id"),
    {target: {value: "users/user_412"}});
  fireEvent.click(screen.getByRole("button", {name: "Search"}));
  await screen.findByText("users/user_412");
}

describe("People activity", () => {
  it("shows an owner the person's activity once asked", async () => {
    await findPerson(true);
    expect(load).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", {name: "Load activity"}));
    await screen.findByText("Chart data as a table");
    expect(load).toHaveBeenCalledWith(expect.objectContaining({
      userId: "user_412"}));
    expect(screen.getByRole("img", {name: /^Profile views, by day/u}))
      .toBeTruthy();
    expect(screen.getByText("Tips they would see")).toBeTruthy();
    expect(screen.getByText("Can we trust the numbers?")).toBeTruthy();
  });

  it("shows support and safety reviewers no activity and never loads it", async () => {
    await findPerson(false);
    expect(screen.queryByText("Activity")).toBeNull();
    expect(screen.queryByRole("button", {name: "Load activity"})).toBeNull();
    await waitFor(() => expect(load).not.toHaveBeenCalled());
  });
});

describe("People search", () => {
  it("says a failed search failed, not that no one matches", async () => {
    vi.mocked(findPeople).mockRejectedValueOnce(new Error("The connection dropped."));
    const {wrapper: Wrapper} = createQueryHarness();
    render(<Wrapper><PeopleRouteScreen canReadActivity={false} onOpenSafety={vi.fn()} /></Wrapper>);
    fireEvent.change(screen.getByPlaceholderText("Name, phone or user id"), {target: {value: "users/user_412"}});
    fireEvent.click(screen.getByRole("button", {name: "Search"}));
    await screen.findByText("People could not be searched");
    expect(screen.queryByText("No one matches.")).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    await screen.findByText("users/user_412");
  });
});
