import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, fireEvent, render as renderInto, renderHook, screen} from "@testing-library/react";
import {StrictMode, type ReactNode} from "react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {websiteCities} from "@content/markets";
import {signInCopy} from "@content/account";
import {nightPlanTryItCopy} from "@content/nightPlanTryIt";
import {tryItCopy} from "@content/tryIt";
import {setMarketingConsent} from "../../../shared/analytics/analytics";
import {provideSignInClient} from "../../account/model/signInClientContext";
import {eventFixtures, scriptedTryItClient, workspaceFixtures} from "../../../stories/fixtures/tryItCommands";
import {nightPlanFixtures} from "../../../stories/fixtures/nightPlanCommands";
import {nightPlanTryItNode} from "../ui/NightPlanTryIt";
import {tryItToolNode} from "../ui/TryItTool";
import {provideNightPlanDeps} from "./useNightPlanController";
import {useTryItSteps, type TryItProgress} from "./useTryItSteps";
import {provideTryItDeps} from "./useTryItToolController";

vi.mock("../../../shared/firebase/firebase", () => ({getWebsiteAppCheckToken: vi.fn(async () => "site-token")}));

const steps = () => (window.dataLayer ?? []).filter((entry) => String((entry as {event?: unknown}).event).startsWith("try_it_"))
  .map(({content_version: _version, ...entry}) => entry);
const mumbai = websiteCities.find((city) => city.slug === "mumbai")!;
const nothing: TryItProgress = {started: false, phoneAsked: false, resultShown: false};

beforeEach(() => {
  HTMLDialogElement.prototype.showModal = function showModal(this: HTMLDialogElement) {this.setAttribute("open", "");};
  HTMLDialogElement.prototype.close = function close(this: HTMLDialogElement) {this.removeAttribute("open");};
  window.localStorage.clear();
  window.dataLayer = [];
  window.history.replaceState(null, "", "/product/your-page/?utm_source=ig");
});
afterEach(cleanup);

const mount = (node: ReactNode) => renderInto(<StrictMode><QueryClientProvider client={new QueryClient()}>{node}</QueryClientProvider></StrictMode>);

describe("useTryItSteps", () => {
  it("records each step once, with the tool, the page and the city once known", () => {
    setMarketingConsent("analytics");
    window.dataLayer = [];
    const {rerender, result} = renderHook(({progress, cityId}: {progress: TryItProgress; cityId: string | null}) => useTryItSteps("report", progress, cityId),
      {initialProps: {progress: nothing, cityId: null as string | null}});
    expect(steps()).toEqual([]);
    rerender({progress: {...nothing, started: true}, cityId: null});
    rerender({progress: {...nothing, started: true, phoneAsked: true}, cityId: null});
    rerender({progress: {...nothing, started: true, phoneAsked: true}, cityId: mumbai.id});
    act(() => {result.current("code_sent"); result.current("code_sent");});
    rerender({progress: {started: true, phoneAsked: false, resultShown: true}, cityId: mumbai.id});
    act(() => result.current("claimed"));
    const page = {tool: "report", page_path: "/product/your-page/"};
    expect(steps()).toEqual([
      {event: "try_it_started", ...page},
      {event: "try_it_phone_asked", ...page},
      {event: "try_it_code_sent", ...page, city: "mumbai"},
      {event: "try_it_result_shown", ...page, city: "mumbai"},
      {event: "try_it_claimed", ...page, city: "mumbai"},
    ]);
  });

  it("records nothing without the analytics choice", () => {
    setMarketingConsent("essential");
    renderHook(() => useTryItSteps("guests", {started: true, phoneAsked: true, resultShown: true}, mumbai.id));
    expect(steps()).toEqual([]);
  });
});

