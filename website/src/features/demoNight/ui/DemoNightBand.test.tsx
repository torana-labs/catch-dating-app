import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render as renderInto, screen, waitFor} from "@testing-library/react";
import {StrictMode} from "react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {demoNightCopy as copy, demoNights} from "@content/demoNight";
import {tryItCopy} from "@content/tryIt";
import {demoNightSession} from "../../../stories/fixtures/demoNight";
import {fixtureRehearsalUrl, nightPlanFixtures} from "../../../stories/fixtures/nightPlanCommands";
import {fixtureOrganizerId, scriptedTryItClient} from "../../../stories/fixtures/tryItCommands";
import {provideDemoNightDeps, type DemoNightDeps} from "../controllers/useDemoNightController";
import {DemoNightBand} from "./DemoNightBand";

vi.mock("../../../shared/firebase/firebase", () => ({getWebsiteAppCheckToken: vi.fn(async () => "site-token")}));
vi.mock("../../../shared/site/siteTracking", () => ({slugForTracking: (value: string) => value, trackSiteCtaClick: vi.fn()}));

afterEach(cleanup);

/** StrictMode mounts the band twice, as in development, so a double start would show. */
function render(deps: DemoNightDeps): void {
  renderInto(<StrictMode><QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
    {provideDemoNightDeps(deps, <DemoNightBand ground="paper" id="now" startHref="/host/start/" title="Pick a night and run it." />)}
  </QueryClientProvider></StrictMode>);
}

const sessionId = "demoSession0001";
const planned = () => scriptedTryItClient({"night.plan": {preview: [nightPlanFixtures.previewed]}});

describe("demo nights", () => {
  it("offers a quiz, a run and a supper", () => {
    render({client: planned()});
    expect(demoNights.map((night) => night.format)).toEqual(["quiz", "run", "dinner"]);
    for (const night of demoNights) expect(screen.getByRole("button", {name: night.action})).toBeTruthy();
    expect(screen.getByText(copy.first)).toBeTruthy();
  });

  it("starts a practice session with sample guests from one tap when the phone is confirmed", async () => {
    const client = planned();
    const start = vi.fn(async () => ({sessionId, guestUrl: fixtureRehearsalUrl}));
    render({client, start, read: async () => demoNightSession({step: 1})});
    fireEvent.click(screen.getByRole("button", {name: "Start the quiz"}));
    expect(await screen.findByRole("img", {name: copy.desk.qr})).toBeTruthy();
    expect(client.calls).toHaveLength(1);
    expect(client.calls[0]).toMatchObject({commandId: "night.plan", mode: "preview", input: {format: "quiz", guestCount: 40}});
    expect(start).toHaveBeenCalledTimes(1);
    expect(start).toHaveBeenCalledWith(expect.objectContaining({organizerId: fixtureOrganizerId, sourceEventId: null,
      guestSource: "simulated", startImmediately: true}));
    expect(screen.getByRole("link", {name: new RegExp(copy.desk.open, "u")}).getAttribute("href")).toBe(fixtureRehearsalUrl);
    expect(await screen.findByText("Guests arrive")).toBeTruthy();
    expect(screen.getByText("1 of 4 guests checked in")).toBeTruthy();
  });

  it("asks a new visitor for a name, a city and their phone first", async () => {
    render({client: scriptedTryItClient({}, null)});
    fireEvent.click(screen.getByRole("button", {name: "Start the run"}));
    expect(await screen.findByRole("form", {name: tryItCopy.account.title})).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: tryItCopy.account.continueWithPhone}));
    expect(await screen.findByText(tryItCopy.account.brandRequired)).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: copy.back}));
    expect(screen.getByRole("button", {name: "Start the supper"})).toBeTruthy();
  });

  it("moves the night on from the room's current revision, and ends it at the last moment", async () => {
    let state = demoNightSession({step: 6, revision: 9, help: 1});
    const control = vi.fn(async (payload: {action: string}) => {
      state = payload.action === "complete" ? demoNightSession({step: 8, revision: 11, status: "complete"}) : demoNightSession({step: 7, revision: 10});
      return state;
    });
    render({client: planned(), start: async () => ({sessionId, guestUrl: fixtureRehearsalUrl}), read: async () => state, control});
    fireEvent.click(screen.getByRole("button", {name: "Start the supper"}));
    expect(await screen.findByText(copy.desk.help.one)).toBeTruthy();
    // A guest acted since the last read: the move still names the revision the room has now.
    state = demoNightSession({step: 6, revision: 12});
    fireEvent.click(screen.getByRole("button", {name: copy.desk.next}));
    fireEvent.click(await screen.findByRole("button", {name: copy.desk.end}));
    expect(await screen.findByText(copy.done.title)).toBeTruthy();
    expect(control.mock.calls.map(([payload]) => payload)).toEqual([
      expect.objectContaining({sessionId, action: "advance", expectedRevision: 12, clientActionId: expect.stringMatching(/^demo_[0-9a-f]{32}$/u)}),
      expect.objectContaining({sessionId, action: "complete", expectedRevision: 10}),
    ]);
    expect(screen.getByRole("link", {name: copy.done.start}).getAttribute("href")).toBe("/host/start/");
  });

  it("says why a night did not start, and tries the start again without planning again", async () => {
    const client = planned();
    const start = vi.fn<NonNullable<DemoNightDeps["start"]>>()
      .mockRejectedValueOnce({code: "functions/resource-exhausted"})
      .mockResolvedValue({sessionId, guestUrl: fixtureRehearsalUrl});
    render({client, start, read: async () => demoNightSession({step: 1})});
    fireEvent.click(screen.getByRole("button", {name: "Start the quiz"}));
    expect(await screen.findByText(copy.problems.rate_limited)).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: tryItCopy.problem.retry}));
    await waitFor(() => expect(screen.getByRole("img", {name: copy.desk.qr})).toBeTruthy());
    expect(client.calls).toHaveLength(1);
  });
});
