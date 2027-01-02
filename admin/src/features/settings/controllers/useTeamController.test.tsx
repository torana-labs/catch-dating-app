import {act, cleanup, fireEvent, render, renderHook, screen, waitFor} from "@testing-library/react";
import {describe, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import {jobOf, rolesForJob} from "../model/teamJobs";
import {loadAdminRoleAssignments} from "../api/teamRepository";
import {TeamSettingsWorkspace} from "../ui/TeamSettingsWorkspace";
import {useTeamController} from "./useTeamController";

vi.mock("../api/teamRepository", async (importActual) => {
  const actual = await importActual<typeof import("../api/teamRepository")>();
  return {...actual, loadAdminRoleAssignments: vi.fn(actual.loadAdminRoleAssignments)};
});

function TeamPage() {
  const team = useTeamController({currentUserUid: "admin-owner", onError: vi.fn(), onNotice: vi.fn(), selectedUid: null});
  return <TeamSettingsWorkspace onClosePerson={vi.fn()} onOpenPerson={vi.fn()} team={team} />;
}

describe("team jobs", () => {
  it("reads every claim as one of three jobs", () => {
    expect(jobOf(["adminOwner", "support"])).toBe("owner");
    expect(jobOf(["safetyReviewer"])).toBe("ops");
    expect(jobOf(["admin"])).toBe("ops");
    expect(jobOf(["salesStaff"])).toBe("sales");
    expect(jobOf([])).toBe("none");
    expect(rolesForJob("ops")).toEqual(["support"]);
    expect(rolesForJob("none")).toEqual([]);
  });
});

describe("useTeamController", () => {
  it("lists the team and changes one person's job with a note",
    async () => {
      const {wrapper} = createQueryHarness();
      const onNotice = vi.fn();
      const {result} = renderHook(() => useTeamController({
        currentUserUid: "admin-owner", onError: vi.fn(), onNotice,
        selectedUid: "support-ops"}), {wrapper});
      await waitFor(() => expect(result.current.loadState).toBe("ready"));
      expect(result.current.members.length).toBeGreaterThan(0);
      await waitFor(() => expect(result.current.selected).not.toBeNull());
      expect(result.current.validationIssue).toBe("Choose a different job.");
      act(() => result.current.setJob("sales"));
      expect(result.current.validationIssue).toBe("Say why first.");
      act(() => result.current.setNote("Moving to sales."));
      expect(result.current.validationIssue).toBeNull();
      await act(async () => {
        expect(await result.current.save()).toBe(true);
      });
      expect(onNotice).toHaveBeenCalledWith("Saved. It can take up to an hour to reach every page they have open. Tell them yourself.");
    });

  it("refuses to take the owner's own owner role away", async () => {
    const {wrapper} = createQueryHarness();
    const {result} = renderHook(() => useTeamController({
      currentUserUid: "admin-owner", onError: vi.fn(), onNotice: vi.fn(),
      selectedUid: "admin-owner"}), {wrapper});
    await waitFor(() => expect(result.current.selected).not.toBeNull());
    act(() => result.current.setJob("ops"));
    expect(result.current.validationIssue)
      .toBe("You can't remove your own owner role.");
  });

  it("keeps what is on screen when a refresh fails", async () => {
    const {client, wrapper} = createQueryHarness();
    const {result} = renderHook(() => useTeamController({currentUserUid: "admin-owner", onError: vi.fn(), onNotice: vi.fn(), selectedUid: null}), {wrapper});
    await waitFor(() => expect(result.current.loadState).toBe("ready"));
    await act(async () => {
      await Promise.allSettled(client.getQueryCache().getAll().map((query) =>
        query.fetch({...query.options, queryFn: () => Promise.reject(new Error("The connection dropped."))})));
      await new Promise((done) => setTimeout(done));
    });
    expect(result.current.loadState).toBe("ready");
  });
});

describe("Settings → Team and roles", () => {
  it("says the team did not load instead of counting nobody", async () => {
    vi.mocked(loadAdminRoleAssignments).mockRejectedValueOnce(new Error("The connection dropped."));
    const {wrapper: Wrapper} = createQueryHarness();
    render(<Wrapper><TeamPage /></Wrapper>);
    await screen.findByText("The team could not be loaded");
    expect(screen.queryByText("People · 0")).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(await screen.findByText(/^People · [1-9]/u)).toBeTruthy();
    cleanup();
  });
});
