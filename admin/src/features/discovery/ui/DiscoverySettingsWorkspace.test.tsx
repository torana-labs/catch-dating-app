import {brand} from "@catch/brand";
import {act, cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import type {DiscoverySettingsController} from
  "../controllers/useDiscoverySettingsController";
import {DiscoverySettingsWorkspace} from "./DiscoverySettingsWorkspace";

afterEach(cleanup);

const onCatchOnly = {onCatch: true, notOnCatch: false};
const defaults = {
  surfaces: {homeOrganizers: onCatchOnly, cityOrganizers: onCatchOnly,
    plans: onCatchOnly, totals: onCatchOnly},
  homeOrganizersMinimum: 1,
  homeClaimAction: false,
};

function controller(
  overrides: Partial<DiscoverySettingsController> = {}
): DiscoverySettingsController {
  return {
    snapshot: {
      settings: {...defaults,
        surfaces: {...defaults.surfaces,
          plans: {onCatch: true, notOnCatch: true}},
        homeOrganizersMinimum: 3,
        updatedAtMillis: Date.parse("2026-11-18T06:30:00.000Z"),
        updatedByUid: "owner-1"},
      defaults,
    },
    loadState: "ready",
    refresh: vi.fn(),
    isSaving: false,
    canEdit: true,
    save: vi.fn(async () => true),
    ...overrides,
  };
}

describe("DiscoverySettingsWorkspace", () => {
  it("draws two switches per rule and states the fixed rules", () => {
    render(<DiscoverySettingsWorkspace currentUserUid="owner-1"
      settings={controller()} />);
    expect(screen.getByRole("switch",
      {name: `Homepage organizers band: on ${brand.name.toLowerCase()}`}).getAttribute("aria-checked"))
      .toBe("true");
    expect(screen.getByRole("switch",
      {name: `Homepage organizers band: not on ${brand.name.toLowerCase()} yet`})
      .getAttribute("aria-checked")).toBe("false");
    // Four rules, two audiences, and the claim button.
    expect(screen.getAllByRole("switch")).toHaveLength(9);
    expect(screen.getByText(/organizer search always include/u))
      .toBeTruthy();
    expect(screen.getByText(/Last changed .* by you\./u)).toBeTruthy();
  });

  it("flips a rule with its switch", () => {
    const settings = controller();
    render(<DiscoverySettingsWorkspace currentUserUid="owner-1"
      settings={settings} />);
    const claim = screen.getByRole("switch",
      {name: "“Claim your page” button on the guest homepage"});
    fireEvent.click(claim);
    expect(claim.getAttribute("aria-checked")).toBe("true");
    expect(screen.getByText("Unsaved changes")).toBeTruthy();
  });

  it("keeps a rule changed while an earlier one saves", async () => {
    let done!: (saved: boolean) => void;
    const settings = controller({save: vi.fn(() => new Promise<boolean>((resolve) => {done = resolve;}))});
    render(<DiscoverySettingsWorkspace currentUserUid="owner-1" settings={settings} />);
    const claim = screen.getByRole("switch", {name: "“Claim your page” button on the guest homepage"});
    fireEvent.click(claim);
    fireEvent.click(screen.getByRole("button", {name: "Save"}));
    const band = screen.getByRole("switch", {name: `Homepage organizers band: not on ${brand.name.toLowerCase()} yet`});
    fireEvent.click(band);
    await act(async () => done(true));
    expect(band.getAttribute("aria-checked")).toBe("true");
    expect(screen.getByText("Unsaved changes")).toBeTruthy();
  });

  it("resets the form to the defaults and saves only on Save", async () => {
    const settings = controller();
    render(<DiscoverySettingsWorkspace currentUserUid="owner-1"
      settings={settings} />);
    expect(screen.getByRole("button", {name: "Save"})).toHaveProperty("disabled", true);
    fireEvent.click(screen.getByRole("button", {name: "Reset to defaults"}));
    expect(settings.save).not.toHaveBeenCalled();
    expect(screen.getByText("Unsaved changes")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Save"}));
    expect(settings.save).toHaveBeenCalledWith(defaults);
  });

  it("holds Save while the band minimum is out of range", () => {
    render(<DiscoverySettingsWorkspace currentUserUid="owner-1"
      settings={controller()} />);
    fireEvent.change(screen.getByRole("textbox",
      {name: /at least/u}), {target: {value: "40"}});
    expect(screen.getByText("Choose a number from 1 to 24"))
      .toBeTruthy();
    expect(screen.getByRole("button", {name: "Save"})).toHaveProperty("disabled", true);
  });

  it("is read-only for everyone but the owner", () => {
    render(<DiscoverySettingsWorkspace currentUserUid="ops-1"
      settings={controller({canEdit: false})} />);
    expect(screen.queryByRole("button", {name: "Save"})).toBeNull();
    for (const control of screen.getAllByRole("switch")) {
      expect(control).toHaveProperty("disabled", true);
    }
    expect(screen.getByText("Only the owner can change discovery settings."))
      .toBeTruthy();
    expect(screen.getByText(/by an owner\./u)).toBeTruthy();
  });

  it("says when the defaults were never changed", () => {
    const settings = controller();
    settings.snapshot = {...settings.snapshot!, settings: {...defaults,
      updatedAtMillis: null, updatedByUid: null}};
    render(<DiscoverySettingsWorkspace currentUserUid="owner-1"
      settings={settings} />);
    expect(screen.getByText("Defaults, never changed.")).toBeTruthy();
    expect(screen.getByRole("button", {name: "Reset to defaults"}))
      .toHaveProperty("disabled", true);
  });
});
