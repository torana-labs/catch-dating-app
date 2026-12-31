import {act, cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {brand} from "@catch/brand";
import {afterEach, beforeAll, describe, expect, it, vi} from "vitest";
import {citiesPageCopy} from "@content/citiesPage";
import {nightPlanTryItCopy} from "@content/nightPlanTryIt";
import {websiteCities} from "@content/markets";
import {playbookCopy} from "@content/playbook/playbookCopy";
import {whatsappChatCopy} from "@content/site";
import {websiteLeadCopy} from "@content/websiteLead";
import {loadPlaybookPage, resolvePlaybookPage} from "../model/playbookPages";
import {PlaybookPage} from "./PlaybookPage";
import {playbookStructuredData} from "../model/playbookStructuredData";
import {playbookTryItTool} from "../../tryIt/model/tryItModel";
import fs from "node:fs";
import path from "node:path";
import {WebsiteQueryProvider} from "../../../shared/query/queryClient";
import type {CaptureSlots} from "../../../shared/media/captureSlot";
import {walkthroughBookingCopy} from "@content/walkthroughBooking";
import {provideWalkthroughDeps} from "../../walkthroughs/model/walkthroughClientContext";
import {FoundingPlacesProvider} from "../../marketing/controllers/useFoundingPlaces";
import {rememberCityChoice} from "../../marketing/model/cityChoice";
import {foundingPlacesFixture} from "../../../stories/fixtures/foundingPlaces";
import {scriptedWalkthroughClient, walkthroughNoSlots} from "../../../stories/fixtures/walkthroughBooking";
import {loadDynamicParts} from "../../../stories/fixtures/nextDynamic";

beforeAll(loadDynamicParts);

vi.mock("../../../shared/firebase/firebase", () => ({getWebsiteAppCheckToken: vi.fn(async () => "site-token")}));

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const page = (await loadPlaybookPage(resolvePlaybookPage("/host/run-clubs/")!))!;
const captures = {};
// The website's capture records, as the app shell bundles them.
const marketingCaptures: CaptureSlots = Object.fromEntries(
  (JSON.parse(fs.readFileSync(path.resolve(__dirname, "../../../../public/assets/app-screenshots/manifest.json"), "utf8")) as
    {captures: CaptureSlots[string][]}).captures.map((capture) => [capture.id, capture]),
);

describe("playbook page", () => {
  it("draws the run-clubs page: the host header with its breadcrumb, one h1, each band in order, and the site footer", () => {
    render(<PlaybookPage captures={captures} page={page} />);
    expect(screen.getByRole("banner")).toBeTruthy();
    expect(screen.getAllByRole("heading", {level: 1}).map((heading) => heading.textContent)).toEqual([page.sections[0].type === "hero" ? page.sections[0].title : ""]);
    const headings = screen.getAllByRole("heading", {level: 2}).map((heading) => heading.textContent);
    for (const title of ["Running is the easy part.", "From Thursday’s sign-ups to next Sunday.", "What to look for in a run club app.", "What run club leads ask us.", "Your next run, without the thread."]) {
      expect(headings).toContain(title);
    }
    expect(screen.getByRole("navigation", {name: /breadcrumb/iu})).toBeTruthy();
    expect(screen.getByRole("contentinfo")).toBeTruthy();
  });

  it("floats the hero's real cut-outs over its screen, with no caption under the phone", () => {
    render(<PlaybookPage captures={marketingCaptures} page={page} />);
    const hero = document.getElementById("top")!;
    expect(hero.querySelector("figcaption")).toBeNull();
    expect(within(hero).queryByText(marketingCaptures["host-formats-pods"].caption)).toBeNull();
    const cutouts = [...hero.querySelectorAll("[aria-hidden='true'] li img")].map((image) => image.getAttribute("src"));
    expect(cutouts).toEqual(["host-formats-pods-chatty", "host-formats-pods-needs-pod"].map((id) => marketingCaptures[id].webPath));
  });

  it("draws no cut-out that is not a fragment of the hero's own screen", () => {
    const stray = {...marketingCaptures, "host-formats-pods-chatty": {...marketingCaptures["host-formats-pods-chatty"], fragmentOf: "host-people"}};
    render(<PlaybookPage captures={stray} page={page} />);
    expect(document.getElementById("top")!.querySelectorAll("[aria-hidden='true'] li img")).toHaveLength(1);
  });

  it("sends the trial to /host/start/, and WhatsApp to a typed chat in a new tab", () => {
    render(<PlaybookPage captures={captures} page={page} />);
    const hero = within(document.getElementById("top")!);
    expect(hero.getByRole("link", {name: "Start free trial"}).getAttribute("href")).toBe("/host/start/");
    const whatsapp = hero.getByRole("link", {name: "Talk to us on WhatsApp"});
    expect(whatsapp.getAttribute("href")).toMatch(/^https:\/\/wa\.me\/\d+\?text=/u);
    expect(whatsapp.getAttribute("target")).toBe("_blank");
    expect(screen.getAllByText(playbookCopy.whatsappReply, {exact: false}).length).toBeGreaterThan(0);
  });

  it("shows no lead form while its kind's slot is empty, and the slot's form once filled", () => {
    const {unmount} = render(<PlaybookPage captures={captures} leadForms={{}} page={page} />);
    expect(screen.queryByText("Send me the guide")).toBeNull();
    unmount();
    render(<PlaybookPage captures={captures} leadForms={{guide: ({form}) => <span>{form.submitLabel}</span>}} page={page} />);
    expect(screen.getByText("Send me the guide")).toBeTruthy();
  });

  it("sends the run club setup guide request from the closing band, beside the trial, and retries the same request", async () => {
    const posts: {requestKind: string; lead: {requestId: string; entry: string; guide: unknown; consent: unknown}}[] = [];
    const answers = [
      new Response(JSON.stringify({error: "Unavailable"}), {status: 503}),
      new Response(JSON.stringify({ok: true, alreadyJoined: false, lead: {leadId: "0".repeat(64), requestKind: "guide", isNew: true}}), {status: 200}),
    ];
    vi.stubGlobal("fetch", vi.fn(async (_input: RequestInfo | URL, init?: RequestInit) => {
      posts.push(JSON.parse(String(init?.body)));
      return answers.shift()!;
    }));
    render(<PlaybookPage captures={captures} page={page} />);
    const band = within(document.getElementById("start")!);
    expect(band.getByText("Start the free trial and read the run club guide. Or leave your number, and a person from our team will send it to you on WhatsApp.")).toBeTruthy();
    expect(band.getByRole("link", {name: "Start free trial"})).toBeTruthy();
    expect(band.getByRole("link", {name: "Read the run club guide"}).getAttribute("href")).toBe("/playbooks/run-club/");
    const form = within(band.getByRole("form", {name: "Send me the guide"}));
    expect(form.getByText(playbookCopy.leadForm.consent)).toBeTruthy();

    fireEvent.click(form.getByRole("button", {name: "Send me the guide"}));
    expect(await form.findByText(websiteLeadCopy.problems.invalid_phone)).toBeTruthy();
    expect(posts).toHaveLength(0);

    fireEvent.change(form.getByRole("textbox", {name: /Your WhatsApp number/u}), {target: {value: "98765 43210"}});
    fireEvent.click(form.getByRole("button", {name: "Send me the guide"}));
    expect(await band.findByText(websiteLeadCopy.problems.failed)).toBeTruthy();
    fireEvent.click(form.getByRole("button", {name: playbookCopy.leadForm.retry}));
    expect(await band.findByText(playbookCopy.leadForm.sent.guide)).toBeTruthy();
    expect(band.queryByRole("form", {name: "Send me the guide"})).toBeNull();

    expect(posts).toHaveLength(2);
    expect(posts[1].lead.requestId).toBe(posts[0].lead.requestId);
    expect(posts[0]).toMatchObject({requestKind: "guide", lead: {entry: "run_club_setup_guide", guide: {format: "run_club"},
      consent: {purpose: "leadFollowUp", version: playbookCopy.leadForm.consentVersion}}});
  });

  it("draws a band whose form renders without a duplicate WhatsApp action: the venues list-your-space split and closing band", async () => {
    const venues = (await loadPlaybookPage(resolvePlaybookPage("/host/venues/")!))!;
    render(<PlaybookPage captures={captures} page={venues} />);
    for (const [id, submit] of [["list-your-space", "List my space"], ["start", "Message me"]]) {
      const band = within(document.getElementById(id)!);
      expect(band.getByRole("form", {name: submit})).toBeTruthy();
      const chats = band.queryAllByRole("link").filter((link) => /^https:\/\/wa\.me\//u.test(link.getAttribute("href") ?? ""));
      expect(chats).toEqual([]);
    }
  });

  it("books a walkthrough with the slot picker while times are open", async () => {
    const walkthrough = (await loadPlaybookPage(resolvePlaybookPage("/host/walkthrough/")!))!;
    render(<>{provideWalkthroughDeps({client: scriptedWalkthroughClient().client, timeZone: null},
      <PlaybookPage captures={captures} page={walkthrough} />)}</>);
    expect(await screen.findByRole("heading", {name: walkthroughBookingCopy.title})).toBeTruthy();
    expect(screen.getByRole("radiogroup", {name: walkthroughBookingCopy.day})).toBeTruthy();
    expect(screen.queryByRole("form", {name: "Book my walkthrough"})).toBeNull();
  });

  it("asks for a walkthrough on its request page when no time is open: the minimal header with WhatsApp beside it, and a walkthrough lead", async () => {
    const walkthrough = (await loadPlaybookPage(resolvePlaybookPage("/host/walkthrough/")!))!;
    const posts: {requestKind: string; fullName: string; lead: {entry: string; walkthrough: unknown}}[] = [];
    vi.stubGlobal("fetch", vi.fn(async (_input: RequestInfo | URL, init?: RequestInit) => {
      posts.push(JSON.parse(String(init?.body)));
      return new Response(JSON.stringify({ok: true, alreadyJoined: false, lead: {leadId: "0".repeat(64), requestKind: "walkthrough", isNew: true}}), {status: 200});
    }));
    render(<>{provideWalkthroughDeps({client: scriptedWalkthroughClient({slots: [walkthroughNoSlots]}).client},
      <PlaybookPage captures={captures} page={walkthrough} />)}</>);
    expect(screen.getByRole("heading", {level: 1}).textContent).toBe("Book a 15-minute walkthrough.");
    expect(screen.queryByRole("navigation", {name: /breadcrumb/iu})).toBeNull();
    expect(within(screen.getByRole("banner")).getByRole("link", {name: "WhatsApp us"}).getAttribute("href")).toMatch(/^https:\/\/wa\.me\/\d+\?text=/u);
    expect(await screen.findByText(walkthroughBookingCopy.problems.noSlots)).toBeTruthy();
    const form = within(screen.getByRole("form", {name: "Book my walkthrough"}));
    fireEvent.click(form.getByRole("button", {name: "Book my walkthrough"}));
    expect(await form.findByText(playbookCopy.leadForm.required.preferredTime)).toBeTruthy();
    expect(posts).toHaveLength(0);
    for (const [name, value] of [[/Your name/u, "Asha Rao"], [/Organization/u, "Sunday Runners"], [/What you run/u, "A run club, three chapters"],
      [/A weekday time/u, "Tue 4pm"], [/Mobile number/u, "98765 43210"]] as const) {
      fireEvent.change(form.getByRole("textbox", {name}), {target: {value}});
    }
    fireEvent.click(form.getByRole("button", {name: "Book my walkthrough"}));
    expect(await screen.findByText(playbookCopy.leadForm.sent.walkthrough)).toBeTruthy();
    expect(posts).toHaveLength(1);
    expect(posts[0]).toMatchObject({requestKind: "walkthrough", fullName: "Asha Rao", lead: {entry: "walkthrough_request",
      walkthrough: {preferredTime: "Tue 4pm", organisation: "Sunday Runners", whatYouRun: "A run club, three chapters"}}});
  });

  // One case per page: each renders a whole page, and four in one test outran the time limit on a busy CI runner.
  it.each(["/host/run-clubs/", "/host/brands/", "/host/demo/", "/how-it-works/"])(
    "sends every walkthrough action on %s to the request page, not WhatsApp", async (path) => {
      const host = (await loadPlaybookPage(resolvePlaybookPage(path)!))!;
      render(<PlaybookPage captures={captures} page={host} />);
      const main = within(screen.getByRole("main"));
      const walkthroughs = main.getAllByRole("link", {name: /walkthrough/iu});
      expect(walkthroughs.length, path).toBeGreaterThan(0);
      for (const link of walkthroughs) expect(link.getAttribute("href"), path).toBe("/host/walkthrough/");
    });

  it("draws About's cities band from the market catalog: an open city links its page, the rest the launch notice", async () => {
    const about = (await loadPlaybookPage(resolvePlaybookPage("/about/")!))!;
    render(<PlaybookPage captures={captures} page={about} />);
    const band = within(document.getElementById("where")!);
    const listed = websiteCities.filter((city) => city.status !== "paused");
    expect(band.getAllByRole("heading", {level: 3}).map((heading) => heading.textContent)).toEqual(listed.map((city) => city.label));
    for (const city of listed) {
      const live = city.status === "live";
      const links = band.getAllByRole("link", {name: live ? citiesPageCopy.seeWhatsOn : citiesPageCopy.getNotified});
      expect(links.map((link) => link.getAttribute("href"))).toContain(live ? `/${city.slug}/` : `/?city=${city.slug}#whats-on`);
    }
  });

  it("starts the trial on its own page: the store badges under the headline, then the link by text, and the walkthrough last", async () => {
    const start = (await loadPlaybookPage(resolvePlaybookPage("/host/start/")!))!;
    render(<WebsiteQueryProvider><PlaybookPage captures={captures} page={start} /></WebsiteQueryProvider>);
    const headline = screen.getByRole("heading", {level: 1});
    expect(headline.textContent).toBe("Start your free trial.");
    expect(screen.queryByRole("navigation", {name: /breadcrumb/iu})).toBeNull();
    const band = within(document.getElementById("start")!);
    const store = band.getByRole("link", {name: "Download on the App Store"});
    expect(store.getAttribute("href")).toMatch(/^https:\/\/apps\.apple\.com\//u);
    const walkthrough = within(screen.getByRole("main")).getByRole("link", {name: "Book a 15-minute walkthrough"});
    expect(walkthrough.getAttribute("href")).toBe("/host/walkthrough/");
    const order = [headline, store, band.getByRole("button", {name: "Text me the link"}), walkthrough];
    for (let index = 1; index < order.length; index++) {
      expect(order[index - 1].compareDocumentPosition(order[index]) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    }
    // One QR code, in the badges' place on wide pages only.
    expect(screen.getAllByRole("img", {name: /QR code/u})).toHaveLength(1);
    expect(store.closest("[data-phone-only]")).not.toBeNull();
  });

  it("says when free events and paid tickets can start", async () => {
    const start = (await loadPlaybookPage(resolvePlaybookPage("/host/start/")!))!;
    render(<WebsiteQueryProvider><PlaybookPage captures={captures} page={start} /></WebsiteQueryProvider>);
    expect(screen.getByText(/^Free events can go live tonight\. Paid tickets start once Razorpay approves you, usually in 1 to 2 working days/u)).toBeTruthy();
  });

  it("leads the trial page with the free days while founding places are open", async () => {
    const start = (await loadPlaybookPage(resolvePlaybookPage("/host/start/")!))!;
    render(<FoundingPlacesProvider value={foundingPlacesFixture}><WebsiteQueryProvider><PlaybookPage captures={captures} page={start} /></WebsiteQueryProvider></FoundingPlacesProvider>);
    expect(screen.getByRole("heading", {level: 1}).textContent).toBe("Start your 90 days free.");
    expect(within(document.getElementById("start")!).getByText("Founding hosts in Mumbai")).toBeTruthy();
  });

  it("texts the host app link from the start page's store badges, then shows the link with the badges and QR still there", async () => {
    const start = (await loadPlaybookPage(resolvePlaybookPage("/host/start/")!))!;
    const posts: {requestKind: string; fullName?: string; lead: {entry: string; sourcePage: string; appLink: unknown; consent: unknown}}[] = [];
    vi.stubGlobal("fetch", vi.fn(async (_input: RequestInfo | URL, init?: RequestInit) => {
      posts.push(JSON.parse(String(init?.body)));
      return new Response(JSON.stringify({ok: true, alreadyJoined: false, lead: {leadId: "0".repeat(64), requestKind: "app_link", isNew: true}}),
        {status: 200});
    }));
    window.history.replaceState(null, "", "/host/start/");
    render(<WebsiteQueryProvider><PlaybookPage captures={captures} page={start} /></WebsiteQueryProvider>);
    const band = within(document.getElementById("start")!);
    const form = within(band.getByRole("form", {name: "Text me the link"}));
    // The short line the other phone captures use, with the privacy policy linked, and nothing more.
    expect(form.getByText(`On WhatsApp, from ${brand.name}.`)).toBeTruthy();
    expect(form.getByRole("link", {name: playbookCopy.leadForm.privacy}).getAttribute("href")).toBe("/privacy/");
    expect(form.queryByText(playbookCopy.leadForm.consent)).toBeNull();
    // The form is the band's way to get the link: no WhatsApp button beside it, only the wide pages' QR line.
    const chats = band.queryAllByRole("link").filter((link) => /^https:\/\/wa\.me\//u.test(link.getAttribute("href") ?? ""));
    expect(chats).toHaveLength(1);

    fireEvent.change(form.getByRole("textbox", {name: /Your WhatsApp number/u}), {target: {value: "98765 43210"}});
    fireEvent.click(form.getByRole("button", {name: "Text me the link"}));
    expect(await band.findByText("Here’s the link. We’ll also send it to you on WhatsApp.")).toBeTruthy();
    expect(band.queryByRole("form", {name: "Text me the link"})).toBeNull();
    expect(band.getByRole("link", {name: "Download on the App Store"})).toBeTruthy();
    expect(band.getByRole("img", {name: /QR code that opens/u})).toBeTruthy();

    expect(posts).toHaveLength(1);
    expect(posts[0]).toMatchObject({requestKind: "app_link", lead: {entry: "host_app_link", sourcePage: "/host/start/", appLink: {app: "host"},
      consent: {purpose: "leadFollowUp", version: "app-link-whatsapp-v1"}}});
    expect(posts[0]).not.toHaveProperty("fullName");
  });

  it("draws a product page's live bands only: no try-it band or button, and the host footer", async () => {
    const event = (await loadPlaybookPage(resolvePlaybookPage("/product/running-the-event/")!))!;
    render(<PlaybookPage captures={captures} page={event} />);
    expect(screen.getByRole("heading", {level: 1}).textContent).toBe("Everything behind the scenes, on one screen.");
    expect(document.getElementById("try")).toBeNull();
    expect(document.getElementById("start-try")).toBeNull();
    expect(document.getElementById("safety")).toBeNull();
    expect(screen.queryByRole("link", {name: "Get your door ready"})).toBeNull();
    expect(screen.queryByText(/mutual/iu)).toBeNull();
    const footer = within(screen.getByRole("contentinfo"));
    expect(footer.getByRole("link", {name: "The room"}).getAttribute("href")).toBe("/product/the-room/");
    expect(footer.getByRole("link", {name: "Running the event"}).getAttribute("href")).toBe("/product/running-the-event/");
    expect(footer.getByRole("link", {name: "Forms"}).getAttribute("href")).toBe("/product/forms/");
    expect(footer.getByRole("link", {name: "Report or remove a listing"}).getAttribute("href")).toBe("/listings/request/");
    expect(footer.getByRole("button", {name: /privacy choices/iu})).toBeTruthy();
    const faq = (playbookStructuredData(event, "/product/running-the-event/", "https://example.test") as {"@graph": {"@type": string; mainEntity?: unknown[]}[]})["@graph"]
      .find((node) => node["@type"] === "FAQPage")!;
    expect(faq.mainEntity).toHaveLength(6);
  });

  it("draws The room's plan-a-night band, the hero button to it and its closing band, while unbuilt missions stay out", async () => {
    const room = (await loadPlaybookPage(resolvePlaybookPage("/product/the-room/")!))!;
    render(<PlaybookPage captures={captures} page={room} />);
    const band = document.getElementById("try");
    expect(band).not.toBeNull();
    expect(screen.getByRole("link", {name: "Plan your first hello"}).getAttribute("href")).toBe("#try");
    expect(within(document.getElementById("start")!).getByRole("link", {name: "Plan my night"}).getAttribute("href")).toBe("#try");
    expect(document.getElementById("start-try")).toBeNull();
    expect(document.getElementById("first-hello-missions")).toBeNull();
    expect(document.getElementById("questions-coming")).toBeNull();
    // The tool draws in the band once night.plan is website-ready (features/tryIt/model/tryItModel.ts).
    if (playbookTryItTool("product_room")) expect(within(band!).getByRole("form", {name: nightPlanTryItCopy.title})).toBeTruthy();
  });

  it("gives an organizer type page the same host footer and For hosts menu as the product pages", () => {
    render(<PlaybookPage captures={captures} page={page} />);
    const footer = within(screen.getByRole("contentinfo"));
    expect(footer.getByRole("link", {name: "The room"}).getAttribute("href")).toBe("/product/the-room/");
    expect(footer.getByRole("link", {name: "Supper clubs"}).getAttribute("href")).toBe("/host/supper-clubs/");
    expect(footer.getByRole("link", {name: "Report or remove a listing"}).getAttribute("href")).toBe("/listings/request/");
    expect(footer.getByRole("button", {name: /privacy choices/iu})).toBeTruthy();
    const forHosts = within(screen.getByRole("banner")).getByRole("button", {name: "For hosts"});
    const menu = within(document.getElementById(forHosts.getAttribute("aria-controls")!)!);
    expect(menu.getByRole("link", {name: "Workshops and classes", hidden: true}).getAttribute("href")).toBe("/host/workshops/");
  });

  it("ends a host page's questions with a person to ask, its topic typed, unless the page has an action of its own there", async () => {
    window.history.replaceState(null, "", "/host/run-clubs/");
    render(<PlaybookPage captures={captures} page={page} />);
    const questions = page.sections.find((section) => section.type === "faq")!;
    const ask = within(document.getElementById(questions.id)!).getByRole("link", {name: whatsappChatCopy.ask});
    expect(decodeURIComponent(ask.getAttribute("href")!)).toContain("I have a question about hosting run and walk clubs on");
    cleanup();
    window.history.replaceState(null, "", "/");
    const own = {...page, sections: page.sections.map((section) => section === questions
      ? {...questions, action: {label: "See every step", to: {route: "host_first_event" as const}}} : section)};
    render(<PlaybookPage captures={captures} page={own} />);
    const band = within(document.getElementById(questions.id)!);
    expect(band.getByRole("link", {name: "See every step"})).toBeTruthy();
    expect(band.queryByRole("link", {name: whatsappChatCopy.ask})).toBeNull();
  });

  it("draws Safety's photo inside its panel, 112 as a call, and the city the visitor chose", async () => {
    localStorage.clear();
    const safety = (await loadPlaybookPage(resolvePlaybookPage("/safety/")!))!;
    render(<PlaybookPage captures={{}} page={safety} />);
    expect(document.getElementById("top")!.dataset.layout).toBe("split");
    expect(screen.getByRole("img", {name: /shared table/u})).toBeTruthy();
    expect(screen.getByRole("link", {name: "112"}).getAttribute("href")).toBe("tel:112");
    act(() => rememberCityChoice("indore", "picked"));
    expect(screen.getByRole("link", {name: /New to Indore/u}).getAttribute("href")).toBe("/new-to-indore/");
    localStorage.clear();
  });

  it("states its questions as FAQPage and its breadcrumb as BreadcrumbList", () => {
    const data = playbookStructuredData(page, "/host/run-clubs/", "https://example.test") as {"@graph": {"@type": string; mainEntity?: unknown[]; itemListElement?: {item: string}[]}[]};
    const faq = data["@graph"].find((node) => node["@type"] === "FAQPage")!;
    expect(faq.mainEntity).toHaveLength(6);
    const crumbs = data["@graph"].find((node) => node["@type"] === "BreadcrumbList")!;
    expect(crumbs.itemListElement!.map((item) => item.item)).toEqual(["https://example.test/", "https://example.test/host/", "https://example.test/host/run-clubs/"]);
  });
});
