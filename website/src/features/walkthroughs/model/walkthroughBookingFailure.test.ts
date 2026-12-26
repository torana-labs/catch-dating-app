import type {scrubErrorEvent} from "@catch/web-config/errorReporting";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {isPrivateEventUpdatePath} from "../../../shared/analytics/privateRoutes";
import {walkthroughProblemFor, type WalkthroughProblem} from "./walkthroughModel";

type ErrorEvent = Parameters<typeof scrubErrorEvent>[0];
interface SentryModule {
  BrowserClient: new (options: object) => {eventFromException: (error: unknown) => PromiseLike<unknown>};
  defaultStackParser: unknown;
  makeFetchTransport: unknown;
}

const reporter = vi.hoisted(() => ({caught: vi.fn()}));
vi.mock("@catch/web-config/errorReporting", () => ({reportCaughtError: reporter.caught}));

// Sentry's real event building and the site's real beforeSend; only the
// client is stood in, so the test can call beforeSend and send nothing.
const sentry = vi.hoisted(() => ({options: null as null | {beforeSend: (event: ErrorEvent) => ErrorEvent | null},
  real: null as null | SentryModule}));
vi.mock("@sentry/browser", async (importOriginal) => {
  const real = await importOriginal<SentryModule>();
  sentry.real = real;
  return {...real,
    BrowserClient: vi.fn(function client(options) {sentry.options = options; return {init() {}};}),
    getCurrentScope: () => ({setClient() {}})};
});

/** A callable refusal as the Functions SDK throws it, with a number, a name and a manage link in its text and details. */
const refused = (code: string, reason?: string) => Object.assign(
  new Error(`Booking for Asha Rivera +919800000001 refused, see /start/walkthrough/manage/?booking=b-1#t=manage-token-secret`),
  {code, details: {...(reason ? {reason} : {}), managePath: "/start/walkthrough/manage/?booking=b-1"}});

beforeEach(() => {vi.resetModules(); reporter.caught.mockClear(); sentry.options = null;});
afterEach(() => window.history.replaceState(null, "", "/"));

async function load() {return import("./walkthroughBookingFailure");}

describe("which failures report, by fixed name only", () => {
  it("names a failure that is ours to fix by its call and the problem the page chose", async () => {
    const {walkthroughBookingFailureName} = await load();
    const name = (step: "slots" | "book", error: unknown) => walkthroughBookingFailureName(step, walkthroughProblemFor(error).problem);
    expect(name("book", refused("functions/resource-exhausted"))).toBe("booking book failed: rate_limited");
    expect(name("book", refused("functions/invalid-argument"))).toBe("booking book failed: invalid");
    expect(name("book", Object.assign(new Error("App Check token timed out"), {name: "AppCheckDeadlineError"}))).toBe("booking book failed: app_check");
    expect(name("book", new Error("Walkthrough booking is not configured for this build."))).toBe("booking book failed: not_configured");
    expect(name("book", refused("functions/unavailable"))).toBe("booking book failed: offline");
    expect(name("book", refused("functions/some-new-code"))).toBe("booking book failed: failed");
    expect(name("slots", new TypeError("Cannot read properties of undefined (reading '+919800000001')"))).toBe("booking slots failed: failed");
  });
  it("reports nothing for the booking's ordinary answers", async () => {
    const {walkthroughBookingFailureName, visitorBookingProblems} = await load();
    for (const problem of visitorBookingProblems) expect(walkthroughBookingFailureName("book", problem), problem).toBeNull();
    expect(walkthroughBookingFailureName("book", walkthroughProblemFor(refused("functions/failed-precondition", "slot_taken")).problem)).toBeNull();
    expect(walkthroughBookingFailureName("book", walkthroughProblemFor(refused("functions/unauthenticated")).problem)).toBeNull();
  });
  it("reports any failure to read the open slots, which has no ordinary refusal", async () => {
    const {walkthroughBookingFailureName} = await load();
    const all: WalkthroughProblem[] = ["offline", "app_check", "rate_limited", "failed", "booking_closed"];
    for (const problem of all) expect(walkthroughBookingFailureName("slots", problem)).toBe(`booking slots failed: ${problem}`);
  });
});

describe("what reaches the reporter", () => {
  it("is a new Error with only the fixed name: no original error as its cause, no number, name or link", async () => {
    const {reportWalkthroughBookingFailure} = await load();
    reportWalkthroughBookingFailure("book", walkthroughProblemFor(refused("functions/resource-exhausted")).problem);
    const [sent] = reporter.caught.mock.calls[0] as [Error];
    expect(sent.name).toBe("WalkthroughBookingFailure");
    expect(sent.message).toBe("booking book failed: rate_limited");
    expect(sent.cause).toBeUndefined();
    expect(Object.keys(sent)).toEqual(["name"]);
    expect(`${sent.message}\n${sent.stack}`).not.toMatch(/9800000001|Asha|manage|booking=|token/u);
  });
  it("sends each name once per page load, however often the visitor retries", async () => {
    const {reportWalkthroughBookingFailure} = await load();
    for (let i = 0; i < 5; i++) reportWalkthroughBookingFailure("book", "offline");
    reportWalkthroughBookingFailure("slots", "offline");
    reportWalkthroughBookingFailure("book", "slot_taken");
    expect(reporter.caught.mock.calls.map(([error]) => (error as Error).message)).toEqual([
      "booking book failed: offline", "booking slots failed: offline"]);
  });
});

describe("the event Sentry would send", () => {
  async function eventFor(path: string) {
    const {reportWalkthroughBookingFailure} = await load();
    reportWalkthroughBookingFailure("book", "app_check");
    const [sent] = reporter.caught.mock.calls[0] as [Error];
    // The site's real entry, which loads the Sentry chunk as the page does.
    const actual = await vi.importActual<typeof import("@catch/web-config/errorReporting")>("@catch/web-config/errorReporting");
    actual.startErrorReporting({dsn: "https://key@example.test/1", hosts: [window.location.hostname], isPrivatePath: isPrivateEventUpdatePath});
    await vi.waitFor(() => expect(sentry.options).not.toBeNull());
    const real = sentry.real!;
    const builder = new real.BrowserClient({dsn: "https://key@example.test/1", integrations: [],
      stackParser: real.defaultStackParser, transport: real.makeFetchTransport});
    const event = await builder.eventFromException(sent) as ErrorEvent;
    window.history.replaceState(null, "", path);
    return sentry.options!.beforeSend(event);
  }

  it("carries the fixed name, one exception, and the page without its query or hash", async () => {
    const event = await eventFor("/host/walkthrough/?phone=%2B919800000001#slot=2026-11-23");
    expect(event?.exception?.values).toHaveLength(1);
    expect(event?.exception?.values?.[0]).toMatchObject({type: "WalkthroughBookingFailure", value: "booking book failed: app_check"});
    expect(event?.request?.url).toBe(`${window.location.origin}/host/walkthrough/`);
    expect(JSON.stringify(event)).not.toMatch(/9800000001|phone=|slot=/u);
  });
});
