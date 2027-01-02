import {brand} from "@catch/brand";
import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleManageOrganizerBills, sampleManagePaymentIssues} from "../model/moneySamples";
import type {BillsController} from "../controllers/useBillsController";
import type {MoneyIssuesController} from "../controllers/useMoneyIssuesController";
import {MoneyScreen, type MoneyView} from "./MoneyScreen";

afterEach(cleanup);

const now = Date.parse("2026-11-18T12:00:00+05:30");
const month = sampleManageOrganizerBills({action: "list", month: "2026-10", organizerId: null,
  billId: null, expectedRevision: null, note: null}, now);
const open = sampleManagePaymentIssues({action: "list", view: "open", issueId: null, note: null}, now);

function billsController(organizerId: string, overrides: Partial<BillsController> = {}): BillsController {
  return {month: "2026-10", data: month, loadState: "ready", loadError: null, retry: () => undefined, filter: "all", search: "",
    rows: month.bills, selected: month.bills.find((bill) => bill.organizerId === organizerId) ?? null,
    isActing: false, actionError: null, setFilter: vi.fn(), setSearch: vi.fn(), select: vi.fn(),
    act: vi.fn(async () => true), generate: vi.fn(async () => true), ...overrides};
}

function issuesController(issueIndex: number, overrides: Partial<MoneyIssuesController> = {}): MoneyIssuesController {
  return {view: "open", data: open, loadState: "ready", loadError: null, retry: () => undefined, kind: "all", search: "",
    rows: open.issues, selected: open.issues[issueIndex] ?? null, next: open.issues[issueIndex + 1] ?? null,
    isActing: false, actionError: null, lastOutcome: null, setView: vi.fn(), setKind: vi.fn(),
    setSearch: vi.fn(), select: vi.fn(), confirmBooking: vi.fn(async () => true),
    sendRefund: vi.fn(async () => true), recordRefund: vi.fn(async () => true),
    close: vi.fn(async () => true), ...overrides};
}

function renderMoney(view: MoneyView, bills: BillsController, issues: MoneyIssuesController,
  handlers: Partial<{onOpenBill: (billId: string) => void}> = {}) {
  return render(
    <MoneyScreen
      bills={bills}
      detailOpen
      issues={issues}
      nowMillis={now}
      onCloseDetail={vi.fn()}
      onOpenBill={handlers.onOpenBill ?? vi.fn()}
      onOpenSettings={vi.fn()}
      onSelectBill={vi.fn()}
      onSelectIssue={vi.fn()}
      onViewChange={vi.fn()}
      view={view}
    />
  );
}