describe("a tool's steps from start to claim", () => {
  it("records all five on a link tool, in order, never the link, the brand or the number", async () => {
    setMarketingConsent("analytics");
    window.dataLayer = [];
    const phone = {uid: "uidDriftwood", phoneNumber: "+919812345678"};
    const client = scriptedTryItClient({
      "workspace.ensure": {preview: [workspaceFixtures.previewExisting]},
      "event.import-from-link": {preview: [eventFixtures.previewed], apply: [eventFixtures.applied]},
    }, null);
    let confirmed = false;
    const signedInLater = {...client, caller: async () => confirmed ? phone : null};
    const signIn = {beginPhoneVerification: async () => ({confirm: async () => {confirmed = true;}, clear: () => undefined})};
    const form = {id: "try_event", requestKind: "tool", input: "url", label: "Link to an event", submitLabel: "Build my event page"} as const;
    mount(provideSignInClient(signIn as never, provideTryItDeps({client: signedInLater, wait: async () => undefined},
      tryItToolNode({form, tool: "event", placement: "split", pageId: "product_bookings", sectionId: "try"}))));
    fireEvent.change(screen.getByRole("textbox", {name: /Link to an event/u}), {target: {value: "events.example/salt-air"}});
    fireEvent.click(screen.getByRole("button", {name: "Build my event page"}));
    fireEvent.change(await screen.findByRole("textbox", {name: new RegExp(tryItCopy.account.brand, "u")}), {target: {value: "Driftwood Bay Runners"}});
    fireEvent.change(screen.getByRole("combobox", {name: new RegExp(tryItCopy.account.city, "u")}), {target: {value: mumbai.id}});
    fireEvent.click(screen.getByRole("button", {name: tryItCopy.account.continueWithPhone}));
    fireEvent.change(await screen.findByLabelText(new RegExp(signInCopy.phone, "u")), {target: {value: "9812345678"}});
    fireEvent.click(screen.getByRole("button", {name: signInCopy.sendCode}));
    fireEvent.change(await screen.findByLabelText(new RegExp(signInCopy.code, "u")), {target: {value: "123456"}});
    fireEvent.click(screen.getByRole("button", {name: signInCopy.verify}));
    fireEvent.click(await screen.findByRole("button", {name: tryItCopy.tools.event.confirm}));
    await screen.findByText(eventFixtures.applied.summary.headline);
    fireEvent.click(screen.getAllByRole("link", {name: /App Store|Google Play/u})[0]);
    expect(steps().map(({event, city}) => [event, city])).toEqual([["try_it_started", undefined], ["try_it_phone_asked", undefined],
      ["try_it_code_sent", "mumbai"], ["try_it_result_shown", "mumbai"], ["try_it_claimed", "mumbai"]]);
    expect(JSON.stringify(steps())).not.toMatch(/salt-air|Driftwood|98123/u);
  });

  it("skips the phone steps for a confirmed visitor, and counts the saved plan as the night tool's claim", async () => {
    setMarketingConsent("analytics");
    window.dataLayer = [];
    const draft = {uid: "uidDriftwood", eventId: "evtSaltAirSocialRun01", name: "Salt Air Social Run", localDate: "2026-11-23", localStartTime: "06:30"};
    const client = scriptedTryItClient({"night.plan": {preview: [nightPlanFixtures.previewed], apply: [nightPlanFixtures.applied]}});
    const form = {id: "try_night", requestKind: "tool", input: "text", label: "Your format", submitLabel: "Plan my night"} as const;
    mount(provideNightPlanDeps({client, remembered: {read: () => draft, write: () => undefined}}, nightPlanTryItNode({form, pageId: "product_room", sectionId: "try"})));
    fireEvent.change(screen.getByRole("combobox", {name: /Your format/u}), {target: {value: "run"}});
    fireEvent.change(screen.getByRole("textbox", {name: new RegExp(nightPlanTryItCopy.guests, "u")}), {target: {value: "32"}});
    fireEvent.click(screen.getByRole("button", {name: "Plan my night"}));
    fireEvent.click(await screen.findByRole("button", {name: nightPlanTryItCopy.save.action}));
    await screen.findByRole("heading", {name: `Saved on your draft “${draft.name}”.`});
    expect(steps().map(({event}) => event)).toEqual(["try_it_started", "try_it_result_shown", "try_it_claimed"]);
  });
});
