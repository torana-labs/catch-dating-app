import {act, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {beforeEach, describe, expect, it, vi} from "vitest";
import {walkthroughBookingCopy as copy} from "@content/walkthroughBooking";
import walkthroughPage from "@content/playbook/pages/host/walkthrough.json";
import type {PlaybookLeadForm} from "../../../content/playbook/playbookContract";
import {setMarketingConsent} from "../../../shared/analytics/analytics";
import {
  scriptedWalkthroughClient,
  walkthroughBookingFor,
  walkthroughFixtureBookingId,
  walkthroughFixturePhone,
  walkthroughRefusal,
} from "../../../stories/fixtures/walkthroughBooking";
import {provideWalkthroughDeps, type WalkthroughDeps} from "../model/walkthroughClientContext";
import {useWalkthroughBookingController, walkthroughFieldsOf} from "./useWalkthroughBookingController";

vi.mock("../../../shared/firebase/firebase", () => ({}));

// The error reporter's door; what it would send is pinned in walkthroughBookingFailure.test.ts.
const reporter = vi.hoisted(() => ({caught: vi.fn()}));
vi.mock("@catch/web-config/errorReporting", async (importOriginal) => ({
  ...await importOriginal<typeof import("@catch/web-config/errorReporting")>(), reportCaughtError: reporter.caught}));
const reported = () => reporter.caught.mock.calls.map(([error]) => `${(error as Error).name}: ${(error as Error).message}`);

/*
 * The site's real tag controller, allowed on the test host and made afresh
 * for each test, so what reaches Google and Meta is read from the commands
 * the tags queue, exactly as gtag.js and fbevents.js would receive them.
 */
const tags = vi.hoisted(() => ({current: null as unknown as Record<string, unknown>, make: null as unknown as () => Record<string, unknown>}));
vi.mock("../../../shared/analytics/adTags.ts", async (importOriginal) => {
  const original = await importOriginal<typeof import("../../../shared/analytics/adTags")>();
  let ids = 0;
  tags.make = () => original.createAdTags({hostAllowed: () => true, newId: () => `catch_1800000000000_fresh${++ids}`}) as never;
  tags.current = tags.make();
  return {...original, adTags: new Proxy({}, {get: (_, key) => tags.current[key as string]})};
});

type TagGlobals = {catchTagLayer?: ArrayLike<unknown>[]; fbq?: {queue: ArrayLike<unknown>[]}; _fbq?: unknown};
const tagGlobals = () => window as unknown as TagGlobals;
const google = () => (tagGlobals().catchTagLayer ?? []).map((entry) => Array.from(entry));
const meta = () => (tagGlobals().fbq?.queue ?? []).map((entry) => Array.from(entry));
const googleEvents = (name: string) => google().filter(([command, event]) => command === "event" && event === name);
const metaLeads = () => meta().filter(([command, , event]) => command === "trackSingle" && event === "Lead");

const form = walkthroughPage.sections.flatMap((section) => "leadForm" in section && section.leadForm ? [section.leadForm as PlaybookLeadForm] : [])[0]!;

function renderController(deps: WalkthroughDeps, which: PlaybookLeadForm = form) {
  return renderHook(() => useWalkthroughBookingController(which), {
    wrapper: ({children}: {children: ReactNode}) => <>{provideWalkthroughDeps(deps, children)}</>,
  });
}

async function readyToBook(result: ReturnType<typeof renderController>["result"]) {
  await waitFor(() => expect(result.current.stage.name).toBe("pick"));
  act(() => result.current.pickSlot("2026-11-23T05:00:00.000Z"));
  act(() => result.current.continueToDetails());
  act(() => {
    result.current.setAnswer("name")("  Asha   Rivera ");
    result.current.setAnswer("orgName")("Harbour Lane Studio");
    result.current.setAnswer("whatYouHost")("Pottery evenings");
  });
}

describe("walkthrough booking controller", () => {
  beforeEach(() => reporter.caught.mockClear());

  it("asks the page form's name, organisation and what you run, never its preferred time", () => {
    expect(walkthroughFieldsOf(form).map((field) => field.name)).toEqual(["name", "orgName", "whatYouHost"]);
    expect(walkthroughFieldsOf({...form, fields: [{name: "whatYouHost", label: "What you run"}]}).map((field) => field.name))
      .toEqual(["name", "whatYouHost"]);
  });

  it("opens the sign-in sheet for a signed-out visitor, then books once the number is confirmed", async () => {
    const scripted = scriptedWalkthroughClient({caller: null});
    const {result} = renderController({client: scripted.client, timeZone: null});
    await readyToBook(result);
    await act(() => result.current.submitDetails());
    expect(result.current.signIn).toBe(true);
    expect(scripted.calls.book).toHaveLength(0);
    scripted.signIn();
    await act(() => result.current.signedIn());
    expect(result.current.stage.name).toBe("done");
    expect(scripted.calls.book[0]).toMatchObject({name: "Asha Rivera", slotStartAt: "2026-11-23T05:00:00.000Z"});
    const stage = result.current.stage;
    expect(stage.name === "done" && stage.phone).toBe(walkthroughFixturePhone);
  });

  it("starts a fresh request once when the server says the request changed", async () => {
    const scripted = scriptedWalkthroughClient({book: [walkthroughRefusal("already-exists", "request_changed"), () => {
      throw walkthroughRefusal("unavailable");
    }]});
    const {result} = renderController({client: scripted.client, timeZone: null});
    await readyToBook(result);
    await act(() => result.current.submitDetails());
    expect(scripted.calls.book).toHaveLength(2);
    expect(scripted.calls.book[1].requestId).not.toBe(scripted.calls.book[0].requestId);
    expect(result.current.problem?.problem).toBe("offline");
    expect(reported()).toEqual(["WalkthroughBookingFailure: booking book failed: offline"]);
  });

  it("asks for the code again when the server does not see a verified number", async () => {
    const scripted = scriptedWalkthroughClient({book: [walkthroughRefusal("failed-precondition", "phone_unverified")]});
    const {result} = renderController({client: scripted.client, timeZone: null});
    await readyToBook(result);
    await act(() => result.current.submitDetails());
    expect(result.current.signIn).toBe(true);
    expect(result.current.problem?.problem).toBe("phone");
    expect(copy.problems.phone).toBeTruthy();
    expect(reported()).toEqual([]);
  });

  it("reports a booking refused for a reason that is ours to fix by its fixed name, and a taken time not at all", async () => {
    const scripted = scriptedWalkthroughClient({book: [
      walkthroughRefusal("failed-precondition", "slot_taken"),
      walkthroughRefusal("resource-exhausted"),
    ]});
    const {result} = renderController({client: scripted.client, timeZone: null});
    await readyToBook(result);
    await act(() => result.current.submitDetails());
    expect(result.current.notice).toBe(copy.problems.slotTaken);
    expect(reported()).toEqual([]);
    await readyToBook(result);
    await act(() => result.current.submitDetails());
    expect(result.current.problem?.problem).toBe("rate_limited");
    expect(reported()).toEqual(["WalkthroughBookingFailure: booking book failed: rate_limited"]);
    const [sent] = reporter.caught.mock.calls[0] as [Error];
    expect(sent.cause).toBeUndefined();
    expect(`${sent.message}\n${sent.stack}`).not.toMatch(/Asha|Harbour|Pottery|9800000001|resource-exhausted/u);
  });

  it("reports slots that can't be read, and still offers the request form", async () => {
    const scripted = scriptedWalkthroughClient({slots: [new TypeError("Failed to fetch")]});
    const {result} = renderController({client: scripted.client, timeZone: null});
    await waitFor(() => expect(result.current.stage).toEqual({name: "unavailable", reason: "loadFailed"}));
    expect(reported()).toEqual(["WalkthroughBookingFailure: booking slots failed: failed"]);
  });
});

describe("a booked walkthrough is a host lead", () => {
  beforeEach(() => {
    localStorage.clear();
    sessionStorage.clear();
    delete tagGlobals().catchTagLayer;
    delete tagGlobals().fbq;
    delete tagGlobals()._fbq;
    document.querySelectorAll("script").forEach((script) => script.remove());
    window.history.replaceState(null, "", "/host/walkthrough/");
    tags.current = tags.make();
  });

  async function bookWith(scripted: ReturnType<typeof scriptedWalkthroughClient>) {
    const rendered = renderController({client: scripted.client, timeZone: null});
    await readyToBook(rendered.result);
    await act(() => rendered.result.current.submitDetails());
    return rendered;
  }

  it("under marketing: one Lead and one Ads conversion keyed by the booking id, with the verified number and nothing else", async () => {
    setMarketingConsent("accepted");
    const {result} = await bookWith(scriptedWalkthroughClient());
    expect(result.current.stage.name).toBe("done");
    expect(metaLeads()).toHaveLength(1);
    const [, , , parameters, options] = metaLeads()[0];
    expect(parameters).toEqual({content_category: "host", lead_kind: "walkthrough"});
    expect(options).toEqual({eventID: walkthroughFixtureBookingId});
    expect(meta().filter(([command]) => command === "init").at(-1)?.[2]).toEqual({ph: walkthroughFixturePhone.slice(1)});
    expect(googleEvents("generate_lead")).toHaveLength(1);
    expect(googleEvents("generate_lead")[0][2]).toMatchObject({event_id: walkthroughFixtureBookingId, lead_kind: "walkthrough"});
    expect(googleEvents("conversion")).toHaveLength(1);
    expect(googleEvents("conversion")[0][2]).toMatchObject({transaction_id: walkthroughFixtureBookingId});
    // No name, organisation, answer or time reaches either tag.
    const sent = JSON.stringify([google(), meta()]);
    for (const typed of ["Asha", "Rivera", "Harbour Lane", "Pottery", "2026-11-23T05:00"]) expect(sent).not.toContain(typed);
  });

  it("under analytics only: Google Analytics' generate_lead, with no number, no Ads conversion and nothing to Meta", async () => {
    setMarketingConsent("analytics");
    await bookWith(scriptedWalkthroughClient());
    expect(googleEvents("generate_lead")).toHaveLength(1);
    expect(googleEvents("conversion")).toEqual([]);
    expect(google().filter(([command, key]) => command === "set" && key === "user_data")).toEqual([]);
    expect(tagGlobals().fbq).toBeUndefined();
  });

  it.each([["no choice", null], ["essential only", "essential"]] as const)("with %s: nothing to Google or Meta", async (_, choice) => {
    if (choice) setMarketingConsent(choice);
    const {result} = await bookWith(scriptedWalkthroughClient());
    expect(result.current.stage.name).toBe("done");
    expect(googleEvents("generate_lead")).toEqual([]);
    expect(tagGlobals().fbq).toBeUndefined();
  });

  it("goes by the choice the booking was sent under: withdrawn while it was on its way, nothing is sent", async () => {
    setMarketingConsent("accepted");
    const scripted = scriptedWalkthroughClient({book: [() => {
      setMarketingConsent("essential");
      return walkthroughBookingFor("2026-11-23T05:00:00.000Z");
    }]});
    const {result} = await bookWith(scripted);
    expect(result.current.stage.name).toBe("done");
    expect(googleEvents("generate_lead")).toEqual([]);
    expect(metaLeads()).toEqual([]);
  });

  it("is sent once for a booking that went through after a retry, and never for one that did not", async () => {
    setMarketingConsent("accepted");
    const scripted = scriptedWalkthroughClient({book: [walkthroughRefusal("unavailable"), walkthroughRefusal("already-exists", "request_changed"),
      () => walkthroughBookingFor("2026-11-23T05:00:00.000Z")]});
    const {result} = await bookWith(scripted);
    expect(result.current.problem?.problem).toBe("offline");
    expect(metaLeads()).toEqual([]);
    expect(googleEvents("generate_lead")).toEqual([]);
    await act(async () => result.current.retry());
    await waitFor(() => expect(result.current.stage.name).toBe("done"));
    expect(scripted.calls.book).toHaveLength(3);
    expect(metaLeads()).toHaveLength(1);
    expect(googleEvents("generate_lead")).toHaveLength(1);
    expect(googleEvents("conversion")).toHaveLength(1);
  });

  it("shows the booking as booked even if the tags throw", async () => {
    setMarketingConsent("accepted");
    tags.current = {...tags.make(), hostLead: () => {throw new Error("tag failure");}};
    const {result} = await bookWith(scriptedWalkthroughClient());
    expect(result.current.stage.name).toBe("done");
    expect(result.current.problem).toBeNull();
  });

  it("a second answer for the same booking is the same Lead, not a new one", async () => {
    setMarketingConsent("accepted");
    await bookWith(scriptedWalkthroughClient());
    await bookWith(scriptedWalkthroughClient({book: [{...walkthroughBookingFor("2026-11-23T05:00:00.000Z"), idempotentReplay: true}]}));
    expect(metaLeads()).toHaveLength(1);
    expect(googleEvents("generate_lead")).toHaveLength(1);
  });
});

describe("the booking's steps are lead form events, under the analytics choice only", () => {
  beforeEach(() => {
    localStorage.clear();
    sessionStorage.clear();
    delete tagGlobals().catchTagLayer;
    delete tagGlobals().fbq;
    delete tagGlobals()._fbq;
    delete (window as unknown as {dataLayer?: unknown}).dataLayer;
    document.querySelectorAll("script").forEach((script) => script.remove());
    window.history.replaceState(null, "", "/host/walkthrough/");
    tags.current = tags.make();
  });

  // Exactly what Google Analytics gets: the kind, the booking's own form id and the GA destination, nothing else.
  const stepParameters = {lead_kind: "walkthrough", form_id: "walkthrough_booking", send_to: expect.stringMatching(/^G-/u)};
  const steps = () => google().filter(([command, event]) => command === "event" && String(event).startsWith("lead_form_"))
    .map(([, event, parameters]) => [event, parameters]);
  const localSteps = () => ((window as unknown as {dataLayer?: {event?: unknown}[]}).dataLayer ?? [])
    .filter((entry) => String(entry.event).startsWith("lead_form_"));

  it("records the press that opens the sign-in sheet once, and the accepted booking, with nothing the visitor typed", async () => {
    setMarketingConsent("analytics");
    const scripted = scriptedWalkthroughClient({caller: null});
    const {result} = renderController({client: scripted.client, timeZone: null});
    await readyToBook(result);
    await act(() => result.current.submitDetails());
    expect(result.current.signIn).toBe(true);
    act(() => result.current.closeSignIn());
    await act(() => result.current.submitDetails());
    expect(steps()).toEqual([["lead_form_submitted", stepParameters]]);
    scripted.signIn();
    await act(() => result.current.signedIn());
    expect(result.current.stage.name).toBe("done");
    expect(steps().map(([event]) => event)).toEqual(["lead_form_submitted", "lead_form_succeeded"]);
    expect(steps()[1][1]).toEqual(stepParameters);
    const sent = JSON.stringify([google(), localSteps()]);
    for (const typed of ["Asha", "Rivera", "Harbour Lane", "Pottery", "2026-11-23T05:00", walkthroughFixturePhone.slice(3)]) {
      expect(sent).not.toContain(typed);
    }
  });

  it("is never an Ads or Meta conversion: under marketing the booking stays one Lead and one Ads conversion", async () => {
    setMarketingConsent("accepted");
    const rendered = renderController({client: scriptedWalkthroughClient().client, timeZone: null});
    await readyToBook(rendered.result);
    await act(() => rendered.result.current.submitDetails());
    expect(steps().map(([event]) => event)).toEqual(["lead_form_submitted", "lead_form_succeeded"]);
    expect(googleEvents("conversion")).toHaveLength(1);
    expect(googleEvents("conversion")[0][2]).toMatchObject({transaction_id: walkthroughFixtureBookingId});
    expect(metaLeads()).toHaveLength(1);
    expect(JSON.stringify(meta())).not.toContain("lead_form");
    // Both steps go to Google Analytics only, never to an Ads destination.
    for (const [, parameters] of steps()) expect(parameters).toEqual(stepParameters);
  });

  it.each([["no choice", null], ["essential only", "essential"]] as const)("with %s: no step is recorded anywhere", async (_, choice) => {
    if (choice) setMarketingConsent(choice);
    const rendered = renderController({client: scriptedWalkthroughClient().client, timeZone: null});
    await readyToBook(rendered.result);
    await act(() => rendered.result.current.submitDetails());
    expect(rendered.result.current.stage.name).toBe("done");
    expect(steps()).toEqual([]);
    expect(localSteps()).toEqual([]);
  });

  it("records nothing for details that don't pass, and no success for a booking that was refused", async () => {
    setMarketingConsent("analytics");
    const scripted = scriptedWalkthroughClient({book: [walkthroughRefusal("failed-precondition", "booking_closed")]});
    const {result} = renderController({client: scripted.client, timeZone: null});
    await waitFor(() => expect(result.current.stage.name).toBe("pick"));
    act(() => result.current.pickSlot("2026-11-23T05:00:00.000Z"));
    act(() => result.current.continueToDetails());
    await act(() => result.current.submitDetails());
    expect(steps()).toEqual([]);
    act(() => {
      result.current.setAnswer("name")("Asha Rivera");
      result.current.setAnswer("orgName")("Harbour Lane Studio");
      result.current.setAnswer("whatYouHost")("Pottery evenings");
    });
    await act(() => result.current.submitDetails());
    expect(result.current.stage).toEqual({name: "unavailable", reason: "bookingClosed"});
    expect(steps().map(([event]) => event)).toEqual(["lead_form_submitted"]);
  });
});
