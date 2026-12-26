import {brand} from "@catch/brand";
import {CatchButton, CatchField} from "@catch/web-ui";
import {act, cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {renderToString} from "react-dom/server";
import {useState, type ReactNode} from "react";
import {useParams} from "react-router";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";

const faults = vi.hoisted(() => ({
  failures: 0, hostname: "localhost", loads: vi.fn(), submit: vi.fn(), offer: vi.fn(), household: vi.fn(), wedding: vi.fn(),
  assistance: vi.fn(),
}));

function Form() {
  const {publicFormId} = useParams();
  const [answer, setAnswer] = useState("");
  return <><h1>Form {publicFormId}</h1>
    <CatchField recipe="input" id="form-answer" title="Your answer" value={answer} onChanged={(value) => setAnswer(value)} />
    <CatchButton label="Submit answer" onPressed={() => faults.submit(answer)} /></>;
}
vi.mock("../../features/forms/ui/PublicFormPage", () => ({
  get PublicFormPage() {
    faults.loads();
    if (faults.failures-- > 0) throw new Error("Synthetic chunk failure");
    return Form;
  },
}));
vi.mock("../../features/eventOffers/ui/EventOfferPage", () => ({
  EventOfferPage: ({credential}: {credential: unknown}) => {
    faults.offer(credential, window.location.href);
    return <h1>Offer</h1>;
  },
}));
vi.mock("../../features/householdRsvp/ui/HouseholdRsvpPage", () => ({
  HouseholdRsvpPage: ({credential}: {credential: unknown}) => {faults.household(credential); return <h1>Reply</h1>;},
}));
vi.mock("../../features/programmes/ui/ProgrammeDriverTripPage", () => ({
  ProgrammeDriverTripPage: ({credential}: {credential: unknown}) => {faults.wedding(credential); return <h1>Trip</h1>;},
}));
vi.mock("../../features/eventAssistance/ui/EventAssistancePage", () => ({
  EventAssistancePage: ({credential}: {credential: unknown}) => {faults.assistance(credential); return <h1>Update</h1>;},
}));
vi.mock("../../features/notFound/ui/NotFoundPage", () => ({NotFoundPage: () => <h1>Not here</h1>}));
vi.mock("../../features/marketing/ui/MarketingConsentBanner", () => ({MarketingConsentBanner: () => <p>Privacy choices</p>}));
vi.mock("../usePageLifecycle", async (importOriginal) => ({
  ...await importOriginal<typeof import("../usePageLifecycle")>(), useMarketingAnalytics: vi.fn(),
}));
vi.mock("../CustomFormDomainGate", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../CustomFormDomainGate")>();
  return {...actual,
    isCatchWebsiteHost: () => actual.isCatchWebsiteHost(faults.hostname),
    CustomFormDomainGate: ({children}: {children: ReactNode}) =>
      <actual.CustomFormDomainGate hostname={faults.hostname}>{children}</actual.CustomFormDomainGate>,
  };
});

beforeEach(() => {
  vi.resetModules();
  Object.assign(faults, {failures: 0, hostname: "localhost"});
  vi.spyOn(console, "error").mockImplementation(() => undefined);
  vi.stubGlobal("fetch", vi.fn().mockResolvedValue({ok: false}));
});
afterEach(() => { cleanup(); vi.unstubAllGlobals(); });

const title = `Organizer form | ${brand.name}`;
async function open(path: string) {
  window.history.replaceState({}, "", path);
  const {PrivatePage} = await import("./PrivatePage");
  return render(<PrivatePage title={title} />);
}
async function visit(path: string) {
  await act(async () => {
    window.history.pushState({}, "", path);
    window.dispatchEvent(new PopStateEvent("popstate"));
  });
}

describe("what the server draws", () => {
  it("is the loading state alone, the same for every address", async () => {
    const {PrivatePage} = await import("./PrivatePage");
    window.history.replaceState({}, "", "/f/first-link/");
    const first = renderToString(<PrivatePage title={title} />);
    window.history.replaceState({}, "", `/offer/#${"a".repeat(43)}`);
    expect(renderToString(<PrivatePage title={title} />)).toBe(first);
    expect(first).toContain("Opening the page");
    expect(first).toContain(`<title>${title}</title>`);
    expect(faults.loads).not.toHaveBeenCalled();
  });
});

