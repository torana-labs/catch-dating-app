import {brand} from "@catch/brand";
import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import type {CommercialTerms} from "../../../generated/contracts/commercialTerms";
import {ownerDecisionCommercialTerms} from "../../../shared/domain/commercialTermsDecision";
import type {CommercialTermsController} from "../controllers/useCommercialTermsController";
import type {PaymentRoutingController} from "../controllers/usePaymentRoutingController";
import type {PaymentSettingsController} from "../controllers/usePaymentSettingsController";
import {renderCreditEditor, renderPaymentsOverview} from "./paymentsSettingsPanels";

afterEach(cleanup);

const terms = {scope: "platform", organizerId: null, canManage: true, listing: null, loadState: "ready",
  loadError: null, editor: null, isSaving: false, searchText: "", searchState: "idle", searchMatches: [],
  refresh: vi.fn(), startEdit: vi.fn(), startFromOwnerDecision: vi.fn(), cancelEdit: vi.fn(), setField: vi.fn(),
  setInherited: vi.fn(), setReason: vi.fn(), review: vi.fn(() => true), backToEdit: vi.fn(),
  save: vi.fn(async () => true), setSearchText: vi.fn(), search: vi.fn()} as CommercialTermsController;
const routing = {canManage: true, scope: null, setScope: vi.fn(), policy: null, loadState: "loading", loadError: null, editor: null,
  isSaving: false, confirmed: false, refresh: vi.fn(), startEdit: vi.fn(), cancelEdit: vi.fn(),
  setPurpose: vi.fn(), review: vi.fn(() => true), backToEdit: vi.fn(), setTyped: vi.fn(),
  save: vi.fn(async () => true)} as PaymentRoutingController;

function money(): PaymentSettingsController {
  return {state: {revision: 2, settings: {gstRegistered: false, gstRateBasisPoints: 1800, billDueDayOfMonth: 15,
    nominatorCredit: {rateBasisPoints: 1000, months: 12, lapseDays: 90, minimumPayoutMinor: 50_000,
      payoutDayOfMonth: 10, earningRoles: ["partner", "guest", "organizer"]}},
  updatedAtMillis: null, updatedByUid: null, nextInvoiceNumber: "2026-27/032"},
  loadState: "ready", loadError: null, isSaving: false, saveError: null, save: vi.fn(async () => true)};
}

function renderPayments(value: PaymentSettingsController, onEdit = vi.fn(), onExport = vi.fn()) {
  render(<>{renderPaymentsOverview({terms, routing, money: value, isExporting: false, lastMonthLabel: "October", onEdit, onExport})}</>);
}

