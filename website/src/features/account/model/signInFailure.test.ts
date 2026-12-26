import type {scrubErrorEvent} from "@catch/web-config/errorReporting";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {isPrivateEventUpdatePath} from "../../../shared/analytics/privateRoutes";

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

const failed = (code: string) => Object.assign(new Error(`Firebase: Error (${code}) for +919800000001 code 123456`), {code});

beforeEach(() => {vi.resetModules(); reporter.caught.mockClear(); sentry.options = null;});
afterEach(() => window.history.replaceState(null, "", "/"));

async function load() {return import("./signInFailure");}

describe("which failures report, by fixed name only", () => {
  it("names a failure that is ours to fix by its step and code", async () => {
    const {signInFailureName} = await load();
    expect(signInFailureName("send-code", failed("auth/captcha-check-failed"))).toBe("sign-in send-code failed: auth/captcha-check-failed");
    expect(signInFailureName("verify", failed("auth/network-request-failed"))).toBe("sign-in verify failed: auth/network-request-failed");
  });
  it("reads a code the SDK made from the server's sentence, trailing dot and all, as the listed name", async () => {
    const {signInFailureName} = await load();
    expect(signInFailureName("send-code", failed("auth/firebase-app-check-token-is-invalid."))).toBe("sign-in send-code failed: auth/firebase-app-check-token-is-invalid");
    expect(signInFailureName("send-code", failed("auth/error-code:-39"))).toBe("sign-in send-code failed: auth/error-code:-39");
    expect(signInFailureName("verify", failed("auth/invalid-verification-code."))).toBeNull();
    expect(signInFailureName("send-code", failed("auth/not-on-the-list."))).toBe("sign-in send-code failed: auth-other");
  });
  it("folds any other Firebase code into one name, never echoing it", async () => {
    const {signInFailureName} = await load();
    expect(signInFailureName("send-code", failed("auth/some-new-code-+919800000001"))).toBe("sign-in send-code failed: auth-other");
  });
  it("reports nothing for the visitor's own mistakes or the account boundary's plain refusals", async () => {
    const {signInFailureName, visitorAuthCodes} = await load();
    for (const code of visitorAuthCodes) expect(signInFailureName("verify", failed(code)), code).toBeNull();
    expect(signInFailureName("send-code", new Error("Use the phone already linked to this account, or recover the intended account before continuing."))).toBeNull();
  });
  it("names a build with no Firebase configuration, and anything unexpected", async () => {
    const {signInFailureName} = await load();
    expect(signInFailureName("send-code", new Error("Account verification is not configured for this build."))).toBe("sign-in send-code failed: not-configured");
    expect(signInFailureName("send-code", new TypeError("Cannot read properties of undefined (reading '+919800000001')"))).toBe("sign-in send-code failed: unexpected");
    expect(signInFailureName("verify", "a string thrown")).toBe("sign-in verify failed: unexpected");
  });
});

describe("what reaches the reporter", () => {
  it("is a new Error with only the fixed name: no original error as its cause, no number or code", async () => {
    const {reportSignInFailure} = await load();
    reportSignInFailure("send-code", failed("auth/too-many-requests"));
    const [sent] = reporter.caught.mock.calls[0] as [Error];
    expect(sent.name).toBe("SignInFailure");
    expect(sent.message).toBe("sign-in send-code failed: auth/too-many-requests");
    expect(sent.cause).toBeUndefined();
    expect(Object.keys(sent)).toEqual(["name"]);
    expect(`${sent.message}\n${sent.stack}`).not.toMatch(/9800000001|123456|Firebase: Error/u);
  });
  it("sends each name once per page load, however often the visitor retries", async () => {
    const {reportSignInFailure} = await load();
    for (let i = 0; i < 5; i++) reportSignInFailure("send-code", failed("auth/too-many-requests"));
    reportSignInFailure("verify", failed("auth/too-many-requests"));
    reportSignInFailure("send-code", failed("auth/invalid-verification-code"));
    expect(reporter.caught.mock.calls.map(([error]) => (error as Error).message)).toEqual([
      "sign-in send-code failed: auth/too-many-requests", "sign-in verify failed: auth/too-many-requests"]);
  });
});

describe("the event Sentry would send", () => {
  async function eventFor(path: string) {
    const {reportSignInFailure} = await load();
    reportSignInFailure("verify", failed("auth/internal-error"));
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
    const event = await eventFor("/host/walkthrough/?phone=%2B919800000001#code=123456");
    expect(event?.exception?.values).toHaveLength(1);
    expect(event?.exception?.values?.[0]).toMatchObject({type: "SignInFailure", value: "sign-in verify failed: auth/internal-error"});
    expect(event?.request?.url).toBe(`${window.location.origin}/host/walkthrough/`);
    expect(JSON.stringify(event)).not.toMatch(/9800000001|123456|phone=|code=/u);
  });
  it("is never sent from the manage page, whose address names the booking and carries its token", async () => {
    expect(await eventFor("/start/walkthrough/manage/?booking=b-1#t=manage-token-secret")).toBeNull();
  });
});