describe("Money", () => {
  it.each([["bills", "Bills could not be loaded"], ["issues", "Payment issues could not be loaded"]] as const)(
    "offers Try again when %s fail to load", (view, title) => {
      const retry = vi.fn();
      const failed = {data: null, loadState: "error" as const, rows: [], selected: null, retry};
      renderMoney(view, billsController("", failed), issuesController(0, failed));
      expect(screen.getByText(title)).toBeTruthy();
      fireEvent.click(screen.getByRole("button", {name: "Try again"}));
      expect(retry).toHaveBeenCalledOnce();
    });

  it("says how many refunds wait and their sum before any is sent", () => {
    const refund = open.issues.find((issue) => issue.canSendRefund)!;
    const two = [refund, {...refund, issueId: "payments:second", amountMinor: 50_050}];
    renderMoney("issues", billsController(""), issuesController(0, {data: {...open, issues: two}, rows: two}));
    // First, because a narrow header cuts off the end.
    expect(screen.getByText(/^2 refunds to send, ₹1,700\.50 · oldest/u)).toBeTruthy();
  });

  it.each([
    [{kind: "refund", status: "completed", canSendRefund: true}, /^Their account was deleted/u, "Send the refund"],
    [{kind: "refund", status: "reviewRequired", canSendRefund: false}, /^This can't be sent from here/u, "Close"],
    [{kind: "review", status: "completed", canSendRefund: false}, /^Nothing can be sent from here/u, "Close"],
    [{kind: "review", status: "completed", canSendRefund: false, canRecordRefund: true}, /^This booking was paid twice/u, "Record a refund made elsewhere"],
  ] as const)("says what to do about %o with the button it has", (patch, words, button) => {
    const issue = {...open.issues[0], source: "payments" as const, canConfirmBooking: false, canRecordRefund: false, ...patch};
    renderMoney("issues", billsController(""), issuesController(0, {rows: [issue], selected: issue, next: null}));
    expect(screen.getByText(words)).toBeTruthy();
    expect(screen.getByRole("button", {name: button})).toBeTruthy();
  });

  it("states a sent bill line by line and reminds with the note", () => {
    const bills = billsController("sample-lantern");
    renderMoney("bills", bills, issuesController(0));
    expect(screen.getByText("Commission at 4%")).toBeTruthy();
    expect(screen.getByText(`None: ${brand.name} is not GST-registered yet`)).toBeTruthy();
    expect(screen.getAllByText("Overdue 2 days").length).toBeGreaterThan(0);
    fireEvent.change(screen.getByRole("textbox", {name: /Note/u}), {target: {value: "Called Meher"}});
    fireEvent.click(screen.getByRole("button", {name: "Record a reminder"}));
    expect(bills.act).toHaveBeenCalledWith("remind", "Called Meher");
  });

  it("writes a bill off only after the dialog confirms", () => {
    const bills = billsController("sample-harbor");
    renderMoney("bills", bills, issuesController(0));
    fireEvent.click(screen.getByRole("button", {name: "Write off"}));
    expect(bills.act).not.toHaveBeenCalled();
    const dialog = screen.getByRole("dialog");
    fireEvent.click(within(dialog).getByRole("button", {name: "Write off"}));
    expect(bills.act).toHaveBeenCalledWith("writeOff", "");
  });

  it("holds a cycle bill that would go out automatically, and says so", () => {
    const padel = month.bills.find((bill) => bill.organizerId === "sample-padel")!;
    const automatic = {...padel, periodKind: "cycle" as const, cycleNumber: 3,
      autoSendAtMillis: Date.parse("2026-11-19T06:15:00+05:30")};
    const bills = billsController("sample-padel", {selected: automatic, rows: [automatic]});
    renderMoney("bills", bills, issuesController(0));
    expect(screen.getAllByText("Sends automatically 19 Nov").length).toBeGreaterThan(0);
    fireEvent.click(screen.getByRole("button", {name: "Hold from sending automatically"}));
    expect(bills.act).toHaveBeenCalledWith("hold", "");
    cleanup();
    const held = {...automatic, sendHold: {atMillis: now, byUid: "operator", note: "Disputed refund"}};
    const heldBills = billsController("sample-padel", {selected: held, rows: [held]});
    renderMoney("bills", heldBills, issuesController(0));
    expect(screen.getByText("On hold: Disputed refund")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Release the hold"}));
    expect(heldBills.act).toHaveBeenCalledWith("releaseHold", "");
  });

  it("says a bill of a host's first two cycles waits for staff, with no hold to place", () => {
    const padel = month.bills.find((bill) => bill.organizerId === "sample-padel")!;
    const first = {...padel, periodKind: "cycle" as const, cycleNumber: 1, autoSendAtMillis: null};
    renderMoney("bills", billsController("sample-padel", {selected: first, rows: [first]}), issuesController(0));
    expect(screen.getByText("Waits for staff: one of the host's first two billing cycles")).toBeTruthy();
    expect(screen.getByRole("button", {name: "Issue the bill"})).toBeTruthy();
    expect(screen.queryByRole("button", {name: "Hold from sending automatically"})).toBeNull();
  });

  it("takes a refund credit off the bill, line by line", () => {
    const padel = month.bills.find((bill) => bill.organizerId === "sample-padel")!;
    const credited = {...padel, periodKind: "cycle" as const, cycleNumber: 2, refundCredit: {
      availableMinor: 2_500, appliedMinor: 2_500, carriedForwardMinor: 0, lines: [{
        billId: "sample-padel_c2026-11-09", cycleNumber: 1, invoiceNumber: "2026-27/031",
        refundedMinor: 50_000, creditMinor: 2_500, appliedMinor: 2_500}]}};
    renderMoney("bills", billsController("sample-padel", {selected: credited, rows: [credited]}), issuesController(0));
    expect(screen.getByText("Refund credit")).toBeTruthy();
    expect(screen.getByText("₹25 owed from 2026-27/031 (₹500 refunded after it was sent)")).toBeTruthy();
    expect(screen.getByText("−₹25")).toBeTruthy();
  });

  it("states the WhatsApp messages a bill passes on, apart from the commission", () => {
    const padel = month.bills.find((bill) => bill.organizerId === "sample-padel")!;
    const charged = {...padel, periodKind: "cycle" as const, cycleNumber: 2, messages: {fromMillis: 0,
      toMillis: 1, count: 1_200, amountMinor: 13_800, gstMinor: 0, totalMinor: 13_800, byCategory: []}};
    renderMoney("bills", billsController("sample-padel", {selected: charged, rows: [charged]}), issuesController(0));
    expect(screen.getByText("WhatsApp messages")).toBeTruthy();
    expect(screen.getByText(/^1,200 delivered from .*Outside the cap and the free month$/u)).toBeTruthy();
    expect(screen.getByText("₹138")).toBeTruthy();
  });

  it("offers no decision on a paid bill", () => {
    renderMoney("bills", billsController("sample-moonmoth"), issuesController(0));
    expect(screen.queryByRole("button", {name: "Record a reminder"})).toBeNull();
    expect(screen.queryByRole("button", {name: "Write off"})).toBeNull();
  });

  it("confirms a paid booking from the issue's decision bar", () => {
    const issues = issuesController(0);
    renderMoney("issues", billsController("sample-lantern"), issues);
    expect(screen.getByText("Then: Refund asked, not sent")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Confirm the booking"}));
    expect(issues.confirmBooking).toHaveBeenCalledWith("");
  });

  it("checks a membership payment, which has no booking to confirm", () => {
    const issues = issuesController(0);
    const membership = {...issues.selected!, issueId: "membership:sample-m1", source: "membership" as const,
      title: "₹900 paid, membership not updated", subtitle: "A member · Lantern Regulars", eventId: null};
    renderMoney("issues", billsController("sample-lantern"), {...issues, selected: membership});
    expect(screen.getByText("Membership payment", {selector: "dd, dd *"})).toBeTruthy();
    expect(screen.getByText(/adds the period the member paid for/u)).toBeTruthy();
    expect(screen.queryByRole("button", {name: "Confirm the booking"})).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Check the payment"}));
    expect(issues.confirmBooking).toHaveBeenCalledWith("");
  });

  it("sends a due refund through the provider from the decision bar", () => {
    const issues = issuesController(1);
    renderMoney("issues", billsController("sample-lantern"), issues);
    fireEvent.click(screen.getByRole("button", {name: "Send the refund"}));
    expect(issues.sendRefund).toHaveBeenCalledWith("");
  });

  it("records a refund made elsewhere, or closes one, only with a note", () => {
    const issues = issuesController(1);
    renderMoney("issues", billsController("sample-lantern"), issues);
    const record = screen.getByRole("button", {name: "Record a refund made elsewhere"}) as HTMLButtonElement;
    const close = screen.getByRole("button", {name: "Close"}) as HTMLButtonElement;
    expect([record.disabled, close.disabled]).toEqual([true, true]);
    fireEvent.change(screen.getByRole("textbox", {name: /Note/u}), {target: {value: "Bank transfer, ref 4471"}});
    fireEvent.click(screen.getByRole("button", {name: "Record a refund made elsewhere"}));
    expect(issues.recordRefund).toHaveBeenCalledWith("Bank transfer, ref 4471");
    expect(issues.close).not.toHaveBeenCalled();
  });

  it("sends an unpaid-bill issue to its bill", () => {
    const onOpenBill = vi.fn();
    renderMoney("issues", billsController("sample-lantern"), issuesController(2), {onOpenBill});
    fireEvent.click(screen.getAllByRole("button", {name: "Open the bill"})[0]!);
    expect(onOpenBill).toHaveBeenCalledWith("sample-lantern_2026-10");
  });
});
