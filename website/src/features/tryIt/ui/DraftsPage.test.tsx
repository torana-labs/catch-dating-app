import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, fireEvent, render as renderInto, renderHook, screen, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {interpolateContent as fill} from "@content/interpolate";
import {tryItCopy} from "@content/tryIt";
import {tryItDraftsPageCopy as copy} from "@content/tryItDrafts";
import {scriptedTryItClient, workspaceFixtures} from "../../../stories/fixtures/tryItCommands";
import {fixtureDrafts, scriptedDraftsClient} from "../../../stories/fixtures/tryItDrafts";
import {provideTryItDraftsClient, useDraftsPageController, type DraftsPageController} from "../controllers/useTryItDrafts";
import {tryItSessionDraft} from "../controllers/useTryItToolController";
import type {TryItDraftsClient} from "../model/tryItDrafts";
import {DraftsView} from "./DraftsPage";

const auth = vi.hoisted(() => ({user: null as {uid: string; phoneNumber: string | null} | null}));
vi.mock("../../../shared/firebase/firebase", () => ({
  watchWebsiteAccountAuthState: (listener: (user: unknown) => void) => {
    listener(auth.user);
    return () => undefined;
  },
}));
beforeEach(() => {
  auth.user = {uid: "uidDriftwood", phoneNumber: "+919812345678"};
  window.sessionStorage.clear();
});
afterEach(cleanup);

const noop = () => undefined;
const page: DraftsPageController = {phase: "ready", drafts: fixtureDrafts, phone: "+919812345678", keep: noop, keeping: "idle", remember: noop, refresh: noop};
const wrap = (node: ReactNode) => <QueryClientProvider client={new QueryClient()}>{node}</QueryClientProvider>;

function controller(client: TryItDraftsClient, commands = scriptedTryItClient({})) {
  const queries = new QueryClient();
  return renderHook(() => useDraftsPageController({client: commands}), {wrapper: ({children}: {children: ReactNode}) =>
    <QueryClientProvider client={queries}>{provideTryItDraftsClient(client, children)}</QueryClientProvider>}).result;
}

describe("Your drafts", () => {
  it("shows the page, the events with their guests, the forms and how to claim them", () => {
    renderInto(wrap(<DraftsView {...page} />));
    expect(screen.getByRole("heading", {level: 1, name: copy.title})).toBeTruthy();
    expect(screen.getByText(fill(copy.keep.until, {date: "30 January"}))).toBeTruthy();
    expect(screen.getByText(/32 guests/u)).toBeTruthy();
    expect(screen.getByText(/1 guest$/u)).toBeTruthy();
    expect(screen.getByText("Runner sign-up")).toBeTruthy();
    expect(screen.getByRole("heading", {name: tryItCopy.claimInHost.title})).toBeTruthy();
  });

  it("hands an upcoming draft to the tools that work on one, and offers neither for a night that passed", () => {
    const remember = vi.fn();
    renderInto(wrap(<DraftsView {...page} remember={remember} />));
    expect(screen.queryByRole("link", {name: fill(copy.events.planFor, {name: "Sunday Supper"})})).toBeNull();
    const plan = screen.getByRole("link", {name: fill(copy.events.planFor, {name: "Salt Air Social Run"})});
    expect(plan.getAttribute("href")).toBe("/product/the-room/#try");
    fireEvent.click(plan);
    expect(remember).toHaveBeenCalledWith(fixtureDrafts.events[0]);
  });

  it("says whether keeping them longer worked", () => {
    renderInto(wrap(<DraftsView {...page} keeping="done" />));
    expect(screen.getByText(fill(copy.keep.done, {date: "30 January"}))).toBeTruthy();
    cleanup();
    renderInto(wrap(<DraftsView {...page} keeping="failed" />));
    expect(screen.getByText(copy.keep.failed)).toBeTruthy();
  });

  it("offers no longer keep for drafts nothing deletes", () => {
    renderInto(wrap(<DraftsView {...page} drafts={{...fixtureDrafts, deletesAt: null}} keep={null} />));
    expect(screen.getByText(copy.kept)).toBeTruthy();
    expect(screen.queryByRole("button", {name: copy.keep.action})).toBeNull();
  });

  it("asks for the sign-in, the phone, or says there is nothing for this number", () => {
    renderInto(wrap(<DraftsView {...page} drafts={null} phase="signedOut" />));
    expect(screen.getByRole("button", {name: copy.signedOut.action})).toBeTruthy();
    cleanup();
    renderInto(wrap(<DraftsView {...page} drafts={null} phase="phoneNeeded" />));
    expect(screen.getByRole("button", {name: copy.phoneNeeded.action})).toBeTruthy();
    cleanup();
    renderInto(wrap(<DraftsView {...page} drafts={null} phase="empty" />));
    expect(screen.getByText(copy.empty.title)).toBeTruthy();
  });
});

describe("the drafts page's data", () => {
  it("opens with the account's phone, and only asks once there is one", async () => {
    auth.user = {uid: "uidDriftwood", phoneNumber: null};
    const read = vi.fn(scriptedDraftsClient().read);
    expect(controller({read, sendLink: async () => "sent"}).current.phase).toBe("phoneNeeded");
    auth.user = null;
    expect(controller({read, sendLink: async () => "sent"}).current.phase).toBe("signedOut");
    expect(read).not.toHaveBeenCalled();
    auth.user = {uid: "uidDriftwood", phoneNumber: "+919812345678"};
    const result = controller({read, sendLink: async () => "sent"});
    await waitFor(() => expect(result.current.phase).toBe("ready"));
  });

  it("tells no drafts from a failed read", async () => {
    const none = controller(scriptedDraftsClient({...fixtureDrafts, organizer: null, deletesAt: null, events: [], forms: []}));
    await waitFor(() => expect(none.current.phase).toBe("empty"));
    const failed = controller(scriptedDraftsClient(new Error("offline")));
    await waitFor(() => expect(failed.current.phase).toBe("failed"));
  });

  it("keeps the drafts longer with the workspace command, the same request until it goes through", async () => {
    const commands = scriptedTryItClient({"workspace.ensure": {apply: [{problem: "offline"}, workspaceFixtures.applied]}});
    const result = controller(scriptedDraftsClient(), commands);
    await waitFor(() => expect(result.current.keep).not.toBeNull());
    act(() => result.current.keep!());
    await waitFor(() => expect(result.current.keeping).toBe("failed"));
    act(() => result.current.keep!());
    await waitFor(() => expect(result.current.keeping).toBe("done"));
    expect(commands.calls.map((call) => [call.commandId, call.mode, call.input])).toEqual([0, 1].map(() =>
      ["workspace.ensure", "apply", {organizerName: "Driftwood Bay Runners", marketId: "in-mh-mumbai"}]));
    expect(new Set(commands.calls.map((call) => call.idempotencyKey)).size).toBe(1);
  });

  it("remembers a draft for this tab, under this account, as the tools read it", async () => {
    const result = controller(scriptedDraftsClient());
    await waitFor(() => expect(result.current.phase).toBe("ready"));
    act(() => result.current.remember(fixtureDrafts.events[0]));
    expect(tryItSessionDraft.read()).toEqual({uid: "uidDriftwood", eventId: fixtureDrafts.events[0].eventId, name: "Salt Air Social Run",
      localDate: "2099-11-22", localStartTime: "06:30"});
  });
});
