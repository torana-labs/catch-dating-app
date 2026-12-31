import {expect, it} from "vitest";
import {isPrivatePageRewrite, privatePageForPath, privatePageIds, privatePageKey, privatePageRewrite} from "./privatePages";

it("learns only which page a private link opens", () => {
  for (const [path, page] of Object.entries({
    "/f/secret-token/": "public_form", "/rsvp/abc/": "household_rsvp", "/join/abc": "event_runtime",
    "/judge/event/": "event_judging", "/screen/event/secret-token/": "event_screen",
    "/booking/event/": "event_booking", "/event-update/abc/": "event_assistance", "/rehearse/abc/": "event_rehearsal",
    "/invite/abc/": "event_invite", "/demo/abc/": "sales_demo", "/itinerary/signed.token/": "programme_itinerary",
    "/ids/signed.token/": "programme_ids", "/hotel/signed.token/": "programme_hotel", "/trip/signed.token/": "programme_trip",
    "/runsheet/signed.token/": "programme_runsheet", "/hampers/signed.token/": "programme_hampers",
    "/family/signed.token/": "programme_family",
  })) {
    expect(privatePageForPath(path), path).toBe(page);
    // A cut-off or lengthened link stays on its private page rather than reaching a public reader.
    const first = `/${path.split("/")[1]}`;
    for (const variant of [first, `${first}/`, `${path}/extra/`]) expect(privatePageForPath(variant), variant).toBe(page);
  }
});

it("takes a page at one address without the addresses around it", () => {
  for (const [path, page] of Object.entries({
    "/offer": "event_offer", "/account": "account", "/host/home": "host_home", "/host/billing": "host_billing", "/host/agents": "host_agents", "/host/drafts": "host_drafts",
    "/host/events/review": "event_review", "/agents/connect": "agent_connect", "/start/walkthrough/manage": "walkthrough_manage",
  })) {
    expect(privatePageForPath(path)).toBe(page);
    expect(privatePageForPath(`${path}/`)).toBe(page);
    expect(privatePageForPath(`${path}/more/`)).toBeNull();
    const above = path.slice(0, path.lastIndexOf("/"));
    expect(privatePageForPath(`${above}/`)).toBeNull();
  }
  for (const path of ["/", "/host/", "/hotels/", "/accounts/", "/event_offer/", "/constructor/", "/private-page/offer/"]) {
    expect(privatePageForPath(path), path).toBeNull();
  }
});

it("rewrites to the page's name and recognizes only that address as its own", () => {
  expect(new Set(privatePageIds).size).toBe(privatePageIds.length);
  for (const page of privatePageIds) {
    expect(privatePageRewrite(page)).toBe(`/private-page/${page}`);
    expect(isPrivatePageRewrite(privatePageRewrite(page))).toBe(true);
  }
  for (const path of ["/", "/f/token/", "/private-pages/f/", "/private-pagex", "/host/"]) expect(isPrivatePageRewrite(path)).toBe(false);
});

it("gives the wedding links one shared name", () => {
  expect(new Set(privatePageIds.filter((id) => id.startsWith("programme_")).map(privatePageKey))).toEqual(new Set(["programme_link"]));
  expect(privatePageKey("public_form")).toBe("public_form");
});
