import {QueryClient, QueryClientProvider, useQuery} from "@tanstack/react-query";
import {fireEvent, render, screen, waitFor} from "@testing-library/react";
import {expect, it, vi} from "vitest";
import {LoadProblems} from "./LoadProblems";

function Page({load}: {load: () => Promise<string[]>}) {
  const rows = useQuery({queryKey: ["rows"], queryFn: load}).data ?? [];
  return <p>{rows.length ? rows.join() : "No rows"}</p>;
}

function show(load: () => Promise<string[]>) {
  const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
  render(<QueryClientProvider client={client}><LoadProblems /><Page load={load} /></QueryClientProvider>);
}

it("says a page's load failed even when the page only shows an empty list, and tries again", async () => {
  const load = vi.fn<() => Promise<string[]>>().mockRejectedValueOnce(new Error("Sample outage.")).mockResolvedValue(["Sample row"]);
  show(load);
  expect(await screen.findByText("Part of this page didn't load")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  expect(await screen.findByText("Sample row")).toBeTruthy();
  await waitFor(() => expect(screen.queryByText("Part of this page didn't load")).toBeNull());
});

it("leaves a setting that is not in place yet to the page that explains it", async () => {
  const load = vi.fn(async () => { throw Object.assign(new Error("Not set up yet."), {code: "functions/failed-precondition"}); });
  show(load);
  await waitFor(() => expect(load).toHaveBeenCalled());
  await new Promise((resolve) => setTimeout(resolve, 0));
  expect(screen.queryByText("Part of this page didn't load")).toBeNull();
});
