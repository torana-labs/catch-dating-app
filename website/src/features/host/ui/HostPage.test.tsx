import {act, cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {brand} from "@catch/brand";
import {appDownloadCopy, appLinkCopy} from "@content/appDownload";
import {founder, readyFounder} from "@content/founder";
import {hostLandingCopy as copy, hostNightFormats} from "@content/hostLanding";
import {hostFeeCalculatorCopy, hostPricingFacts} from "@content/pricing";
import type {CaptureSlots} from "../../../shared/media/captureSlot";
import {organizerFixtures, scriptedTryItClient} from "../../../stories/fixtures/tryItCommands";
import {provideTryItDeps} from "../../tryIt/controllers/useTryItToolController";
import {HostPage} from "./HostPage";
import {hostLandingHref, hostNightHref} from "../controllers/useHostLandingController";

vi.mock("../../../shared/firebase/firebase", () => ({getWebsiteAppCheckToken: vi.fn(async () => "site-token")}));

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  window.history.replaceState(null, "", "/");
});

// The page's capture slots, as the website manifest records them (the real
// bindings are checked against capture_manifest.json in marketingCaptures.test.tsx).
const slotIds = ["host-today", "host-create-first-event", "host-payments", "host-live-tablet", ...new Set(hostNightFormats.flatMap((format) => format.moments.map((moment) => moment.slot)))];
const marketingCaptures: CaptureSlots = Object.fromEntries(slotIds.map((id) => [id, {
  id, audience: "host", surface: id, device: "generic-phone", webPath: `/captures/${id}.png`, width: 804, height: 1748,
  alt: `Screen ${id}`, caption: `Caption ${id}`, walkthroughStep: "Run the night", pages: ["/host/"],
}]));

const renderPage = () => render(<HostPage captures={marketingCaptures} />);
const whatsappPrefix = `https://wa.me/${brand.support.whatsapp.replace(/\D/gu, "")}?text=`;
const typed = (href: string | null) => decodeURIComponent((href ?? "").split("?text=")[1] ?? "");

