import {describe, expect, it} from "vitest";
import {householdRsvpViewFixture} from "../../../stories/fixtures/householdRsvp";
import {programmeFixtures} from "../../../stories/fixtures/programmes";
import {programmeLinkCopy} from "../../../content/programmes";
import {itineraryOf, joinNames} from "./programmeItineraryModel";
import {incomingCarRows, roomIdCount, roomIdLinks, roomingListCsv} from "./programmeHotelHandoverModel";
import {programmeFormat, programmeMadeWith} from "./programmeBrandingModel";
import {programmeDaysToGo, programmeLinkFailure, programmeLinkScreen, programmeUploadProblem} from "./programmeLinkModel";

describe("programme link model", () => {
  it("sorts failed reads into invalid, expired and network", () => {
    expect(programmeLinkFailure({code: "functions/permission-denied"})).toBe("invalid");
    expect(programmeLinkFailure({code: "functions/unauthenticated"})).toBe("invalid");
    expect(programmeLinkFailure({code: "functions/deadline-exceeded"})).toBe("expired");
    expect(programmeLinkFailure(new Error("offline"))).toBe("network");
    expect(programmeLinkScreen({credential: null, view: undefined, pending: true, error: null}))
      .toEqual({kind: "unavailable", reason: "invalid"});
    // A failed refresh keeps the page it already has.
    expect(programmeLinkScreen({credential: {token: "t"}, view: 1, pending: false, error: new Error("x")}))
      .toEqual({kind: "ready", view: 1});
  });

  it("accepts photos and PDFs up to 10 MB", () => {
    expect(programmeUploadProblem(new File(["x"], "a.webp", {type: "image/webp"}))).toBeNull();
    expect(programmeUploadProblem(new File(["x"], "a.gif", {type: "image/gif"}))).toBe("wrongType");
    expect(programmeUploadProblem(new File([], "a.jpg", {type: "image/jpeg"}))).toBe("tooLarge");
  });

  it("builds the household's weekend from its own replies and journeys", () => {
    const itinerary = itineraryOf(householdRsvpViewFixture);
    expect(itinerary.functions.map((fn) => fn.name)).toEqual(["Reception"]);
    expect(itinerary.functions[0]).toMatchObject({maybe: false, venueName: "Grand Hall"});
    expect(itinerary.arrivals).toHaveLength(1);
    expect(itinerary.arrivals[0]).toMatchObject({flight: "AI 610", passengers: 2});
    expect(itinerary.departures).toEqual([]);
    expect(joinNames(["Neha", "Rohan", "Kiara"])).toBe("Neha, Rohan and Kiara");
  });

  it("gives the hotel only accepted ID photos, and a CSV without ID numbers", () => {
    const [ritu, mehra] = programmeFixtures.hotelHandover.rooms;
    expect(roomIdCount(mehra)).toEqual({accepted: 2, total: 2, tone: "success"});
    expect(roomIdCount(ritu).tone).toBe("warning");
    expect(roomIdLinks(ritu)).toEqual([]);
    expect(roomIdLinks(mehra).map((link) => link.href)).toEqual([
      "https://example.com/front-neha", "https://example.com/back-neha", "https://example.com/front-rohan"]);
    const csv = roomingListCsv(programmeFixtures.hotelHandover);
    expect(csv.split("\n")[0]).toBe("Room,Guest,Arrives,Leaves,ID");
    expect(csv).toContain("214,Neha Mehra,");
    // In the program's zone, whatever zone the desk's computer is in.
    expect(csv).toContain("8:23 AM");
    expect(csv).not.toContain("3307");
    expect(csv).not.toContain("https://");
  });

  it("shows the desk who is in each car and the rooms they need", () => {
    const [family, placeless] = incomingCarRows(programmeFixtures.hotelHandover.incomingCars, programmeFixtures.hotelHandover.timezone);
    expect(family.title).toBe("Neha Mehra, Rohan Mehra, Ritu Kapoor");
    expect(family.subtitle).toBe("Rooms 214, 118 · 3 people");
    expect(family.meta).toBe("RJ 27 TA 4471 · Innova · from Udaipur airport, gate 2");
    expect(family.left).toBe("Left 8:03 AM");
    expect(placeless.subtitle).toBe("No room yet · 2 people");
    expect(placeless.meta).toBe("RJ 27 TB 9012 · Sedan");
    const [neha, rohan] = programmeFixtures.hotelHandover.incomingCars[0].passengers;
    const [mixed] = incomingCarRows([{...programmeFixtures.hotelHandover.incomingCars[0], passengers: [neha, {...rohan, roomLabel: null}]}]);
    expect(mixed.subtitle).toBe("Room 214 · No room yet: Rohan Mehra · 3 people");
    const [unknown] = incomingCarRows([{...programmeFixtures.hotelHandover.incomingCars[0], passengers: []}]);
    expect([unknown.title, unknown.subtitle]).toEqual(["3 people", ""]);
  });

  it("paints in the planner's colour and credits them, else rani and Catch alone", () => {
    expect(programmeFormat(undefined)).toBe("nightsOut");
    expect(programmeFormat({color: "marigold", coverImagePath: null, creditLine: null})).toBe("dinner");
    expect(programmeFormat({color: "haldi", coverImagePath: null, creditLine: null})).toBe("run");
    expect(programmeMadeWith(undefined)).toBe(programmeLinkCopy.madeWith);
    expect(programmeMadeWith(programmeFixtures.family.branding)).toBe(programmeLinkCopy.madeWithCredit("Meher Shah Weddings"));
  });

  it("counts the days to go in the programme's zone", () => {
    const {serverTimeMillis, startsAtMillis, timezone} = programmeFixtures.family;
    expect(programmeDaysToGo(serverTimeMillis, startsAtMillis, timezone)).toBe(45);
    expect(programmeDaysToGo(startsAtMillis, startsAtMillis, timezone)).toBe(0);
    expect(programmeDaysToGo(0, 1, "Not/AZone")).toBeNull();
  });
});
