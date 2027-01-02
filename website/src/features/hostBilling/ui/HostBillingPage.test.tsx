import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";
vi.mock("../../../shared/firebase/firebase", () => ({invokeHostBillingCallable: vi.fn(), watchWebsiteAccountAuthState: vi.fn(() => () => undefined)}));
vi.mock("../../account/ui/SignInSheet", async () => {
  const {CatchButton} = await import("@catch/web-ui");
  return {SignInButton: ({label}: {label: string}) => <CatchButton label={label} onPressed={() => undefined} />};
});
import {hostBillingCopy as copy} from "../../../content/hostBilling";
import {HostBillingView} from "./HostBillingPage";
import type {HostBillingController} from "../controllers/useHostBillingController";
import type {MessageChargesController} from "../controllers/useMessageCharges";
import type {MessageCharges} from "../model/messageChargesModel";

afterEach(cleanup);

const now = Date.parse("2026-12-20T12:00:00+05:30");
const day = 24 * 60 * 60 * 1000;
const prices = {toolsOnlyFeeMinor: 500_000, commissionRateBasisPoints: 500, commissionCapMinor: 1_000_000,
  cycleDays: 30, gstRegistered: false, gstRateBasisPoints: 1800, taxTreatment: "exclusive" as "exclusive" | "inclusive"};

const charges: MessageCharges = {organizerId: "lantern", period: "current", fromMillis: now - 11 * day, toMillis: now,
  billing: "next", currency: "INR", count: 1_242, freeCount: 30, unpricedCount: 0, amountMinor: 17_265,
  byKind: [{category: "marketing", count: 40, chargedCount: 40, rateMicros: null, amountMinor: 3_900},
    {category: "utility", count: 1_202, chargedCount: 1_172, rateMicros: 115_000, amountMinor: 13_478}],
  byEvent: [{eventId: "ev1", name: "Rooftop supper", count: 1_241, amountMinor: 17_253},
    {eventId: "ev2", name: null, count: 1, amountMinor: 11}],
  otherEvents: {count: 9, amountMinor: 99}, byDay: [{day: "2026-12-10", count: 1_242, amountMinor: 17_265}]};

function messages(extra: Partial<MessageChargesController> = {}): MessageChargesController {
  return {period: "current", selectPeriod: vi.fn(), dates: {from: "2026-11-21", to: "2026-12-20"}, setDates: vi.fn(),
    state: "ready", charges, retry: vi.fn(), ...extra};
}

function controller(extra: Partial<HostBillingController> = {}): HostBillingController {
  return {phase: "ready", user: null, organizers: [{organizerId: "lantern", organizerName: "Lantern Lane"}],
    organizerId: "lantern", selectOrganizer: vi.fn(),
    trial: {state: "active", startsAtMillis: now - 18 * day, endsAtMillis: now + 12 * day, daysLeft: 12},
    plan: {plan: "ticketing", status: "none", startsAtMillis: null, endsAtMillis: null},
    planView: {plan: {plan: "ticketing", status: "none", startsAtMillis: null, endsAtMillis: null}, revision: 0,
      paymentUrl: null, amountDueMinor: null, prices},
    bills: [{billId: "lantern_c2026-11-09", month: "2026-12", periodKind: "cycle",
      periodStartMillis: now - 41 * day, periodEndMillis: now - 11 * day, toolsOnly: false, status: "sent",
      salesMinor: 14_000_000, commissionMinor: 700_000, capped: false, gstMinor: 0, totalMinor: 700_000,
      invoiceNumber: "2026-27/031", dueAtMillis: now + 4 * day, paymentUrl: "https://rzp.io/i/abc", paidAtMillis: null}],
    messages: messages(), acting: false, actionError: null, buyToolsOnly: vi.fn(), cancelToolsOnly: vi.fn(), openPayment: vi.fn(),
    refresh: vi.fn(), nowMillis: now, ...extra};
}