describe("host landing", {timeout: 20_000}, () => {
  it("renders the board's bands in order, under the site top bar and the page's own sections bar with the free trial", () => {
    const {container} = renderPage();
    const banner = within(screen.getByRole("banner"));
    expect(banner.getByRole("link", {name: brand.name}).getAttribute("href")).toBe("/");
    // A host page's primary action is the trial, never the guest app.
    expect(banner.getByRole("link", {name: copy.sections.start}).getAttribute("href")).toBe("#start");
    expect(banner.queryByRole("link", {name: /Get the app|Get notified/u})).toBeNull();
    // The site top bar opens pages, Pricing among them (/pricing/); the page's sections live in their own bar.
    const nav = within(screen.getByRole("navigation", {name: "Primary"}));
    expect(nav.getAllByRole("link").map((link) => link.getAttribute("href"))).toEqual(["/explore/", "/pricing/"]);
    expect(banner.getByRole("button", {name: "Resources"}).getAttribute("aria-expanded")).toBe("false");
    // The host header: the For hosts dropdown and WhatsApp before the free trial; the host footer.
    expect(banner.getByRole("button", {name: "For hosts"}).getAttribute("aria-expanded")).toBe("false");
    expect(banner.getByRole("link", {name: /WhatsApp/u}).getAttribute("href")).toMatch(/^https:\/\/wa\.me\//u);
    expect(within(screen.getByRole("navigation", {name: "Footer"})).getAllByRole("heading", {level: 2}).map((heading) => heading.textContent))
      .toEqual(["Product", "Hosts by format", "Get started", "Resources", brand.name]);
    const sections = within(screen.getByRole("navigation", {name: copy.sections.label, hidden: true}));
    const sectionLinks = sections.getAllByRole("link", {hidden: true}).map((link) => link.getAttribute("href"));
    expect(sectionLinks).toEqual(["#ways", "#night", "#pricing", "#faq", "#start"]);
    for (const href of sectionLinks) expect(container.querySelector(href!), href!).toBeTruthy();
    expect(sections.getByRole("link", {name: copy.sections.start, hidden: true}).getAttribute("href")).toBe("#start");
    const bands: string[] = [copy.ways.title, copy.ways.stagesTitle, copy.night.title, copy.switch.title, copy.noShow.title,
      copy.pricing.title, copy.talk.title, copy.refer.title, copy.faq.title, copy.start.title];
    const headings = screen.getAllByRole("heading", {level: 2}).map((heading) => heading.textContent ?? "");
    expect(headings.filter((heading) => bands.includes(heading))).toEqual(bands);
    expect(screen.getByRole("heading", {level: 1}).textContent).toBe(copy.hero.title);
    expect(screen.getByText(copy.footer.tagline)).toBeTruthy();
    expect(screen.getByRole("heading", {level: 2, name: copy.footer.helpTitle})).toBeTruthy();
  });

  it("states the trial terms a month and where ticket money goes in the hero, and links Catch Host's App Store and Google Play listings", () => {
    renderPage();
    const hero = within(screen.getByRole("region", {name: copy.hero.title}));
    expect(hero.getByText(copy.hero.terms)).toBeTruthy();
    expect(hero.getByText("Ticket money goes straight to your own Razorpay account. We never hold it.")).toBeTruthy();
    expect(copy.hero.terms).toContain(`${hostPricingFacts.cap} a month`);
    const apple = screen.getAllByRole("link", {name: "Download on the App Store"});
    expect(apple.map((link) => link.getAttribute("href"))).toEqual([brand.stores.host.ios]);
    expect(within(apple[0]).getByRole("img").getAttribute("src")).toBe("/assets/store-badges/app-store-download-on-the.svg");
    const play = screen.getAllByRole("link", {name: "Get it on Google Play"});
    expect(play.map((link) => link.getAttribute("href"))).toEqual([brand.stores.host.android]);
    expect(screen.queryByRole("button", {name: "Coming soon on Google Play"})).toBeNull();
  });

  it("opens on one field for an Instagram, with the free trial beside it and every other choice a text link", () => {
    renderPage();
    expect(copy.hero.title).toBe(`Most event tools stop at the ticket. ${brand.name} runs the night.`);
    const hero = within(screen.getByRole("region", {name: copy.hero.title}));
    expect(hero.getByRole("heading", {level: 2, name: "Paste your Instagram and see your page"})).toBeTruthy();
    expect(hero.getAllByRole("textbox")).toHaveLength(1);
    expect(hero.getByRole("link", {name: copy.hero.start}).getAttribute("href")).toBe("#start");
    expect(hero.getAllByRole("link")).toHaveLength(3);
  });

  it("hands the pasted Instagram to the page-from-link tool, which reads it in place", async () => {
    const client = scriptedTryItClient({"organizer.import-from-link": {preview: [organizerFixtures.previewed]}});
    render(provideTryItDeps({client, wait: async () => undefined}, <HostPage captures={marketingCaptures} />));
    const hero = within(screen.getByRole("region", {name: copy.hero.title}));
    fireEvent.change(hero.getByRole("textbox"), {target: {value: "@driftwoodbayrunners"}});
    fireEvent.click(hero.getByRole("button", {name: copy.hero.tryIt.submit}));
    expect(await hero.findByText(organizerFixtures.previewed.summary.headline)).toBeTruthy();
    expect(client.calls[0]).toMatchObject({commandId: "organizer.import-from-link", input: {link: "https://www.instagram.com/driftwoodbayrunners/"}});
  });

  it("keeps the founder's note off the page until their name and photo are supplied", () => {
    const {container} = renderPage();
    expect(container.querySelector("#founder") !== null).toBe(readyFounder(founder) !== null);
  });

  it("keeps the retired host routes' anchors on the bands that carry their content", () => {
    const {container} = renderPage();
    for (const id of ["features", "use-cases", "how-it-works", "night", "ways", "layers", "existing-tools", "compare", "pricing", "faq", "start", "apply"]) {
      expect(container.querySelector(`#${id}`), id).toBeTruthy();
    }
  });

  it("finds every host their page: each format card, chip and organization to its own page", () => {
    renderPage();
    const ways = within(screen.getByRole("region", {name: copy.ways.title}));
    expect(ways.getByText(copy.ways.kicker)).toBeTruthy();
    const hrefs = ways.getAllByRole("link").map((link) => link.getAttribute("href"));
    expect(hrefs).toEqual([...hostNightFormats.map((item) => item.page), ...copy.ways.chips.map((chip) => chip.href), ...copy.ways.organizations.map((item) => item.href)]);
    expect(ways.getByRole("link", {name: /Run and walk clubs/u}).textContent).toContain("For run clubs");
    // All fifteen organizer type pages, then weddings and programmes.
    expect(hrefs.filter((href) => href?.startsWith("/host/")).sort()).toEqual(["brands", "colleges", "communities", "creators", "facilities", "nightlife", "outdoors",
      "quiz-nights", "racket-sports", "run-clubs", "studios", "supper-clubs", "teams", "venues", "workshops"].map((type) => `/host/${type}/`));
    expect(within(ways.getByRole("list", {name: copy.ways.organizationsTitle})).getAllByRole("link").map((link) => link.getAttribute("href")))
      .toEqual(copy.ways.organizations.map((item) => item.href));
  });

  it("follows the night a link names, moment by moment", () => {
    renderPage();
    const timeline = within(screen.getByRole("list", {name: `${hostNightFormats[0].event}, moment by moment`}));
    expect(timeline.getByRole("button", {name: new RegExp(hostNightFormats[0].moments[0].title)}).getAttribute("aria-current")).toBe("step");
    expect(timeline.getByText(hostNightFormats[0].moments[0].body)).toBeTruthy();
    // A night's hash, from a link made before the cards opened their pages, picks its format.
    act(() => {
      window.history.replaceState(null, "", hostNightHref("courts"));
      window.dispatchEvent(new HashChangeEvent("hashchange"));
    });
    const courts = within(screen.getByRole("list", {name: "Pickleball Social, moment by moment"}));
    expect(courts.getByRole("button", {name: /Levels in, courts planned/u}).getAttribute("aria-current")).toBe("step");
    expect(screen.getByRole("radio", {name: "Pickleball"}).getAttribute("aria-checked")).toBe("true");
  });

  it("picks a format and a moment in the night band, and shows that moment's screen from the capture pipeline", () => {
    renderPage();
    const night = within(screen.getByRole("region", {name: copy.night.title}));
    expect(night.getByRole("img", {name: marketingCaptures["host-formats-pods"].alt})).toBeTruthy();
    fireEvent.click(night.getByRole("button", {name: /Nobody left on the road/u}));
    expect(night.getByRole("button", {name: /Nobody left on the road/u}).getAttribute("aria-current")).toBe("step");
    expect(night.getByRole("img", {name: marketingCaptures["host-groups-back-run"].alt})).toBeTruthy();
    fireEvent.click(night.getByRole("radio", {name: "Dinners"}));
    const dinner = within(screen.getByRole("list", {name: "Long Table Supper, moment by moment"}));
    expect(dinner.getByRole("button", {name: /Tables planned/u}).getAttribute("aria-current")).toBe("step");
  });

  it("names a screen for every moment of every night", () => {
    for (const format of hostNightFormats) {
      for (const moment of format.moments) expect(marketingCaptures[moment.slot], `${format.format} ${moment.slot}`).toBeTruthy();
    }
  });

  it("leads each way in to its band or to a person, from where the host is today", () => {
    renderPage();
    const stages = within(screen.getByRole("region", {name: copy.ways.stagesTitle}));
    expect(stages.getAllByRole("link").map((link) => link.getAttribute("href"))).toEqual(copy.ways.stages.map((stage) => hostLandingHref(stage.to)));
  });

  it("prices a month on the shared calculator: 5% after the trial, capped at ₹10,000, with worked examples", () => {
    renderPage();
    const pricing = within(screen.getByRole("region", {name: copy.pricing.title}));
    expect(pricing.getAllByText(hostPricingFacts.rate).length).toBeGreaterThan(0);
    for (const example of copy.pricing.examples) expect(pricing.getAllByText(example.value).length).toBeGreaterThan(0);
    expect(pricing.getAllByText("₹6,000").length).toBeGreaterThan(0);
    expect(pricing.getByText(hostFeeCalculatorCopy.trial)).toBeTruthy();
    fireEvent.change(pricing.getByRole("slider", {name: hostFeeCalculatorCopy.sales}), {target: {value: "300000"}});
    expect(pricing.getByText("₹10,000")).toBeTruthy();
    expect(pricing.getByText(hostFeeCalculatorCopy.capped)).toBeTruthy();
    expect(pricing.getByText("3.3%")).toBeTruthy();
    for (const label of copy.pricing.included) expect(pricing.getByText(label)).toBeTruthy();
    expect(pricing.getByText(copy.pricing.organizations)).toBeTruthy();
    expect(typed(pricing.getByRole("link", {name: copy.pricing.talk}).getAttribute("href"))).toBe(copy.pricing.talkMessage);
    expect(pricing.getByRole("link", {name: copy.pricing.full}).getAttribute("href")).toBe("/pricing/");
  });

  it("says what only Catch does in three tiles and leaves the full comparison to the pricing page", () => {
    renderPage();
    const band = within(screen.getByRole("region", {name: copy.switch.title}));
    expect(band.getAllByRole("heading", {level: 3}).map((heading) => heading.textContent)).toEqual(copy.switch.tiles.map((tile) => tile.title));
    expect(screen.queryByRole("table")).toBeNull();
    expect(band.getByRole("link", {name: copy.switch.compareLink}).getAttribute("href")).toBe("/pricing/#compare");
  });

  it("sends every person to WhatsApp, with the message already typed, and the walkthrough to its request page", () => {
    renderPage();
    const hero = within(screen.getByRole("region", {name: copy.hero.title}));
    const talk = hero.getByRole("link", {name: copy.hero.talk});
    expect(talk.getAttribute("href")!.startsWith(whatsappPrefix)).toBe(true);
    expect(talk.getAttribute("target")).toBe("_blank");
    expect(typed(talk.getAttribute("href"))).toContain("question about hosting");
    const walkthrough = hero.getByRole("link", {name: copy.hero.walkthrough});
    expect(walkthrough.getAttribute("href")).toBe("/host/walkthrough/");
    expect(walkthrough.getAttribute("target")).toBeNull();
    const ways = within(screen.getByRole("region", {name: copy.talk.title}));
    expect(ways.getAllByRole("link").map((link) => link.getAttribute("href")))
      .toEqual([...copy.talk.paths.map((path) => hostLandingHref(path.to)), "/playbooks/"]);
    expect(ways.getByText(/usually within an hour/u)).toBeTruthy();
    // The "see it" route shows the live console on the iPad.
    expect(ways.getByRole("img", {name: marketingCaptures["host-live-tablet"].alt})).toBeTruthy();
    const dock = within(screen.getByRole("group", {name: copy.dock.label}));
    expect(dock.getByRole("link", {name: copy.dock.start}).getAttribute("href")).toBe("#start");
    expect(dock.getByRole("link", {name: copy.dock.whatsapp}).getAttribute("href")!.startsWith(whatsappPrefix)).toBe(true);
  });

  it("keeps the phone bar away while one of the page's own trial buttons is on screen", () => {
    let see: (target: Element, isIntersecting: boolean) => void = () => undefined;
    vi.stubGlobal("IntersectionObserver", class {
      constructor(callback: (entries: {isIntersecting: boolean; target: Element}[]) => void) {
        see = (target, isIntersecting) => act(() => callback([{isIntersecting, target}]));
      }
      observe() { /* The test says what is on screen. */ }
      disconnect() { /* Nothing to stop. */ }
    });
    renderPage();
    const dock = screen.getByRole("group", {name: copy.dock.label, hidden: true});
    const own = within(screen.getByRole("region", {name: copy.hero.title})).getByRole("link", {name: copy.sections.start});
    expect(dock.hasAttribute("data-concealed")).toBe(true);
    see(own, true);
    expect(dock.hasAttribute("data-concealed")).toBe(true);
    see(own, false);
    expect(dock.hasAttribute("data-concealed")).toBe(false);
  });

  it("works out a year of empty places from the host's own four numbers, before the price", () => {
    renderPage();
    const tool = within(screen.getByRole("region", {name: copy.noShow.title}));
    const answer = () => tool.getByRole("status").textContent;
    expect(answer()).toBe("Empty places cost you₹1,92,000a year, from 32 empty places a month");
    fireEvent.change(tool.getByRole("textbox", {name: copy.noShow.fields.rate}), {target: {value: "10"}});
    expect(answer()).toContain("₹96,000");
    // A rate is a percentage: nothing over 100 counts, and an empty field costs nothing.
    fireEvent.change(tool.getByRole("textbox", {name: copy.noShow.fields.rate}), {target: {value: "250"}});
    expect((tool.getByRole("textbox", {name: copy.noShow.fields.rate}) as HTMLInputElement).value).toBe("100");
    fireEvent.change(tool.getByRole("textbox", {name: copy.noShow.fields.rate}), {target: {value: "25"}});
    // A free event has no ticket to lose, so it counts places.
    fireEvent.change(tool.getByRole("textbox", {name: copy.noShow.fields.price}), {target: {value: "0"}});
    expect(answer()).toContain(`${copy.noShow.free}480`);
    expect(tool.getByRole("link", {name: copy.noShow.full}).getAttribute("href")).toBe("/tools/no-show-calculator/");
  });

  it("offers a host introduction in the terms the referral page gives, and sends it there", () => {
    renderPage();
    const refer = within(screen.getByRole("region", {name: copy.refer.title}));
    expect(refer.getByText(copy.refer.lead)).toBeTruthy();
    expect(refer.getByRole("link", {name: copy.refer.action}).getAttribute("href")).toBe("/refer/");
  });

  it("closes with three steps, Catch Host's badges, a person and a link to Catch for weddings", () => {
    renderPage();
    const start = within(screen.getByRole("region", {name: copy.start.title}));
    expect(start.getByText(copy.start.steps[2].title)).toBeTruthy();
    expect(start.getByRole("link", {name: "Download on the App Store"}).getAttribute("href")).toBe(brand.stores.host.ios);
    expect(start.getByRole("link", {name: copy.start.personWhatsapp}).getAttribute("href")!.startsWith(whatsappPrefix)).toBe(true);
    expect(start.getByRole("link", {name: copy.start.weddings}).getAttribute("href")).toBe("/weddings/");
  });

  it("texts Catch Host's link from the start band, keeping its WhatsApp and walkthrough links, then shows the badges and QR", async () => {
    const posts: {requestKind: string; lead: {entry: string; sourcePage: string; appLink: unknown; consent: unknown}}[] = [];
    vi.stubGlobal("fetch", vi.fn(async (_input: RequestInfo | URL, init?: RequestInit) => {
      posts.push(JSON.parse(String(init?.body)));
      return new Response(JSON.stringify({ok: true, alreadyJoined: false, lead: {leadId: "0".repeat(64), requestKind: "app_link", isNew: true}}),
        {status: 200});
    }));
    window.history.replaceState(null, "", "/host/");
    renderPage();
    const start = within(screen.getByRole("region", {name: copy.start.title}));
    expect(start.getByRole("link", {name: copy.start.personWhatsapp}).getAttribute("href")!.startsWith(whatsappPrefix)).toBe(true);
    expect(start.getByRole("link", {name: copy.start.personWalkthrough}).getAttribute("href")).toBe("/host/walkthrough/");
    const form = within(start.getByRole("form", {name: appLinkCopy.submit}));
    expect(form.getByText(appLinkCopy.consent)).toBeTruthy();
    fireEvent.change(form.getByRole("textbox", {name: new RegExp(appLinkCopy.label, "u")}), {target: {value: "98765 43210"}});
    fireEvent.click(form.getByRole("button", {name: appLinkCopy.submit}));
    expect(await start.findByText(appLinkCopy.sent)).toBeTruthy();
    expect(start.getByRole("link", {name: "Download on the App Store"}).getAttribute("href")).toBe(brand.stores.host.ios);
    expect(start.getByRole("img", {name: appDownloadCopy.host.qrLabel})).toBeTruthy();
    expect(posts).toHaveLength(1);
    expect(posts[0]).toMatchObject({requestKind: "app_link", lead: {entry: appLinkCopy.formId, sourcePage: "/host/", appLink: {app: "host"},
      consent: {purpose: "leadFollowUp", version: appLinkCopy.consentVersion}}});
  });

  it("lets the reader pick a step and shows that step's Catch Host screen, with the people and weddings lines as sentences", () => {
    renderPage();
    const start = within(screen.getByRole("region", {name: copy.start.title}));
    const steps = start.getAllByRole("button", {pressed: false}).concat(start.getAllByRole("button", {pressed: true}))
      .filter((button) => copy.start.steps.some((step) => button.textContent?.includes(step.title)));
    expect(steps).toHaveLength(3);
    expect(start.getByRole("img", {name: "Screen host-today"})).toBeTruthy();
    fireEvent.click(start.getByRole("button", {name: new RegExp(copy.start.steps[1].title, "u")}));
    expect(start.getByRole("img", {name: "Screen host-create-first-event"})).toBeTruthy();
    expect(start.queryByRole("img", {name: "Screen host-today"})).toBeNull();
    expect(start.getByText(/Prefer a person\?/u).textContent).toBe(`Prefer a person? ${copy.start.personWhatsapp} or ${copy.start.personWalkthrough}.`);
    expect(start.getByRole("link", {name: copy.start.personWalkthrough}).getAttribute("href")).toBe("/host/walkthrough/");
  });

  it("answers the FAQ in place, trial and reminder questions included", () => {
    renderPage();
    const faq = within(screen.getByRole("region", {name: copy.faq.title}));
    for (const title of ["What does the free trial include?", "What happens when the trial ends?", "Do I need to talk to anyone to start?", "Do guests get a reminder before the event?"]) {
      expect(faq.getByText(title)).toBeTruthy();
    }
    expect(faq.getByText(copy.faq.items[0].title).closest("details")?.open).toBe(false);
    expect(faq.getByRole("link", {name: copy.faq.ask}).getAttribute("href")!.startsWith(whatsappPrefix)).toBe(true);
  });

  it("promises nothing the product does not do: no day-before reminder, no place count, no billing cycle (the owner's \"a month\")", () => {
    const {container} = renderPage();
    const text = container.textContent ?? "";
    expect(text).not.toMatch(/day before|places left|of 50\b/iu);
    expect(text).not.toMatch(/billing cycle|\bcycle\b/iu);
  });

  it("uses no dating language", () => {
    const {container} = renderPage();
    expect(container.textContent).not.toMatch(/\b(dating|singles?|matches|matching|romance)\b/iu);
  });
});
