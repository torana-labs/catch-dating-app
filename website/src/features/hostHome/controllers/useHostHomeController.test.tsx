import {act, cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {hostHomeCopy as copy} from "@content/hostHome";
import {hostStartCopy} from "@content/hostStart";
import {hostHomeFixture} from "../../../stories/fixtures/hostHome";
import {hostedRunners, hostedSupper, scriptedHostStart} from "../../../stories/fixtures/hostStart";
import {WebsiteQueryProvider} from "../../../shared/query/queryClient";
import {provideHostStartClient} from "../../hostStart/model/hostStartClientContext";
import {homeDrafts, homeEvents, linkedOrganizerId, publicPageHref} from "../model/hostHomeModel";
import {HostHomeView} from "../ui/HostHomePage";
import {useHostHomeController} from "./useHostHomeController";

type Emit = (value: unknown) => void;
const live = vi.hoisted(() => ({uid: "uidDriftwood" as string | null, reads: new Map<string, {emit: Emit; fail: (error: Error) => void}>()}));
vi.mock("../../../shared/firebase/firebase", () => ({
  watchWebsiteAccountAuthState: (callback: (user: {uid: string} | null) => void) => {
    callback(live.uid ? {uid: live.uid} : null);
    return () => undefined;
  },
}));
vi.mock("../../../shared/firebase/firebaseReadModels", () => {
  const watch = (name: string) => async (id: string, ...rest: unknown[]) => {
    const [emit, fail] = rest.slice(-2) as [Emit, (error: Error) => void];
    live.reads.set(`${name}/${id}`, {emit, fail});
    return () => undefined;
  };
  return {watchHostedOrganizers: watch("organizers"), watchOrganizerDrafts: watch("drafts"), watchOrganizerComingEvents: watch("events"),
    watchPublicOrganizer: watch("page"), watchOrganizerBills: watch("bills"), watchOrganizerBillingView: watch("billing")};
});

const HostHomePage = () => <HostHomeView {...useHostHomeController()} />;

beforeEach(() => {
  live.uid = "uidDriftwood";
  live.reads.clear();
  window.history.replaceState(null, "", "/host/home/");
});
afterEach(cleanup);

const id = hostedRunners.organizerId;
async function emit(name: string, value: unknown) {
  await vi.waitFor(() => expect(live.reads.has(name)).toBe(true));
  await act(async () => live.reads.get(name)!.emit(value));
}
const open = (client = scriptedHostStart({payments: "none"}).client) =>
  render(<WebsiteQueryProvider>{provideHostStartClient(client, <HostHomePage />)}</WebsiteQueryProvider>);
const linkTo = (name: RegExp | string) => within(screen.getByRole("main")).getByRole("link", {name}).getAttribute("href");

describe("Your organizer", () => {
  it("opens each thing on the page that already does it", async () => {
    open();
    await emit("organizers/uidDriftwood", [hostedRunners]);
    expect(screen.getByRole("heading", {level: 1}).textContent).toBe("Driftwood Bay Runners");
    await emit(`drafts/${id}`, [{id: "evtDraft", data: {eventId: "evtDraft", row: {name: "Sandbar 10K", localDate: "2027-01-17", localStartTime: "06:00"}}}]);
    await emit(`events/${id}`, [{id: "evtSunday", data: {name: "Sunday Social Run", eventLocalDate: "2027-01-03", eventLocalStartTime: "06:30"}}]);
    await emit(`page/${id}`, {appVisibility: "discoverable", publicPagePath: "/organizers/mumbai/driftwood-bay-runners/"});
    expect(linkTo(/Sandbar 10K/u)).toBe("/host/events/review/?eventId=evtDraft");
    // The Host app isn't offered in a browser yet, so a published event opens its own page.
    expect(linkTo(/Sunday Social Run/u)).toBe("/events/evtSunday/");
    expect(linkTo(new RegExp(copy.manage.page, "u"))).toBe("/organizers/mumbai/driftwood-bay-runners/");
    expect(linkTo(new RegExp(copy.manage.bill, "u"))).toBe(`/host/billing/?organizerId=${id}`);
    expect(linkTo(new RegExp(copy.manage.agents, "u"))).toBe(`/host/agents/?organizerId=${id}`);
    expect(await screen.findByRole("button", {name: copy.manage.connect})).toBeTruthy();
    expect(screen.queryByRole("link", {name: copy.app.open})).toBeNull();
  });

  it("saves a new draft in place and leads to finishing it", async () => {
    const {client, planned} = scriptedHostStart();
    open(client);
    await emit("organizers/uidDriftwood", [hostedRunners]);
    fireEvent.click(screen.getByRole("button", {name: copy.create}));
    const field = screen.getByLabelText(/^Format/u);
    fireEvent.change(field, {target: {value: (screen.getByRole("option", {name: "Dinner"}) as HTMLOptionElement).value}});
    fireEvent.change(screen.getByLabelText(new RegExp(hostStartCopy.event.name, "u")), {target: {value: "Long Table Supper"}});
    fireEvent.change(screen.getByLabelText(/^Date/u), {target: {value: "2099-01-03"}});
    fireEvent.change(screen.getByLabelText(/^Start time/u), {target: {value: "20:00"}});
    fireEvent.click(screen.getByRole("button", {name: hostStartCopy.event.submit}));
    expect(await screen.findByText("“Long Table Supper” is saved as a private draft.")).toBeTruthy();
    expect(planned.at(-1)).toMatchObject({call: "save", input: {organizerId: id, activity: "dinner"}});
    expect(linkTo(copy.created.finish)).toMatch(/^\/host\/events\/review\/\?eventId=/u);
  });

  it("reads no billing for a host who isn't the owner, and keeps the page when one list fails", async () => {
    open();
    await emit("organizers/uidDriftwood", [{...hostedRunners, isOwner: false}]);
    await vi.waitFor(() => expect(live.reads.has(`drafts/${id}`)).toBe(true));
    await act(async () => live.reads.get(`drafts/${id}`)!.fail(new Error("denied")));
    expect(screen.getByText(copy.partFailed)).toBeTruthy();
    expect(screen.queryByRole("link", {name: new RegExp(copy.manage.bill, "u")})).toBeNull();
    expect([...live.reads.keys()].filter((name) => name.startsWith("bill"))).toEqual([]);
  });

  it("opens the organizer a link names, and only one the account runs", async () => {
    window.history.replaceState(null, "", `/host/home/?organizerId=${hostedSupper.organizerId}`);
    open();
    await emit("organizers/uidDriftwood", [hostedRunners, hostedSupper]);
    expect(screen.getByRole("heading", {level: 1}).textContent).toBe(hostedSupper.name);
    await emit("organizers/uidDriftwood", [hostedRunners]);
    expect(screen.getByRole("heading", {level: 1}).textContent).toBe(hostedRunners.name);
  });

  it("asks a signed-out visitor to sign in, and sends someone with no organizer to the trial", async () => {
    live.uid = null;
    open();
    expect(screen.getByRole("heading", {level: 1}).textContent).toBe(copy.signedOut.title);
    cleanup();
    live.uid = "uidDriftwood";
    open();
    await emit("organizers/uidDriftwood", []);
    expect(linkTo(copy.none.action)).toBe("/host/start/");
  });

  it("opens the Host app in the browser once its address is set", () => {
    render(<WebsiteQueryProvider><HostHomeView {...hostHomeFixture({page: null})} webAppOrigin="https://hosts.example.com" /></WebsiteQueryProvider>);
    expect(linkTo(copy.app.open)).toBe("https://hosts.example.com/");
    expect(linkTo(/Salt Air Social Run/u)).toBe(`https://hosts.example.com/#/host/organizers/${id}/events/evtSaltAir/manage`);
    expect(linkTo(new RegExp(copy.manage.page, "u"))).toBe(`https://hosts.example.com/#/host/organizers/${id}`);
    expect(screen.getByText("₹3,000 to pay")).toBeTruthy();
  });
});

describe("the rows behind it", () => {
  it("leaves out what is missing instead of guessing", () => {
    expect(homeDrafts([{id: "a", data: {}}])).toEqual([{eventId: "a", name: null, localDate: "", localStartTime: ""}]);
    expect(homeEvents([{id: "b", data: {name: " "}}])).toEqual([{eventId: "b", name: null, localDate: "", localStartTime: ""}]);
  });
  it("links only a public page of this site", () => {
    expect(publicPageHref({appVisibility: "hidden", publicPagePath: "/organizers/a/b/"})).toBeNull();
    expect(publicPageHref({appVisibility: "discoverable", publicPagePath: "https://elsewhere.example/"})).toBeNull();
    expect(publicPageHref(null)).toBeNull();
    expect(linkedOrganizerId("?organizerId=../x")).toBeNull();
  });
});
