import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {beforeEach, expect, it, vi} from "vitest";
import {useEventEntryController} from "./useEventEntryController";

const manage = vi.hoisted(() => vi.fn());
vi.mock("../../../shared/firebase/firebase", () => ({manageWebsiteEventEntry: manage}));

const entryId = "0123456789abcdef0123456789abcdef";
const base = {kind: "team", maxMembers: 4, holdsPlace: true, open: true, mine: null, invited: null};
const mine = {entryId, name: "Juniper", memberNames: ["Asha"], openPlaces: 3};

function open() {
  const client = new QueryClient();
  const wrapper = ({children}: {children: ReactNode}) => <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  return renderHook(() => useEventEntryController("event", "one"), {wrapper});
}
beforeEach(() => {
  manage.mockReset();
  window.sessionStorage.clear();
  window.history.replaceState(null, "", "/events/event/");
});

it("asks about the linked team, and shows each answer without another read", async () => {
  window.history.replaceState(null, "", `/events/event/?team=${entryId}`);
  manage.mockResolvedValueOnce({...base, invited: {entryId, name: "Juniper", openPlaces: 3}})
    .mockResolvedValueOnce({...base, mine}).mockResolvedValueOnce(base);
  const {result} = open();
  await waitFor(() => expect(result.current.view?.invited?.name).toBe("Juniper"));
  expect(manage).toHaveBeenCalledWith({eventId: "event", action: "view", entryId});
  act(() => result.current.join(entryId));
  await waitFor(() => expect(result.current.view?.mine?.name).toBe("Juniper"));
  act(() => result.current.leave());
  await waitFor(() => expect(result.current.view?.mine).toBeNull());
  expect(manage.mock.calls.map(([payload]) => payload.action)).toEqual(["view", "join", "leave"]);
});

it("reads the team again after a refusal, because someone else may have changed it", async () => {
  manage.mockResolvedValueOnce(base).mockRejectedValueOnce(new Error("Juniper is full."))
    .mockResolvedValueOnce({...base, open: false});
  const {result} = open();
  await waitFor(() => expect(result.current.view).not.toBeNull());
  act(() => result.current.join(entryId));
  await waitFor(() => expect(result.current.message).toBe("Juniper is full."));
  await waitFor(() => expect(result.current.view?.open).toBe(false));
});

it("a dismissed share sheet says nothing", async () => {
  manage.mockResolvedValue({...base, mine});
  vi.stubGlobal("navigator", {share: vi.fn().mockRejectedValue(new DOMException("closed", "AbortError"))});
  const {result} = open();
  await act(() => result.current.invite(entryId, "Juniper"));
  expect(result.current.message).toBe("");
  vi.unstubAllGlobals();
});
