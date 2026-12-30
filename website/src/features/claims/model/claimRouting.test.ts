import {describe, expect, it} from "vitest";
import {directoryOrganizerOf} from "../../../stories/fixtures/directoryOrganizers";
import {hostListings} from "../../../stories/fixtures/hostListings";
import type {DirectoryOrganizer} from "../../organizers/model/types";
import {claimRouteStateForLocation} from "./claimRouting";

const listed = (claimStatus: DirectoryOrganizer["claimStatus"] = "open"): DirectoryOrganizer => ({
  ...directoryOrganizerOf(hostListings[0], claimStatus),
  organizerId: "listing-1", slug: "sunday-table", path: "/organizers/sunday-table/",
  legacyPaths: ["/organizers/mumbai/sunday-table/"],
});
const stateFor = (organizer: DirectoryOrganizer, lookup: string) =>
  claimRouteStateForLocation({pathname: "/claim/", search: `?listing=${encodeURIComponent(lookup)}`}, [organizer]);

describe("claim routing", () => {
  it.each([["open", null], ["inReview", "pendingClaim"], ["owned", "alreadyClaimed"], ["closed", "claimUnavailable"]] as const)(
    "a page whose claim is %s reads as %s", (claimStatus, urlState) => {
      expect(stateFor(listed(claimStatus), "listing-1").urlState).toBe(urlState);
    });

  it.each(["listing-1", "sunday-table", "/organizers/sunday-table/", "/organizers/mumbai/sunday-table/"])(
    "finds the page a link names by %s", (lookup) => {
      expect(stateFor(listed(), lookup).listing?.organizerId).toBe("listing-1");
    });

  it("reads the page from the address, and a named route first", () => {
    const at = (routeListing?: string) =>
      claimRouteStateForLocation({pathname: "/claim/sunday-table/", search: ""}, [listed()], routeListing);
    expect(at().listing?.organizerId).toBe("listing-1");
    expect(at("missing")).toMatchObject({lookup: "missing", listing: null, urlState: "notFound"});
  });

  it("does not let query parameters forge a pending claim state", () => {
    const route = claimRouteStateForLocation(
      {pathname: "/claim/", search: "?listing=listing-1&claimStatus=pending&requestId=forged"}, [listed("closed")]);
    expect(route.requestId).toBe("forged");
    expect(route.urlState).toBe("claimUnavailable");
  });

  it("has no link state without a link", () => {
    expect(claimRouteStateForLocation({pathname: "/claim/", search: ""}, [listed()]))
      .toMatchObject({lookup: null, listing: null, urlState: null});
  });
});
