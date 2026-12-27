import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {afterEach, beforeAll, beforeEach, describe, expect, it, vi} from "vitest";
import {AdminPendingOperationProvider} from
  "../../../shared/pendingOperation";
import {resetSampleSafety} from "../../../shared/api/sampleSafety";
import {listAccessApplications, loadAccessApplicationDetails} from
  "../api/accessReviewRepository";
import {loadAccountActions, loadSafetySettings} from
  "../api/accountSafetyRepository";
import {loadSafetyTriageItem, loadSafetyTriageSnapshot} from
  "../api/safetyTriageRepository";
import {SafetyRouteScreen} from "./SafetyRouteScreen";
import type {SafetyView} from "./SafetyScreen";

vi.mock("../api/accessReviewRepository", async (importActual) => {
  const actual = await importActual<
    typeof import("../api/accessReviewRepository")>();
  return {...actual,
    listAccessApplications: vi.fn(actual.listAccessApplications),
    loadAccessApplicationDetails: vi.fn(actual.loadAccessApplicationDetails)};
});
vi.mock("../api/accountSafetyRepository", async (importActual) => {
  const actual = await importActual<
    typeof import("../api/accountSafetyRepository")>();
  return {...actual, loadAccountActions: vi.fn(actual.loadAccountActions),
    loadSafetySettings: vi.fn(actual.loadSafetySettings)};
});
vi.mock("../api/safetyTriageRepository", async (importActual) => {
  const actual = await importActual<
    typeof import("../api/safetyTriageRepository")>();
  return {...actual, loadSafetyTriageItem: vi.fn(actual.loadSafetyTriageItem),
    loadSafetyTriageSnapshot: vi.fn(actual.loadSafetyTriageSnapshot)};
});
const dropped = new Error("The connection dropped.");

// One client per test. No read or render may outlive the test: React work that
// runs after jsdom is torn down fails the run with "window is not defined",
// even when every test passed.
let queryClient: QueryClient;

function mount(props: {view?: SafetyView; selectedTargetPath?: string | null;
  selectedActionId?: string | null; adminRoles?: string[]}) {
  const onNavigate = vi.fn();
  render(
    <QueryClientProvider client={queryClient}>
      <AdminPendingOperationProvider>
        <SafetyRouteScreen
          adminRoles={props.adminRoles ?? ["support"]}
          onError={vi.fn()}
          onNavigate={onNavigate}
          onNotice={vi.fn()}
          selectedActionId={props.selectedActionId ?? null}
          selectedTargetPath={props.selectedTargetPath ?? null}
          view={props.view ?? "open"}
        />
      </AdminPendingOperationProvider>
    </QueryClientProvider>
  );
  return onNavigate;
}

