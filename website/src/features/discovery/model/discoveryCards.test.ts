import {expect, it} from "vitest";
import {organizerGridItems, type DiscoveryOrganizerCardView} from "./discoveryCards";

it("shows the logo an organizer uploaded on its Explore card", () => {
  const card: DiscoveryOrganizerCardView = {
    key: "lantern", name: "Lantern Lane Runners", initials: "LL", color: "run", meta: "Runs · Bandra", subtitle: "Runs",
    logoUrl: "https://media.example.test/logo.jpg", monogramGround: "white", action: {kind: "none", label: ""},
  } as unknown as DiscoveryOrganizerCardView;
  expect(organizerGridItems([card])[0]).toMatchObject({initials: "LL", logoUrl: "https://media.example.test/logo.jpg"});
  expect(organizerGridItems([{...card, logoUrl: undefined}])[0].logoUrl).toBeUndefined();
});
