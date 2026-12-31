import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import type {CaptureSlots} from "../../../shared/media/captureSlot";
import {afterEach, describe, expect, it, vi} from "vitest";
import {brand} from "@catch/brand";
import {homeCatalogFixture, mumbaiLiveCatalog, mumbaiThinCatalog, puneLaunchingSoonCatalog} from "../../../stories/fixtures/homeCatalogs";
import {homePageCopy} from "@content/homePage";
import type {HomeReview} from "../model/homeModel";
import {defaultHomeDiscovery} from "../model/homeDiscovery";
import {HomePage} from "./HomePage";
import {mumbaiDiscoveryCatalog} from "../../../stories/fixtures/discoveryCatalogFixtures";

const trackMarketingEvent = vi.hoisted(() => vi.fn());
vi.mock("../../../shared/analytics/analytics", async (original) => ({...await original<typeof import("../../../shared/analytics/analytics")>(), trackMarketingEvent}));
// The city's public founding-host counter, closed unless a test opens it.
const foundingOffer = vi.hoisted(() => ({open: false, markets: [] as (string | undefined)[]}));
vi.mock("../../marketing/controllers/useFoundingHostOffer", () => ({useFoundingHostOffer: (market: string | undefined) => {
  foundingOffer.markets.push(market);
  return Boolean(market) && foundingOffer.open;
}}));

// Website leads carry the site's App Check token; the page's Firebase stays unloaded.
vi.mock("../../../shared/firebase/firebase", () => ({getWebsiteAppCheckToken: async () => "app-check-token"}));
const leadPost = vi.fn<typeof fetch>();
const leadReply = (status: number, kind = "referral") => new Response(JSON.stringify(status === 200 ?
  {ok: true, alreadyJoined: false, lead: {leadId: "c".repeat(64), requestKind: kind, isNew: true}} : {error: "Sample refusal"}), {status});
// The lead tests keep the catalog they are given, so the only request is the lead.
const keepCatalog = async () => null;
const leadBody = (call: number) => JSON.parse(String(leadPost.mock.calls[call][1]?.body));

// The home page's capture slots, as the website manifest records them (their page bindings are
// checked against capture_manifest.json in marketingCaptures.test.tsx).
const captures: CaptureSlots = Object.fromEntries(["guest-explore", "guest-checked-in-quiz", "guest-after-event", "host-live-tablet"].map((id) => [id, {
  id, device: "generic-phone", webPath: `/captures/${id}.png`, width: 804, height: 1748, alt: `Screen ${id}`, caption: `Caption ${id}`, walkthroughStep: "Find a plan", pages: ["/"],
}]));

/** Each band's name, in page order. */
const bandTitles = (container: HTMLElement) => [...container.querySelectorAll("main > section[aria-labelledby]")]
  .map((band) => container.ownerDocument.getElementById(band.getAttribute("aria-labelledby") ?? "")?.textContent);

afterEach(() => {cleanup(); trackMarketingEvent.mockReset(); foundingOffer.open = false; foundingOffer.markets = []; leadPost.mockReset(); vi.unstubAllGlobals();});

