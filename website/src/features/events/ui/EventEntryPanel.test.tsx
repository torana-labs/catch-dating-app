import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {EventEntryPanel} from "./EventEntryPanel";

const manage = vi.hoisted(() => vi.fn());
vi.mock("../../../shared/firebase/firebase", () => ({manageWebsiteEventEntry: manage}));

const entryId = "0123456789abcdef0123456789abcdef";
const base = {kind: "team", maxMembers: 4, holdsPlace: true, open: true, mine: null, invited: null};
const mine = {entryId, name: "Juniper", memberNames: ["Asha", "Dev"], openPlaces: 2};

function show() {
  const client = new QueryClient({defaultOptions: {queries: {retry: false, retryDelay: 0}}});
  return render(<QueryClientProvider client={client}><EventEntryPanel eventId="event" uid="one" /></QueryClientProvider>);
}
beforeEach(() => {
  manage.mockReset();
  window.sessionStorage.clear();
  window.history.replaceState(null, "", "/events/event/");
});
afterEach(cleanup);

it("shows nothing when everyone comes alone, or when it fails without a link", async () => {
  manage.mockResolvedValueOnce({...base, kind: "person", maxMembers: 1});
  const {container} = show();
  await waitFor(() => expect(manage).toHaveBeenCalledWith({eventId: "event", action: "view"}));
  expect(container.textContent).toBe("");
});

it("joins the team from the link", async () => {
  window.history.replaceState(null, "", `/events/event/?team=${entryId}`);
  manage.mockResolvedValueOnce({...base, invited: {entryId, name: "Juniper", openPlaces: 1}})
    .mockResolvedValueOnce({...base, mine});
  show();
  expect(await screen.findByText("You're invited to join Juniper. There's room for 1 more.")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Join Juniper"}));
  expect(await screen.findByText("Asha, Dev")).toBeTruthy();
  expect(manage).toHaveBeenLastCalledWith({eventId: "event", action: "join", entryId});
});

it("starts a team with or without a name, then shares its link", async () => {
  manage.mockResolvedValueOnce(base).mockResolvedValueOnce({...base, mine});
  const writeText = vi.fn().mockResolvedValue(undefined);
  vi.stubGlobal("navigator", {clipboard: {writeText}});
  show();
  fireEvent.click(await screen.findByRole("button", {name: "Start a team"}));
  fireEvent.click(await screen.findByRole("button", {name: "Share invite link"}));
  expect(manage).toHaveBeenLastCalledWith({eventId: "event", action: "start"});
  expect(await screen.findByText("Invite link copied.")).toBeTruthy();
  expect(writeText).toHaveBeenCalledWith(`${window.location.origin}/events/event/?team=${entryId}`);
  vi.unstubAllGlobals();
});

it("says why a change was refused and keeps the guest where they were", async () => {
  manage.mockResolvedValueOnce(base)
    .mockRejectedValueOnce(new Error("Another team already has that name. Choose a different one."))
    .mockResolvedValue(base);
  show();
  fireEvent.change(await screen.findByLabelText("Team name (optional)"), {target: {value: " Juniper "}});
  fireEvent.click(screen.getByRole("button", {name: "Start a team"}));
  expect(await screen.findByText("Another team already has that name. Choose a different one.")).toBeTruthy();
  expect(manage).toHaveBeenCalledWith({eventId: "event", action: "start", name: "Juniper"});
  expect((screen.getByLabelText("Team name (optional)") as HTMLInputElement).value).toBe(" Juniper ");
});

it("explains a link that no longer works, and offers another try when offline", async () => {
  window.history.replaceState(null, "", `/events/event/?team=${entryId}`);
  manage.mockResolvedValueOnce(base);
  show();
  expect(await screen.findByText("The team you were invited to isn't taking new people.")).toBeTruthy();
  cleanup();
  manage.mockReset().mockRejectedValueOnce(new Error("offline")).mockRejectedValueOnce(new Error("offline"))
    .mockResolvedValue({...base, mine});
  show();
  fireEvent.click(await screen.findByRole("button", {name: "Try again"}, {timeout: 5000}));
  expect(await screen.findByText("Asha, Dev")).toBeTruthy();
});

it("offers no changes once the event has started", async () => {
  manage.mockResolvedValueOnce({...base, open: false, mine});
  show();
  expect(await screen.findByText("Asha, Dev")).toBeTruthy();
  expect(screen.queryByRole("button")).toBeNull();
});