describe("reading a private address in the browser", () => {
  const token = "t".repeat(43);

  it("takes an offer's token out of the address before the offer draws", async () => {
    await open(`/offer/#${token}`);
    await screen.findByRole("heading", {name: "Offer"});
    expect(faults.offer.mock.calls[0]).toEqual([expect.objectContaining({token}), `${window.location.origin}/offer/`]);
    // Next marks its own history entries; a kept mark would let it put the token back.
    expect(window.history.state).not.toHaveProperty("__NA", true);
    // A second offer opened in the same tab replaces the first.
    const second = "u".repeat(43);
    await visit(`/offer/#${second}`);
    await waitFor(() => expect(faults.offer).toHaveBeenLastCalledWith(expect.objectContaining({token: second}), expect.anything()));
    expect(window.location.hash).toBe("");
  });

  it("gives a link page its credential only when the link is whole", async () => {
    await open(`/trip/${token}.${token}/`);
    await screen.findByRole("heading", {name: "Trip"});
    expect(faults.wedding).toHaveBeenLastCalledWith({token: `${token}.${token}`});
    await visit("/trip/short/");
    await waitFor(() => expect(faults.wedding).toHaveBeenLastCalledWith(null));
    await visit("/rsvp/short/");
    await screen.findByRole("heading", {name: "Reply"});
    expect(faults.household).toHaveBeenLastCalledWith(null);
    await visit(`/event-update/${"0".repeat(32)}/#${token}`);
    await screen.findByRole("heading", {name: "Update"});
    expect(faults.assistance.mock.lastCall?.[0]).toMatchObject({linkId: "0".repeat(32)});
  });

  it("says a cut-off or lengthened link is not here", async () => {
    await open("/join/run/extra/");
    await screen.findByRole("heading", {name: "Not here"});
    // Still a private address, so no banner that offers measurement.
    expect(screen.queryByText("Privacy choices")).toBeNull();
    expect(document.title).not.toMatch(/not found/iu);
    cleanup();
    await open("/join");
    await screen.findByText("Privacy choices");
    // The title the page was built with gives way too, whichever is written last.
    expect([...document.querySelectorAll("title")].at(-1)?.textContent).toMatch(/not found/iu);
    expect(document.title).toMatch(/not found/iu);
    expect(document.querySelector('meta[name="robots"]')?.getAttribute("content")).toBe("noindex, nofollow");
  });
});

describe("a page whose code did not arrive", () => {
  it("opens on a deliberate retry without submitting, and keeps edits through an address change", async () => {
    faults.failures = 1;
    await open("/f/public-a?embed=1");
    fireEvent.click(await screen.findByRole("button", {name: "Try again"}));
    fireEvent.change(await screen.findByLabelText("Your answer"), {target: {value: "Retained answer"}});
    await visit("/f/public-a?embed=1&step=2");
    expect((screen.getByLabelText("Your answer") as HTMLInputElement).value).toBe("Retained answer");
    expect(faults.submit).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", {name: "Submit answer"}));
    expect(faults.submit).toHaveBeenCalledExactlyOnceWith("Retained answer");
    expect(faults.loads).toHaveBeenCalledTimes(2);
  });

  it("stops offering a retry after the second failure", async () => {
    faults.failures = 2;
    await open("/f/public-a/");
    fireEvent.click(await screen.findByRole("button", {name: "Try again"}));
    await screen.findByText("This page is still unavailable. Please try again later.");
    expect(screen.queryByRole("button", {name: "Try again"})).toBeNull();
    expect(screen.getByRole("button", {name: `Return to ${brand.name}`})).not.toBeNull();
  });
});

describe("an organizer's own form domain", () => {
  it("opens only its bound form and shows no way to the marketing site", async () => {
    faults.failures = 1; faults.hostname = "apply.client.example";
    vi.stubGlobal("fetch", vi.fn().mockResolvedValue({ok: true,
      json: async () => ({hostname: faults.hostname, publicFormId: "public-a"})}));
    await open("/f/another-form");
    const retry = await screen.findByRole("button", {name: "Try again"});
    expect(window.location.pathname).toBe("/f/public-a");
    expect(screen.queryByRole("button", {name: `Return to ${brand.name}`})).toBeNull();
    fireEvent.click(retry);
    await screen.findByRole("heading", {name: "Form public-a"});
    await visit("/privacy/");
    await waitFor(() => expect(window.location.pathname).toBe("/f/public-a"));
    expect(screen.queryByRole("heading", {name: "Not here"})).toBeNull();
  });

  it("shows nothing but its refusal on an unknown or revoked domain", async () => {
    faults.hostname = "apply.client.example"; faults.failures = 1;
    await open("/f/another-form");
    await screen.findByRole("heading", {name: "This form is unavailable"});
    expect(screen.queryByRole("alert")).toBeNull();
    expect(screen.queryByRole("button", {name: `Return to ${brand.name}`})).toBeNull();
    expect(faults.loads).not.toHaveBeenCalled();
    expect(faults.submit).not.toHaveBeenCalled();
  });
});