describe("Settings → Payments", () => {
  it("states the credit rule and the next invoice number", () => {
    renderPayments(money());
    expect(screen.getByText(`10% of what the organizer pays ${brand.name}`)).toBeTruthy();
    expect(screen.getByText("Next: 2026-27/032")).toBeTruthy();
    expect(screen.getByText(`Off: bills carry no GST. Turn on only when the accountant says ${brand.name} must register.`)).toBeTruthy();
  });

  it("turns GST on only after the dialog confirms", async () => {
    const value = money();
    renderPayments(value);
    fireEvent.click(screen.getByRole("checkbox", {name: "GST registered"}));
    expect(value.save).not.toHaveBeenCalled();
    fireEvent.click(within(screen.getByRole("dialog")).getByRole("button", {name: "Turn GST on"}));
    expect(value.save).toHaveBeenCalledTimes(1);
    const change = vi.mocked(value.save).mock.calls[0]![0];
    expect(change(value.state!.settings).gstRegistered).toBe(true);
  });

  it("says that bills include GST when the saved terms do, and add it when they don't", () => {
    const registered = money();
    registered.state!.settings.gstRegistered = true;
    const withTerms = (taxTreatment: "inclusive" | "exclusive") => {
      const saved = {...ownerDecisionCommercialTerms,
        commission: {...ownerDecisionCommercialTerms.commission, taxTreatment}};
      render(<>{renderPaymentsOverview({terms: {...terms, listing: {platform: {revision: 2, updatedAtMillis: 1, updatedByUid: "staff", reason: "Fixture",
        terms: saved}, overrides: [], history: []}} as unknown as typeof terms, routing, money: registered, isExporting: false,
        lastMonthLabel: "October", onEdit: vi.fn(), onExport: vi.fn()})}</>);
    };
    withTerms("inclusive");
    expect(screen.getByText("On: bills include GST at 18%. Nothing is added on top.")).toBeTruthy();
    cleanup();
    withTerms("exclusive");
    expect(screen.getByText("On: bills add GST at 18%.")).toBeTruthy();
  });

  it("downloads the monthly export and opens the credit editor", () => {
    const onEdit = vi.fn();
    const onExport = vi.fn();
    renderPayments(money(), onEdit, onExport);
    fireEvent.click(screen.getByRole("button", {name: "Download"}));
    expect(onExport).toHaveBeenCalled();
    fireEvent.click(screen.getAllByRole("button", {name: "Change"})[0]!);
    expect(onEdit).toHaveBeenCalled();
  });

  it("saves a new credit rate and refuses one out of range", async () => {
    const value = money();
    const onDone = vi.fn();
    render(<>{renderCreditEditor(value, onDone)}</>);
    const rate = screen.getByRole("textbox", {name: /Credit, of what/u});
    fireEvent.change(rate, {target: {value: "80"}});
    expect((screen.getByRole("button", {name: "Save"}) as HTMLButtonElement).disabled).toBe(true);
    fireEvent.change(rate, {target: {value: "12.5"}});
    fireEvent.click(screen.getByRole("button", {name: "Save"}));
    await vi.waitFor(() => expect(onDone).toHaveBeenCalled());
    const change = vi.mocked(value.save).mock.calls[0]![0];
    expect(change(value.state!.settings).nominatorCredit.rateBasisPoints).toBe(1250);
  });

  it("lists what changed in the terms, newest first, with the reason given", () => {
    const first = ownerDecisionCommercialTerms as CommercialTerms;
    const lower = {...first, commission: {...first.commission, rateBasisPoints: 400}};
    const entry = (revision: number, next: CommercialTerms, reason: string) =>
      ({revision, terms: next, reason, actorUid: "owner", createdAtMillis: Date.UTC(2026, 10, revision)});
    const history = [entry(5, lower, "Back to four"), entry(4, first, "Five again"), entry(3, lower, "Lower for launch"),
      entry(2, first, "Checked again"), entry(1, first, "Starting terms")];
    const listing = {platform: null, history, historyComplete: true, overrides: [], overridesComplete: true} as unknown as CommercialTermsController["listing"];
    render(<>{renderPaymentsOverview({terms: {...terms, listing}, routing, money: money(), isExporting: false,
      lastMonthLabel: "October", onEdit: vi.fn(), onExport: vi.fn()})}</>);
    expect(screen.getByText("Back to four")).toBeTruthy();
    expect(screen.getAllByText("Commission rate")).toHaveLength(3);
    expect(screen.queryByText("Starting terms")).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Show all 5"}));
    expect(screen.getByText("Starting terms")).toBeTruthy();
    expect(screen.getByText("First saved")).toBeTruthy();
    expect(screen.getByText("Nothing changed")).toBeTruthy();
  });

  it("says what did not load in every section, never Not set", () => {
    const failed = {loadState: "error" as const, loadError: "The connection dropped."};
    const value = {...money(), ...failed, state: null, refresh: vi.fn()};
    const noTerms = {...terms, ...failed, refresh: vi.fn()};
    const noRouting = {...routing, ...failed, refresh: vi.fn()};
    render(<>{renderPaymentsOverview({terms: noTerms, routing: noRouting, money: value, isExporting: false,
      lastMonthLabel: "October", onEdit: vi.fn(), onExport: vi.fn()})}</>);
    expect(screen.getAllByText("The connection dropped.")).toHaveLength(4);
    expect(screen.queryByText("Not set")).toBeNull();
    expect(screen.queryByText("Not saved yet")).toBeNull();
    expect(screen.getByText("Partner credit, tax and invoices")).toBeTruthy();
    expect(screen.getByText("Organizers on their own terms")).toBeTruthy();
    screen.getAllByRole("button", {name: "Try again"}).forEach((button) => fireEvent.click(button));
    expect(noTerms.refresh).toHaveBeenCalledTimes(2);
    expect(noRouting.refresh).toHaveBeenCalledTimes(1);
    expect(value.refresh).toHaveBeenCalledTimes(1);
  });

  it("says the credit editor's settings did not load", () => {
    render(<>{renderCreditEditor({...money(), state: null, loadState: "error", loadError: "The connection dropped.", refresh: vi.fn()}, vi.fn())}</>);
    expect(screen.getByText("The connection dropped.")).toBeTruthy();
    expect(screen.getByRole("button", {name: "Try again"})).toBeTruthy();
  });
});