it("shows the trial, Catch's prices and a bill to pay from its invoice", () => {
  const props = controller();
  render(<HostBillingView {...props} />);
  expect(screen.getByRole("heading", {level: 1, name: copy.title})).toBeTruthy();
  expect(screen.getByText("12 days")).toBeTruthy();
  expect(screen.getByText(/^left · ends/u)).toBeTruthy();
  expect(screen.getByText(copy.trial.free)).toBeTruthy();
  expect(screen.queryByText(/^Overdue since/u)).toBeNull();
  expect(screen.getByText(/5% of your ticket sales after refunds, at most ₹10,000 per 30-day/u)).toBeTruthy();
  expect(screen.getByText(/₹5,000 per 30-day billing cycle, and no commission/u)).toBeTruthy();
  expect(screen.getByText(/not GST registered/u)).toBeTruthy();
  expect(screen.getByText(/^If you close your organizer, a Tools-only plan won’t renew, and you still pay what you owe /u)).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Pay ₹7,000"}));
  expect(props.openPayment).toHaveBeenCalledWith("https://rzp.io/i/abc");
  fireEvent.click(screen.getByRole("button", {name: copy.plan.buy}));
  expect(props.buyToolsOnly).toHaveBeenCalled();
});

it("leads with an overdue bill and its pay button, and keeps it in the list", () => {
  const [bill] = controller().bills;
  const props = controller({bills: [{...bill!, dueAtMillis: now - day}]});
  render(<HostBillingView {...props} />);
  expect(screen.getAllByText(/^Overdue since/u)).toHaveLength(2);
  const notice = screen.getByText(/^Invoice 2026-27\/031 · .* · ₹7,000$/u);
  const heading = screen.getByRole("heading", {level: 1});
  expect(notice.compareDocumentPosition(heading) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
  fireEvent.click(screen.getAllByRole("button", {name: "Pay ₹7,000"})[0]!);
  expect(props.openPayment).toHaveBeenCalledWith("https://rzp.io/i/abc");
});

it("says how GST sits in the prices: nothing yet, inside them, or on top", () => {
  const view = controller().planView!;
  const shown = (gst: Partial<typeof prices> & {taxTreatment?: "inclusive" | "exclusive"}) => {
    const {container, unmount} = render(<HostBillingView {...controller({planView: {...view, prices: {...prices, ...gst} as typeof view.prices}})} />);
    const lines = [copy.plan.gstOff, copy.plan.gstIncluded, copy.plan.gstOnTop].filter((line) => container.textContent?.includes(line));
    unmount();
    return lines;
  };
  // Not registered: no page may say GST is charged, whatever the terms say.
  expect(shown({taxTreatment: "inclusive"})).toEqual([copy.plan.gstOff]);
  expect(shown({gstRegistered: true, taxTreatment: "inclusive"})).toEqual([copy.plan.gstIncluded]);
  expect(shown({gstRegistered: true, taxTreatment: "exclusive"})).toEqual([copy.plan.gstOnTop]);
});

it("shows a refund credit taken off a bill, and what carries to the next", () => {
  const [bill] = controller().bills;
  render(<HostBillingView {...controller({bills: [{...bill!, totalMinor: 697_500, refundCreditMinor: 2_500,
    refundCreditCarriedMinor: 1_000}]})} />);
  expect(screen.getByText(/less a ₹25 refund credit for refunds after an earlier bill/u)).toBeTruthy();
  expect(screen.getByText(/₹10 refund credit carries to your next bill/u)).toBeTruthy();
  expect(screen.getByRole("button", {name: "Pay ₹6,975"})).toBeTruthy();
});

it("an unpaid tools-only purchase offers its payment and a way to cancel", () => {
  const props = controller({planView: {plan: {plan: "toolsOnly", status: "pendingPayment",
    startsAtMillis: now + 10 * day, endsAtMillis: null}, revision: 1, paymentUrl: "https://rzp.io/l/tools",
  amountDueMinor: 500_000, prices}});
  render(<HostBillingView {...props} />);
  expect(screen.queryByRole("button", {name: copy.plan.buy})).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Pay ₹5,000"}));
  expect(props.openPayment).toHaveBeenCalledWith("https://rzp.io/l/tools");
  fireEvent.click(screen.getByRole("button", {name: copy.plan.cancelPending}));
  expect(props.cancelToolsOnly).toHaveBeenCalled();
});

it("signed out it offers sign-in; a manager is told only the owner sees billing", () => {
  render(<HostBillingView {...controller({phase: "signedOut", organizers: [], organizerId: null})} />);
  expect(screen.getByRole("button", {name: copy.signedOut.action})).toBeTruthy();
  cleanup();
  render(<HostBillingView {...controller({phase: "notOwner"})} />);
  expect(screen.getByText(copy.notOwner)).toBeTruthy();
});

it("shows what WhatsApp messages cost, by kind and by event, and that the trial does not cover them", () => {
  render(<HostBillingView {...controller()} />);
  expect(screen.getByText("₹172.65")).toBeTruthy();
  expect(screen.getByText(/^1,242 WhatsApp messages delivered from/u)).toBeTruthy();
  expect(screen.getByText(/Not billed yet/u)).toBeTruthy();
  expect(screen.getByText("1,172 at ₹0.115 · 30 not charged")).toBeTruthy();
  expect(screen.getByText(/40 at each country's rate/u)).toBeTruthy();
  expect(screen.getByText(copy.messages.unnamedEvent)).toBeTruthy();
  expect(screen.getByText(copy.messages.otherEvents)).toBeTruthy();
  expect(screen.getByText(/during your free trial and on every plan.*until they reach ₹100\./u)).toBeTruthy();
});

it("a bill says how much of it is for messages", () => {
  const [bill] = controller().bills;
  render(<HostBillingView {...controller({bills: [{...bill!, messagesMinor: 2_300}]})} />);
  expect(screen.getByText(/includes ₹23 for WhatsApp messages/u)).toBeTruthy();
});

it("the owner picks a period, and dates only for a range of their own", () => {
  const chosen = messages();
  render(<HostBillingView {...controller({messages: chosen})} />);
  expect(screen.queryByLabelText(copy.messages.from)).toBeNull();
  fireEvent.click(screen.getByRole("tab", {name: copy.messages.periods.dates}));
  expect(chosen.selectPeriod).toHaveBeenCalledWith("dates");
  cleanup();
  const ranged = messages({period: "dates", state: "invalidDates", charges: null});
  render(<HostBillingView {...controller({messages: ranged})} />);
  fireEvent.change(screen.getByLabelText(copy.messages.from), {target: {value: "2026-12-01"}});
  expect(ranged.setDates).toHaveBeenCalledWith({from: "2026-12-01", to: "2026-12-20"});
  expect(screen.getByRole("alert").textContent).toBe(copy.messages.datesInvalid);
});

it("message charges load, fail and are empty without hiding the rest of billing", () => {
  render(<HostBillingView {...controller({messages: messages({state: "loading", charges: null})})} />);
  expect(screen.getByText(copy.messages.loading)).toBeTruthy();
  cleanup();
  const failed = messages({state: "failed", charges: null});
  render(<HostBillingView {...controller({messages: failed})} />);
  fireEvent.click(screen.getByRole("button", {name: copy.retry}));
  expect(failed.retry).toHaveBeenCalled();
  expect(screen.getByRole("button", {name: "Pay ₹7,000"})).toBeTruthy();
  cleanup();
  const none = {...charges, count: 0, byKind: [], byEvent: [], byDay: [], otherEvents: null};
  render(<HostBillingView {...controller({messages: messages({charges: none})})} />);
  expect(screen.getByText(copy.messages.empty)).toBeTruthy();
  cleanup();
  render(<HostBillingView {...controller({messages: messages({period: "last",
    charges: {...none, fromMillis: null, toMillis: null}})})} />);
  expect(screen.getByText(copy.messages.noBill)).toBeTruthy();
});