// Each test renders the whole page, which a loaded CI runner can take seconds over.
describe("homepage", {timeout: 20_000}, () => {
  it("opens a busy city with the headline, its count and the two buttons, then this week's plans", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const main = within(screen.getByRole("main"));
    expect(main.getByRole("heading", {level: 1}).textContent).toBe("Find something worth showing up for.");
    expect(main.getByText("In Mumbai this week · 10 plans")).toBeTruthy();
    const hero = within(main.getByRole("region", {name: "Find something worth showing up for."}));
    // No primary button ends at Coming soon: the first goes to the plans, the second to hosts.
    expect(hero.getByRole("link", {name: "See what’s on in Mumbai"}).getAttribute("href")).toBe("#whats-on");
    expect(hero.getByRole("link", {name: "Host an event"}).getAttribute("href")).toBe("/host/");
    expect(hero.getAllByRole("img", {name: "Screen guest-explore"}).length).toBeGreaterThan(0);
    // The soonest plan floats over the phone.
    expect(hero.getByText("Thursday Evening Pub Quiz")).toBeTruthy();

    const week = within(main.getByRole("region", {name: "This week in Mumbai"}));
    expect(week.getByText("10 plans this week")).toBeTruthy();
    expect(week.getByText("3 of 10 plans shown. Hosts set their own prices.")).toBeTruthy();
    const quiz = week.getByRole("link", {name: /Thursday Evening Pub Quiz/});
    expect(quiz.getAttribute("href")).toBe("/events/thursday-pub-quiz/");
    expect(quiz.textContent).toContain("Games and quizzes");
    expect(quiz.textContent).toContain("Thu 7:30 PM");
    expect(quiz.textContent).toContain("6 left");
    expect(week.getByText("Hosted plans across Bandra, Khar, Andheri and Worli.")).toBeTruthy();
    // The link to everything sits under the cards; the band lists no other cities (the header's picker switches city).
    const all = week.getByRole("link", {name: "See all 10 plans in Mumbai"});
    expect(all.getAttribute("href")).toBe("/mumbai/");
    expect(quiz.compareDocumentPosition(all) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(week.queryByRole("link", {name: /^Plans in /u})).toBeNull();
  });

  it("orders a busy city's bands as the board: entry tiles, plans, formats, how a night works, proof, then the host band", () => {
    const {container} = render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    expect(bandTitles(container)).toEqual([
      "Find something worth showing up for.", "Whoever you are, there’s an easy first plan.", "This week in Mumbai",
      "Start with what you feel like doing.", "Come on your own. Leave knowing a few more people.",
      "Feel good about going on your own.", "Bring people together? Run the whole night from one screen.", "The people behind the plans.",
      ...(brand.stores.consumer.ios || brand.stores.consumer.android ? ["Your plans, your groups and your hosts, in your pocket."] :
        ["Be first in the app, and first to new plans."]),
      "Know a host who’d be great here?", "Good to know before your first plan.",
    ]);
  });

  it("opens six entry tiles to the city's new-to-the-city page, its plans or the band they name, the safety tile with no claim it cannot stand behind", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const tiles = within(screen.getByRole("region", {name: "Whoever you are, there’s an easy first plan."}));
    const links = tiles.getAllByRole("link");
    expect(links).toHaveLength(6);
    expect(tiles.getByRole("link", {name: /New to Mumbai/}).getAttribute("href")).toBe("/new-to-mumbai/");
    expect(tiles.getByRole("link", {name: /Coming on your own/}).getAttribute("href")).toBe("#how");
    const safety = tiles.getByRole("link", {name: /Safety first/});
    expect(safety.getAttribute("href")).toBe("#safety");
    expect(safety.textContent).not.toMatch(/verified|women-led/iu);
  });

  it("links each format to the city's plans in it, with an approved photo or the format's artwork, and more kinds as chips", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const formats = within(screen.getByRole("region", {name: "Start with what you feel like doing."}));
    const run = formats.getByRole("link", {name: /Runs and walks/});
    expect(run.getAttribute("href")).toBe("/mumbai/?format=run");
    expect(run.textContent).toContain("Run clubs in Mumbai");
    expect(run.querySelector("img")?.getAttribute("src")).toBe("/assets/events/social-run-music-hero-960.jpg");
    expect(formats.getByRole("link", {name: /Dinners/}).querySelector("img")?.getAttribute("src")).toBe("/assets/marketing/home-dinner.jpg");
    // No approved photo for these yet: the activity artwork, never a placeholder photo.
    for (const name of [/Racket sports/, /Games and quizzes/, /Nights out/]) expect(formats.getByRole("link", {name}).querySelector("img")).toBeNull();
    expect(formats.getByRole("link", {name: "Yoga, spin and fitness"}).getAttribute("href")).toBe("/mumbai/?q=yoga");
  });

  it("links each format to the city's page for it where that page exists, and filters the plans where it does not", () => {
    render(<HomePage captures={captures} catalog={mumbaiDiscoveryCatalog} />);
    const formats = within(screen.getByRole("region", {name: "Start with what you feel like doing."}));
    expect([/Runs and walks/, /Racket sports/, /Dinners/, /Games and quizzes/, /Nights out/].map((name) => formats.getByRole("link", {name}).getAttribute("href")))
      .toEqual(["/mumbai/run-clubs/", "/mumbai/racket-sports/", "/mumbai/supper-clubs/", "/mumbai/quiz-nights/", "/mumbai/nightlife/"]);
    expect(formats.getByRole("link", {name: "Book clubs and open mics"}).getAttribute("href")).toBe("/mumbai/book-clubs/");
    // No organizer or plan in the format here, so no page: the chip searches the city's plans as before.
    expect(formats.getByRole("link", {name: "Yoga, spin and fitness"}).getAttribute("href")).toBe("/mumbai/?q=yoga");
  });

  it("puts the city's new-to-the-city page in the header and footer, and its format pages in the footer's own column", () => {
    render(<HomePage captures={captures} catalog={mumbaiDiscoveryCatalog} />);
    expect(within(screen.getByRole("navigation", {name: "Primary"})).getByRole("link", {name: "New to Mumbai"}).getAttribute("href")).toBe("/new-to-mumbai/");
    const footer = within(screen.getByRole("navigation", {name: "Footer"}));
    expect(footer.getByRole("link", {name: "New to Mumbai"}).getAttribute("href")).toBe("/new-to-mumbai/");
    expect(footer.getByRole("link", {name: "Safety"}).getAttribute("href")).toBe("/safety/");
    const column = footer.getByRole("heading", {level: 2, name: "Things to do in Mumbai"}).parentElement!;
    expect(within(column).getAllByRole("link").map((link) => link.getAttribute("href"))).toEqual([
      "/mumbai/run-clubs/", "/mumbai/racket-sports/", "/mumbai/pickleball/", "/mumbai/supper-clubs/", "/mumbai/quiz-nights/", "/mumbai/nightlife/", "/mumbai/book-clubs/",
    ]);
  });

  it("floats the soonest plan over the hero's phone with its date, and draws the phone in the device frame", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const hero = screen.getByRole("region", {name: "Find something worth showing up for."});
    const chip = hero.querySelector("[data-chip]") as HTMLElement;
    expect(chip.textContent).toContain("Thursday Evening Pub Quiz");
    expect(chip.textContent).toContain("Lantern Lane Tavern · 6 left");
    expect((chip.querySelector("time") as HTMLElement).dataset).toMatchObject({ground: "yellow", size: "sm"});
    expect(within(hero).getByRole("figure").dataset).toMatchObject({device: "phone", size: "hero"});
    // No proof line until real data stands behind it.
    expect(hero.textContent).not.toMatch(/verified|★/u);
  });

  it("asks for a host introduction in the refer form, and puts the main action in the phone bar", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const refer = within(screen.getByRole("region", {name: "Know a host who’d be great here?"}));
    const form = within(refer.getByRole("form", {name: "Know a host who’d be great here?"}));
    for (const name of ["Your name", "Your WhatsApp number", "Host or club name", "Their Instagram or website", "How do you know them?"]) {
      expect(form.getByRole("textbox", {name: new RegExp(name.replace("?", "\\?"), "u")})).toBeTruthy();
    }
    expect(form.getByRole("button", {name: "Introduce them"}).getAttribute("type")).toBe("submit");
    expect(form.getByText(`${brand.name} will reply on WhatsApp.`)).toBeTruthy();
    expect((form.getByRole("checkbox", {name: "Also send me new plans in Mumbai on WhatsApp"}) as HTMLInputElement).checked).toBe(false);
    expect(form.getByRole("link", {name: "Privacy"}).getAttribute("href")).toBe("/privacy/");
    // The introduction goes through the form now, and the board's ticket offer waits for its terms.
    expect(refer.queryByRole("link", {name: "Introduce them"})).toBeNull();
    expect(refer.queryByText(/on us|free ticket/iu)).toBeNull();
    const dock = within(screen.getByRole("group", {name: "Quick actions"}));
    expect(dock.getByRole("link", {name: "See plans"}).getAttribute("href")).toBe("#whats-on");
  });

  it("sends a host introduction as a referral lead, offers to try again after a failure, then confirms it", async () => {
    vi.stubGlobal("fetch", leadPost);
    leadPost.mockResolvedValueOnce(leadReply(503)).mockResolvedValueOnce(leadReply(200));
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} loadCatalog={keepCatalog} />);
    const refer = within(screen.getByRole("region", {name: "Know a host who’d be great here?"}));
    const type = (name: RegExp, value: string) => fireEvent.change(refer.getByRole("textbox", {name}), {target: {value}});
    fireEvent.click(refer.getByRole("button", {name: "Introduce them"}));
    expect(refer.getByText("Enter your name.")).toBeTruthy();
    expect(leadPost).not.toHaveBeenCalled();
    type(/Your name/u, "Asha Rao");
    type(/Your WhatsApp number/u, "98765 43210");
    type(/Host or club name/u, "Lantern Lane Social");
    type(/Their Instagram or website/u, "@lanternlanesocial");
    type(/How do you know them/u, "I go to their supper club");
    fireEvent.click(refer.getByRole("button", {name: "Introduce them"}));
    expect(await refer.findByText("That didn’t go through. Check your connection and try again.")).toBeTruthy();
    fireEvent.click(refer.getByRole("button", {name: "Try again"}));
    expect(await refer.findByText("Thanks for introducing Lantern Lane Social. We’ll message you on WhatsApp about it.")).toBeTruthy();
    expect(refer.queryByRole("form")).toBeNull();
    expect(leadPost.mock.calls[1][1]?.headers).toMatchObject({"X-Firebase-AppCheck": "app-check-token"});
    expect(leadBody(1)).toMatchObject({requestKind: "referral", fullName: "Asha Rao", city: "Mumbai", cityId: "in-mh-mumbai",
      lead: {requestId: leadBody(0).lead.requestId, phone: "+919876543210", consent: {purpose: "leadFollowUp", version: "host-referral-whatsapp-v2"},
        entry: "home-refer", referral: {hostName: "Lantern Lane Social", hostLink: "@lanternlanesocial", relationship: "I go to their supper club"}}});
  });

  it("filters a busy week by format from the chips, and says when a format has none", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const week = () => within(screen.getByRole("region", {name: "This week in Mumbai"}));
    fireEvent.click(screen.getByRole("radio", {name: "Games and quizzes"}));
    expect(screen.getByRole("radio", {name: "Games and quizzes"}).getAttribute("aria-checked")).toBe("true");
    expect(screen.getByText("Showing 3 of 3 this week · Games and quizzes")).toBeTruthy();
    expect(week().queryByRole("link", {name: /Strangers’ Supper/})).toBeNull();
    fireEvent.click(screen.getByRole("radio", {name: "Everything"}));
    expect(screen.getByText("3 of 10 plans shown. Hosts set their own prices.")).toBeTruthy();
    fireEvent.click(screen.getByRole("radio", {name: "Pickleball"}));
    expect(week().getByRole("link", {name: /Doubles Ladder Night/}).textContent).toContain("Full");
  });

  it("leads a launching city with hosts, then the opening-day notice in place of plans", () => {
    foundingOffer.open = true;
    const {container} = render(<HomePage captures={captures} catalog={puneLaunchingSoonCatalog} />);
    const main = within(screen.getByRole("main"));
    expect(main.getByText("Launching soon in Pune")).toBeTruthy();
    const hero = within(main.getByRole("region", {name: "Bring people together in Pune? Be one of the first hosts."}));
    expect(hero.getByText(`Founding hosts get 90 days without ${brand.name} fees.`, {exact: false})).toBeTruthy();
    expect(foundingOffer.markets).toContain("in-mh-pune");
    expect(hero.getByRole("link", {name: "Start hosting free"}).getAttribute("href")).toBe("/host/#start");
    expect(hero.getByRole("link", {name: "See what’s on in Mumbai"}).getAttribute("href")).toBe("/?city=mumbai");
    expect(main.queryByRole("heading", {name: /This week in/})).toBeNull();
    // The opening-day notice is a card in the hero, not a band of its own.
    const soon = hero;
    expect(soon.getByText("Here for the plans?")).toBeTruthy();
    expect(soon.getByText("Run clubs, supper clubs and game nights are on their way to Pune. Leave your WhatsApp number and we’ll message you when the first ones go up.")).toBeTruthy();
    // What they would come to is theirs to say, and none is picked for them.
    const interests = within(soon.getByRole("group", {name: homePageCopy.notice.interests}));
    expect(interests.getAllByRole("button").map((chip) => [chip.textContent, chip.getAttribute("aria-pressed")]))
      .toEqual(homePageCopy.notice.interestOptions.map((option) => [option.label, "false"]));
    fireEvent.click(interests.getByRole("button", {name: "Dinners"}));
    expect(interests.getByRole("button", {name: "Dinners"}).getAttribute("aria-pressed")).toBe("true");
    // One WhatsApp number, and news only if ticked.
    expect(soon.getByRole("textbox", {name: /WhatsApp number/})).toBeTruthy();
    expect((soon.getByRole("checkbox", {name: "Also send me news about new hosts and plans in Pune"}) as HTMLInputElement).checked).toBe(false);
    expect(soon.getByRole("button", {name: "Notify me"}).getAttribute("type")).toBe("submit");
    // The host band moves up to third, with the founding offer and a person on WhatsApp.
    expect(bandTitles(container).slice(0, 3)).toEqual(["Bring people together in Pune? Be one of the first hosts.", "Whoever you are, there’s an easy first plan.",
      "Bring people together? Run the whole night from one screen."]);
    const hosts = within(main.getByRole("region", {name: "Bring people together? Run the whole night from one screen."}));
    expect(hosts.getByText("90 days")).toBeTruthy();
    expect(hosts.getByText(homePageCopy.host.founding.label)).toBeTruthy();
    expect(hosts.getByRole("link", {name: "Talk to us on WhatsApp"}).getAttribute("href")).toMatch(/^https:\/\/wa\.me\/\d+\?text=/u);
    // Organizers joining a city before launch have no page to link to.
    const organizers = within(main.getByRole("region", {name: `Follow them before ${brand.name} opens.`}));
    expect(organizers.getAllByText(/Jacaranda Park Runners/).length).toBeGreaterThan(0);
    expect(organizers.queryByRole("link", {name: /Jacaranda Park Runners/})).toBeNull();
    expect(organizers.getAllByText(/Joining at launch/).length).toBe(2);
  });

  it("turns an open city with nothing ahead into the WhatsApp sign-up, with the host band moved up and no empty list", () => {
    const {container} = render(<HomePage captures={captures} catalog={homeCatalogFixture("indore")} />);
    expect(screen.getByText("New in Indore · be first to hear about plans")).toBeTruthy();
    expect(screen.queryByText(/plans for the next two weeks/u)).toBeNull();
    expect(screen.getByRole("link", {name: "Get new plans on WhatsApp"}).getAttribute("href")).toBe("#whats-on");
    const plans = within(screen.getByRole("region", {name: "Be first to hear when Indore’s next plans go up."}));
    expect(plans.getByText("New in Indore")).toBeTruthy();
    // Nothing advertises an empty list: no See-all link, no empty notice, no filters.
    expect(plans.queryByRole("link", {name: "See all upcoming plans"})).toBeNull();
    expect(plans.queryByText(/No plans in Indore/u)).toBeNull();
    expect(plans.getByRole("button", {name: "Get plans"})).toBeTruthy();
    // Hosts are the page's host band's job, not a line in the sign-up.
    expect(plans.queryByRole("link", {name: `Host on ${brand.name}`})).toBeNull();
    expect(plans.queryByRole("radiogroup")).toBeNull();
    expect(screen.queryByText(/^0 /u)).toBeNull();
    expect(bandTitles(container)[3]).toBe("Bring people together? Run the whole night from one screen.");
    // The counter is closed: no founding offer, only the fees line.
    const hosts = within(screen.getByRole("region", {name: "Bring people together? Run the whole night from one screen."}));
    expect(hosts.queryByText("90 days")).toBeNull();
    expect(hosts.getByText("Payment gateway fees are charged separately by the payment provider.")).toBeTruthy();
    expect(hosts.getByRole("link", {name: "Talk to us on WhatsApp"})).toBeTruthy();
    expect(screen.queryByText(/Here for the plans/u)).toBeNull();
    // The sign-up is the band: its lead says what it sends, the form sits under it.
    expect(plans.getByText("Hosts are getting set up. We’ll let you know on WhatsApp when new plans open in Indore.")).toBeTruthy();
    expect(plans.getByRole("form", {name: "Want to hear first?"})).toBeTruthy();
  });

  it("offers no way to an empty list anywhere on an empty city's page, and all of them again with its first plan", () => {
    const {unmount} = render(<HomePage captures={captures} catalog={homeCatalogFixture("indore")} loadCatalog={keepCatalog} />);
    expect(screen.queryByRole("link", {name: "What’s on"})).toBeNull();
    expect(screen.queryByRole("region", {name: "Start with what you feel like doing."})).toBeNull();
    // Nothing links to the city's list, filtered or not; the entry tiles go to the sign-up.
    expect(screen.queryAllByRole("link").filter((link) => /^\/indore\/(?:\?|$)/u.test(link.getAttribute("href") ?? ""))
      .filter((link) => !screen.getByRole("contentinfo").contains(link))).toEqual([]);
    expect(screen.getByRole("link", {name: /Find your level/}).getAttribute("href")).toBe("#whats-on");
    const dock = within(screen.getByRole("group", {name: "Quick actions"}));
    expect(dock.queryByRole("link", {name: "See plans"})).toBeNull();
    expect(dock.getByRole("link", {name: "Get notified"}).getAttribute("href")).toBe("#whats-on");
    unmount();
    const indore = homeCatalogFixture("indore");
    render(<HomePage captures={captures} loadCatalog={keepCatalog}
      catalog={{...indore, plans: {...indore.plans, plans: mumbaiLiveCatalog.plans.plans.slice(0, 1)}}} />);
    expect(screen.getAllByRole("link", {name: "What’s on"})).not.toHaveLength(0);
    expect(screen.getByRole("region", {name: "Start with what you feel like doing."})).toBeTruthy();
    expect(screen.getByText("New in Indore · plans for the next two weeks")).toBeTruthy();
    expect(within(screen.getByRole("group", {name: "Quick actions"})).getByRole("link", {name: "See plans"})).toBeTruthy();
  });

  it("sends a launching city's visitors only to a city that has plans", () => {
    render(<HomePage captures={captures} catalog={{...puneLaunchingSoonCatalog, liveCity: null}} loadCatalog={keepCatalog} />);
    expect(screen.queryByRole("link", {name: /^See what’s on in/u})).toBeNull();
    expect(screen.queryByRole("region", {name: "Start with what you feel like doing."})).toBeNull();
  });

  it("sends a thin week's notify bar as a city alerts lead for the city, and confirms it", async () => {
    vi.stubGlobal("fetch", leadPost);
    leadPost.mockResolvedValueOnce(leadReply(200, "city_alerts"));
    render(<HomePage captures={captures} catalog={mumbaiThinCatalog} loadCatalog={keepCatalog} />);
    const plans = within(screen.getByRole("region", {name: "Coming up in Mumbai"}));
    const bar = within(plans.getByRole("form", {name: "Want to hear first?"}));
    expect(bar.getByText(`On WhatsApp, from ${brand.name}.`)).toBeTruthy();
    fireEvent.change(bar.getByRole("textbox", {name: /Your WhatsApp number/u}), {target: {value: "98765"}});
    fireEvent.click(bar.getByRole("button", {name: "Get plans"}));
    expect(await bar.findByText("Check your WhatsApp number. Include the country code if it isn’t a local number.")).toBeTruthy();
    expect(leadPost).not.toHaveBeenCalled();
    fireEvent.change(bar.getByRole("textbox", {name: /Your WhatsApp number/u}), {target: {value: "98765 43210"}});
    fireEvent.click(bar.getByRole("button", {name: "Get plans"}));
    expect(await plans.findByText("Done. We’ll message you on WhatsApp when new Mumbai plans go up.")).toBeTruthy();
    await waitFor(() => expect(plans.queryByRole("form", {name: "Want to hear first?"})).toBeNull());
    expect(leadBody(0)).toMatchObject({requestKind: "city_alerts", city: "Mumbai", cityId: "in-mh-mumbai",
      lead: {phone: "+919876543210", consent: {purpose: "cityNewPlans", version: "city-new-plans-whatsapp-v3"}, entry: "home-thin-week", cityAlerts: {interests: []}}});
  });

  it("keeps the notify bar to a thin week", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    expect(screen.queryByRole("form", {name: "Want to hear first?"})).toBeNull();
  });

  it("widens a busy city's quiet week to the next two weeks instead of an empty band", () => {
    const shift = (iso: string | null) => iso === null ? null : new Date(Date.parse(iso) + 8 * 864e5).toISOString();
    const later = mumbaiLiveCatalog.plans.plans.slice(0, 6).map((plan) => ({...plan, startTime: shift(plan.startTime)!, endTime: shift(plan.endTime)}));
    render(<HomePage captures={captures} catalog={{...mumbaiLiveCatalog, plans: {...mumbaiLiveCatalog.plans, plans: later}}} />);
    const plans = within(screen.getByRole("region", {name: "Coming up in Mumbai"}));
    expect(plans.getByText("Nothing on this week, so here’s everything in Mumbai over the next two weeks: 3 of 6 shown.")).toBeTruthy();
    expect(plans.getAllByRole("link", {name: /Thursday Evening Pub Quiz/})[0].textContent).toMatch(/Fri 6 Nov, 7:30 PM/u);
  });

  it("says plans could not load instead of calling a live city new or launching soon", () => {
    render(<HomePage captures={captures} catalog={{...mumbaiLiveCatalog, phase: "unavailable", plans: {...mumbaiLiveCatalog.plans, plans: [], organizers: []}}} />);
    expect(screen.getByRole("heading", {name: "This week in Mumbai"})).toBeTruthy();
    expect(screen.getByText("We couldn’t load this week’s plans. Please try again in a moment.")).toBeTruthy();
    expect(screen.getByText("In Mumbai")).toBeTruthy();
    expect(screen.queryByText(/New in Mumbai|Launching soon in Mumbai/u)).toBeNull();
  });

  it("links organizers on Catch to their pages, and leaves out unclaimed listings and the claim button by default", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const organizers = within(screen.getByRole("region", {name: "The people behind the plans."}));
    expect(organizers.getByText("Organizers in Mumbai")).toBeTruthy();
    // The name and the button both open the organizer's page.
    const runners = organizers.getAllByRole("link", {name: /Driftwood Bay Runners/});
    expect(runners.map((link) => link.getAttribute("href"))).toEqual(["/organizers/driftwood-bay-runners/", "/organizers/driftwood-bay-runners/"]);
    expect(organizers.getByRole("link", {name: "See their page: Driftwood Bay Runners"}).textContent).toBe("See their page");
    expect(organizers.getByText("212 followers")).toBeTruthy();
    expect(organizers.getByText("Next: Fri 6:30 AM · Salt Air Social Run")).toBeTruthy();
    expect(organizers.queryByRole("link", {name: /Bandra Book Swap/})).toBeNull();
    expect(organizers.queryByRole("link", {name: /Claim your page/u})).toBeNull();
  });

  it("shows unclaimed listings with their claim link, and the claim button, when Settings → Discovery allows them", () => {
    const discovery = {...defaultHomeDiscovery, homeOrganizers: {onCatch: false, notOnCatch: true}, homeOrganizersMinimum: 1, homeClaimAction: true};
    render(<HomePage captures={captures} catalog={{...mumbaiLiveCatalog, plans: {...mumbaiLiveCatalog.plans, discovery}}} />);
    const organizers = within(screen.getByRole("region", {name: "The people behind the plans."}));
    expect(organizers.getByRole("link", {name: "Is this you? Claim it: Bandra Book Swap"}).getAttribute("href")).toBe("/organizers/bandra-book-swap/#claim");
    expect(organizers.getByRole("heading", {name: "Run something in Mumbai?"})).toBeTruthy();
    expect(organizers.getByRole("link", {name: /Claim your page/u}).getAttribute("href")).toBe("/claim/");
    cleanup();
    // Among a busy city's organizers, the tile takes the last of the four places.
    render(<HomePage captures={captures} catalog={{...mumbaiLiveCatalog, plans: {...mumbaiLiveCatalog.plans, discovery: {...defaultHomeDiscovery, homeClaimAction: true}}}} />);
    const busy = within(screen.getByRole("region", {name: "The people behind the plans."}));
    expect(busy.getAllByRole("link", {name: /^See their page: /u})).toHaveLength(3);
    expect(busy.getByRole("link", {name: /Claim your page/u})).toBeTruthy();
  });

  it("leaves the organizers band out while the city has fewer organizers than its minimum", () => {
    const discovery = {...defaultHomeDiscovery, homeOrganizersMinimum: 24};
    render(<HomePage captures={captures} catalog={{...mumbaiLiveCatalog, plans: {...mumbaiLiveCatalog.plans, discovery}}} />);
    expect(screen.queryByRole("region", {name: "The people behind the plans."})).toBeNull();
  });

  it("moves to another city from the picker", () => {
    // jsdom has no modal dialog; the picker opens one once the site lists more than eight cities.
    HTMLDialogElement.prototype.showModal = function showModal(this: HTMLDialogElement) { this.setAttribute("open", ""); };
    HTMLDialogElement.prototype.close = function close(this: HTMLDialogElement) { this.removeAttribute("open"); };
    const navigate = vi.fn();
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} navigate={navigate} />);
    fireEvent.click(screen.getByRole("button", {name: "Mumbai"}));
    fireEvent.click(screen.getByRole("option", {name: /Pune/}));
    expect(navigate).toHaveBeenCalledWith("/?city=pune");
  });

  it("states the host trial and price a month, and keeps dating words and placeholders off the page", () => {
    const {container} = render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const hosts = within(screen.getByRole("region", {name: "Bring people together? Run the whole night from one screen."}));
    expect(hosts.getByText(/Free for 30 days, then 5% of ticket sales, capped at ₹10,000 a month\. Free events stay free\./u)).toBeTruthy();
    expect(hosts.getByText("Payment gateway fees are charged separately by the payment provider.")).toBeTruthy();
    expect(hosts.getByRole("link", {name: "Start your free trial"}).getAttribute("href")).toBe("/host/#start");
    expect(hosts.getByRole("link", {name: `See ${brand.name} for hosts`}).getAttribute("href")).toBe("/host/");
    // A busy city shows no founding offer and reads no counter, and nothing names a count of places.
    expect(foundingOffer.markets.every((market) => market === undefined)).toBe(true);
    expect(container.textContent).not.toMatch(/Founding hosts|of 50|billing cycle/u);
    expect(container.textContent).not.toMatch(/dating|singles|mixer|\bmatch/iu);
    expect(container.textContent).not.toMatch(/\[[^\]]*\]/u);
  });

  it("shows what keeps plans safe with an approved photo, the way to the safety page, and the same link in the questions", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const proof = within(screen.getByRole("region", {name: "Feel good about going on your own."}));
    expect(homePageCopy.safety.checks.map((check) => proof.getByText(check.title))).toHaveLength(4);
    expect(proof.getByRole("img", {name: homePageCopy.safety.photoAlt})).toBeTruthy();
    expect(proof.getByRole("link", {name: homePageCopy.safety.action}).getAttribute("href")).toBe("/safety/");
    const questions = within(screen.getByRole("region", {name: "Good to know before your first plan."}));
    expect(questions.getByText("Is it safe?")).toBeTruthy();
    expect(questions.getAllByRole("link").map((link) => link.getAttribute("href"))).toContain("/safety/");
  });

  it("quotes a real review only when a guest who booked has written one", () => {
    const review: HomeReview = {reviewId: "r1", reviewerName: "Asha", rating: 5, comment: "The quiz host had our table talking in minutes.",
      eventTitle: "Thursday Evening Pub Quiz", verified: true};
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const proof = () => within(screen.getByRole("region", {name: "Feel good about going on your own."}));
    expect(proof().getByText("Reviews from people who went")).toBeTruthy();
    expect(proof().queryByText((text) => text.endsWith(`Booked on ${brand.name}`))).toBeNull();
    expect(proof().queryByRole("img", {name: /out of 5/u})).toBeNull();
    cleanup();
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} reviews={[{...review, reviewId: "r0", verified: false, comment: "Unverified"}, review]} />);
    expect(proof().getByText("The quiz host had our table talking in minutes.")).toBeTruthy();
    expect(proof().getByText(`Booked on ${brand.name}`)).toBeTruthy();
    expect(proof().queryByText("Unverified")).toBeNull();
  });

  it("shows each Catch app store as brand.json has it: badge links once live, a WhatsApp notice before", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const {ios, android} = brand.stores.consumer;
    if (ios || android) {
      if (ios) expect(screen.getAllByRole("link", {name: "Download on the App Store"})[0].getAttribute("href")).toBe(ios);
      if (android) expect(screen.getAllByRole("link", {name: "Get it on Google Play"})[0].getAttribute("href")).toBe(android);
      return;
    }
    // Before launch: "Get notified" everywhere, and no "Coming soon" chips that capture nothing (leak 2).
    expect(screen.getByRole("banner").querySelector('a[href="#app"]')?.textContent).toBe("Get notified");
    expect(screen.queryByRole("button", {name: /Coming soon/})).toBeNull();
    expect(screen.queryByRole("link", {name: /Coming soon/})).toBeNull();
    // The hero's notify card takes the place of the badges: the same notice, its own form.
    const hero = within(screen.getByRole("region", {name: "Find something worth showing up for."}));
    expect(hero.getByText(`The ${brand.stores.consumerAppName} app is on its way`)).toBeTruthy();
    expect(hero.getByRole("textbox", {name: /WhatsApp number/})).toBeTruthy();
    expect((hero.getByRole("checkbox", {name: "Also tell me on WhatsApp when new plans open in Mumbai"}) as HTMLInputElement).checked).toBe(false);
    const app = within(screen.getByRole("region", {name: "Be first in the app, and first to new plans."}));
    expect(app.getByText(`The ${brand.stores.consumerAppName} app · coming soon`)).toBeTruthy();
    expect(app.getByRole("textbox", {name: /WhatsApp number/})).toBeTruthy();
    expect((app.getByRole("checkbox", {name: "Also tell me on WhatsApp when new plans open in Mumbai"}) as HTMLInputElement).checked).toBe(false);
    expect(app.getByRole("button", {name: "Notify me"}).getAttribute("type")).toBe("submit");
    expect(screen.queryByRole("img", {name: /QR code/})).toBeNull();
    expect(screen.getByText(/^Not yet\. You can browse and book on the website\./u)).toBeTruthy();
  });

  it("lists the open cities in the footer with their plans this week, then More cities", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const footer = within(screen.getByRole("contentinfo"));
    const mumbai = mumbaiLiveCatalog.cities.find((city) => city.slug === "mumbai")!;
    const mumbaiName = mumbai.weekPlanCount === 0 ? "Mumbai · New" :
      mumbai.weekPlanCount === 1 ? "Mumbai · 1 plan this week" : `Mumbai · ${mumbai.weekPlanCount} plans this week`;
    expect(footer.getByRole("link", {name: mumbaiName}).getAttribute("href")).toBe("/mumbai/");
    expect(footer.queryByRole("link", {name: /^Pune/u})).toBeNull();
    expect(footer.getByRole("link", {name: "More cities →"}).getAttribute("href")).toBe("/cities/");
  });

  it("shows how a night works in three steps beside the checked-in screen", () => {
    render(<HomePage captures={captures} catalog={mumbaiLiveCatalog} />);
    const story = within(screen.getByRole("region", {name: "Come on your own. Leave knowing a few more people."}));
    expect(story.getByText("Find a plan")).toBeTruthy();
    expect(story.getByText("Stay in touch")).toBeTruthy();
    expect(story.getByRole("img", {name: "Screen guest-checked-in-quiz"})).toBeTruthy();
  });
});