describe("SafetyScreen", () => {
  beforeAll(() => {
    HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
    HTMLDialogElement.prototype.close = function close() { this.open = false; };
  });

  beforeEach(() => {
    resetSampleSafety();
    queryClient = new QueryClient();
  });

  afterEach(async () => {
    cleanup();
    await waitFor(() => expect(queryClient.isFetching()).toBe(0),
      {timeout: 5000});
    queryClient.clear();
  });


  it("opening a report by its link shows the case beside the whole queue", async () => {
    mount({selectedTargetPath: "reports/report-2"});
    expect(await screen.findByRole("heading", {name: /Possible fake profile/}, {timeout: 4000})).toBeTruthy();
    await waitFor(() => expect(screen.getByRole("heading", {name: /Safety\s*7/})).toBeTruthy(), {timeout: 4000});
  });

  it("says so when a linked case has left the queue", async () => {
    queryClient.setDefaultOptions({queries: {retry: false}});
    vi.mocked(loadSafetyTriageItem).mockRejectedValueOnce(Object.assign(
      new Error("Safety queue item not found."), {code: "functions/not-found"}));
    mount({selectedTargetPath: "reports/no-such-report"});
    expect(await screen.findByText("This case is no longer available.", {}, {timeout: 4000})).toBeTruthy();
  });

  it("lists open cases with launch access and opens one in the URL",
    async () => {
      const onNavigate = mount({});
      await screen.findByRole("table", {name: "Open safety cases"});
      expect(screen.getAllByText("Access").length).toBeGreaterThan(0);
      fireEvent.click(screen.getAllByRole("row")[1]);
      expect(onNavigate).toHaveBeenCalledWith(
        expect.stringMatching(/^\/safety\/.+/u));
    });

  it("shows account actions and an appeal its decider cannot review",
    async () => {
      mount({view: "appeals", selectedActionId: "sample-action-vikram",
        adminRoles: ["adminOwner"]});
      await waitFor(() => expect(screen.getByText("Their appeal"))
        .toBeTruthy());
      expect(screen.getByText(/someone else reviews the appeal/u))
        .toBeTruthy();
    });

  describe("when a part did not load", () => {
    beforeEach(() => queryClient.setDefaultOptions({queries: {retry: false}}));

    it("names the missing part beside the cases it has, and counts neither",
      async () => {
        vi.mocked(listAccessApplications).mockRejectedValueOnce(dropped);
        mount({});
        await screen.findByRole("table", {name: "Open safety cases"});
        await screen.findByText("Launch access applications could not be loaded");
        expect(screen.queryByText("Reports and flags could not be loaded"))
          .toBeNull();
        expect(screen.getByRole("heading", {name: "Safety"})).toBeTruthy();
        fireEvent.click(screen.getByRole("button", {name: "Try again"}));
        await waitFor(() => expect(screen.getByRole("heading",
          {name: /Safety\s*7/})).toBeTruthy());
      });

    it("never says nothing is waiting when both queues failed", async () => {
      vi.mocked(listAccessApplications).mockRejectedValueOnce(dropped);
      vi.mocked(loadSafetyTriageSnapshot).mockRejectedValueOnce(dropped);
      mount({});
      await screen.findByText("Reports and flags could not be loaded");
      await screen.findByText("Launch access applications could not be loaded");
      expect(screen.queryByText(/is waiting\./u)).toBeNull();
    });

    it("tells a case that failed to load from one that is gone", async () => {
      vi.mocked(loadSafetyTriageItem).mockRejectedValueOnce(dropped);
      mount({selectedTargetPath: "reports/report-2"});
      await screen.findByText("This case could not be loaded");
      expect(screen.queryByText("This case is no longer available."))
        .toBeNull();
      fireEvent.click(screen.getByRole("button", {name: "Try again"}));
      expect(await screen.findByRole("heading",
        {name: /Possible fake profile/})).toBeTruthy();
    });

    it("says an application outside the list did not load", async () => {
      vi.mocked(loadAccessApplicationDetails).mockRejectedValueOnce(dropped);
      mount({selectedTargetPath: "accessApplications/outside-the-list"});
      expect(await screen.findByText("This application could not be loaded"))
        .toBeTruthy();
    });

    it("says account actions did not load and leaves out their count",
      async () => {
        vi.mocked(loadAccountActions).mockRejectedValue(dropped);
        mount({view: "actions"});
        await screen.findByText("Account actions could not be loaded");
        expect(screen.queryByText("No account actions are in force."))
          .toBeNull();
        expect(screen.getByRole("heading", {name: "Safety"})).toBeTruthy();
        vi.mocked(loadAccountActions).mockReset();
      });

    it("says the rules did not load instead of an empty picker", async () => {
      vi.mocked(loadSafetySettings).mockRejectedValueOnce(dropped);
      mount({selectedTargetPath: "reports/report-2"});
      fireEvent.click(await screen.findByRole("button",
        {name: "Act on the account"}));
      await screen.findByText("The rules could not be loaded");
      expect(screen.queryByText("Rule broken")).toBeNull();
      fireEvent.click(screen.getByRole("button", {name: "Try again"}));
      expect(await screen.findByText("Rule broken")).toBeTruthy();
    });
  });
});
