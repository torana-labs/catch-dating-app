import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, renderHook, waitFor} from "@testing-library/react";
import type {PropsWithChildren} from "react";
import {expect, it, vi} from "vitest";
import {publicEventListingsContext} from "../../features/organizers/controllers/usePublicEventListingsController";
import type {DirectoryOrganizer} from "../../features/organizers/model/types";
import {useClaimFlowController} from "../../features/claims/controllers/useClaimFlowController";
import {directoryOrganizerOf} from "../../stories/fixtures/directoryOrganizers";
import {hostListings} from "../../stories/fixtures/hostListings";
vi.mock("../../shared/analytics/analytics", () => ({trackMarketingEvent: vi.fn(), trackCatchAcquisitionEvent: vi.fn()}));

/** The claim search over a directory the test can replace, as the live refresh does. */
function claimOver(selected: DirectoryOrganizer, urlState: "pendingClaim" | null) {
  let directory: DirectoryOrganizer[] = [selected];
  const client = new QueryClient();
  function Wrapper({children}: PropsWithChildren) {
    return <QueryClientProvider client={client}>
      <publicEventListingsContext.Provider value={{listings: [], phase: "ready", directory}}>{children}</publicEventListingsContext.Provider>
    </QueryClientProvider>;
  }
  const hook = renderHook(() => useClaimFlowController({listing: selected,
    lookup: selected.organizerId, requestId: null, urlState}), {wrapper: Wrapper});
  return {...hook, refresh: (next: DirectoryOrganizer[]) => {directory = next; hook.rerender();}};
}

it("claim discovery uses the current directory and withdrawal clears the selection", async () => {
  const listing = {...directoryOrganizerOf(hostListings[0]), name: "Current directory organizer"};
  const {result, refresh} = claimOver(listing, null);
  expect(result.current.searchResults.map(item => item.name)).toEqual([listing.name]);
  act(() => result.current.setQuery("Current"));
  refresh([]);
  await waitFor(() => expect(result.current.listing).toBeNull());
  expect(result.current.searchResults).toEqual([]);
  expect(result.current.query).toBe("Current");
});

it("a listing in review stays selected when the directory loads, so a code can still prove it", () => {
  const pending = directoryOrganizerOf(hostListings[0], "inReview");
  const {result, refresh} = claimOver(pending, "pendingClaim");
  refresh([{...pending}]);
  expect(result.current.listing?.organizerId).toBe(pending.organizerId);
  expect(result.current.searchResults, "a listing in review isn't offered to anyone searching").toEqual([]);
});

it("a page someone claims while it is chosen is let go", async () => {
  const listing = directoryOrganizerOf(hostListings[0]);
  const {result, refresh} = claimOver(listing, null);
  refresh([{...listing, claimStatus: "owned"}]);
  await waitFor(() => expect(result.current.listing).toBeNull());
});
