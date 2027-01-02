import {brand} from "@catch/brand";
import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleFinanceMonth} from "../api/financeMonthRepository";
import type {FinanceMonthController} from "../controllers/useFinanceMonthController";
import {FinanceScreen} from "./FinanceScreen";

afterEach(cleanup);

function controller(overrides: Partial<FinanceMonthController> = {}): FinanceMonthController {
  return {month: "2026-10", data: sampleFinanceMonth({month: "2026-10"}), loadState: "ready", loadError: null, retry: () => undefined,
    isSaving: false, isExporting: false, actionError: null, setMonth: vi.fn(),
    saveCost: vi.fn(async () => true), exportMonth: vi.fn(async () => null), ...overrides};
}

describe("Finance", () => {
  it("offers Try again when the month fails to load", () => {
    const retry = vi.fn();
    render(<FinanceScreen controller={controller({data: null, loadState: "error", loadError: null, retry})}
      latestMonth="2026-10" onExport={vi.fn()} onOpenBills={vi.fn()} />);
    expect(screen.getByText("This month could not be loaded")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(retry).toHaveBeenCalledOnce();
  });

  it("states the month line by line, with GST off", () => {
    render(<FinanceScreen controller={controller()} latestMonth="2026-10" onExport={vi.fn()} onOpenBills={vi.fn()} />);
    expect(screen.getByText(`Ticket sales through ${brand.name}`)).toBeTruthy();
    expect(screen.getByText(`What ${brand.name} earned`)).toBeTruthy();
    expect(screen.getByText("Not registered yet, so bills carry none. Settings → Payments")).toBeTruthy();
  });

  it("reads the books in the home currency, short for large sums, and names no provider", () => {
    render(<FinanceScreen controller={controller()} latestMonth="2026-10" onExport={vi.fn()} onOpenBills={vi.fn()} />);
    // The month's tile and its bar in the chart say the same.
    expect(screen.getAllByText("₹18L")).toHaveLength(2);
    expect(screen.getByRole("img", {name: /earned each month: .*₹/u})).toBeTruthy();
    expect(screen.getByText("−₹38,500")).toBeTruthy();
    expect(screen.getByText("What organizers kept before payment fees")).toBeTruthy();
    expect(screen.queryByText(/Razorpay/u)).toBeNull();
  });

  it("shows imported Meta and Google spend side by side, not editable", () => {
    render(<FinanceScreen controller={controller()} latestMonth="2026-10" onExport={vi.fn()} onOpenBills={vi.fn()} />);
    expect(screen.getByText("Ads · Meta")).toBeTruthy();
    expect(screen.getByText("From Meta each morning · 4 campaigns")).toBeTruthy();
    expect(screen.getByText("Ads · Google")).toBeTruthy();
    expect(screen.getByText("From Google Ads each morning · 2 campaigns")).toBeTruthy();
    expect(screen.getByText("₹60,800 of it ads")).toBeTruthy();
  });

  it("uses recorded message charges as the WhatsApp cost, and shows what bills passed on apart", () => {
    const month = sampleFinanceMonth({month: "2026-10"});
    const recorded = {...month, messages: {billedMinor: 41_300}, costs: {...month.costs, whatsappIsEstimate: false,
      whatsappMessages: 3_600, lines: [{category: "whatsapp" as const, amountMinor: 41_400,
        source: "recorded" as const, note: "3600 messages"}]}};
    render(<FinanceScreen controller={controller({data: recorded})} latestMonth="2026-10" onExport={vi.fn()} onOpenBills={vi.fn()} />);
    expect(screen.getByText("3,600 messages · recorded message by message until the invoice is entered")).toBeTruthy();
    expect(screen.getByText("Message charges passed on")).toBeTruthy();
    expect(screen.getByText("₹413")).toBeTruthy();
    // The invoice total starts empty: a recorded sum is not an entry to correct.
    fireEvent.click(screen.getByRole("button", {name: "Change"}));
    expect((within(screen.getByRole("dialog")).getByRole("textbox", {name: /Amount/u}) as HTMLInputElement).value).toBe("");
  });

  it("enters a cost by hand in rupees", () => {
    const value = controller();
    render(<FinanceScreen controller={value} latestMonth="2026-10" onExport={vi.fn()} onOpenBills={vi.fn()} />);
    fireEvent.click(screen.getAllByRole("button", {name: "Change"})[0]!);
    const dialog = screen.getByRole("dialog");
    fireEvent.change(within(dialog).getByRole("textbox", {name: /Amount/u}), {target: {value: "4600"}});
    fireEvent.click(within(dialog).getByRole("button", {name: "Save"}));
    expect(value.saveCost).toHaveBeenCalledWith(expect.any(String), 460_000, expect.any(String));
  });

  it("exports for the accountant and offers the last four months", () => {
    const onExport = vi.fn();
    const value = controller();
    render(<FinanceScreen controller={value} latestMonth="2026-10" onExport={onExport} onOpenBills={vi.fn()} />);
    fireEvent.click(screen.getByRole("button", {name: "Export for the accountant"}));
    expect(onExport).toHaveBeenCalled();
    fireEvent.change(screen.getByRole("combobox", {name: "Month"}), {target: {value: "2026-08"}});
    expect(value.setMonth).toHaveBeenCalledWith("2026-08");
  });
});
