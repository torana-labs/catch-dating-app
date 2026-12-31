import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {PropsWithChildren} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import type {User} from "../../../shared/firebase/firebase";

const api = vi.hoisted(() => ({call: vi.fn(), watch: vi.fn(), organizers: vi.fn(), bills: vi.fn(), status: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({invokeHostBillingCallable: api.call, watchWebsiteAccountAuthState: api.watch}));
vi.mock("../../../shared/firebase/firebaseReadModels", () => ({watchOwnedOrganizers: api.organizers, watchOrganizerBills: api.bills,
  watchOrganizerBillingView: api.status}));
import {useHostBillingController} from "./useHostBillingController";

let signIn: (user: User | null) => void = () => undefined;
const assign = vi.fn();

beforeEach(() => {
  api.call.mockReset();
  api.organizers.mockReset();
  api.bills.mockReset();
  api.status.mockReset();
  api.watch.mockImplementation((listener: (user: User | null) => void) => {
    signIn = listener;
    return () => undefined;
  });
  vi.stubGlobal("location", {...window.location, assign, search: ""});
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  assign.mockReset();
});

function wrapper({children}: PropsWithChildren) {
  const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
  return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
}

const dayMillis = 86_400_000;
/** The owner's billing view: a 30-day trial that started 18 days ago. */
const status = {trial: {days: 30, anchor: "firstEvent", startsAtMillis: Date.now() - 18 * dayMillis,
  endsAtMillis: Date.now() + 12 * dayMillis - 1}, plan: {plan: "ticketing", status: "none", startsAtMillis: null,
  endsAtMillis: null}};
const plan = {organizerId: "lantern", plan: status.plan, revision: 0, paymentUrl: null, amountDueMinor: null,
  prices: {toolsOnlyFeeMinor: 500000, commissionRateBasisPoints: 500, commissionCapMinor: 1000000, cycleDays: 30,
    gstRegistered: false, gstRateBasisPoints: 1800, taxTreatment: "exclusive"}};

const trial = {state: "ended", anchor: "firstEvent", days: 30, startsAtMillis: 1e12, endsAtMillis: 2e12,
  daysLeft: null};
function owned(organizerId: string, name: string) {
  return {organizerId, name, archived: false};
}
const sentBill = {billId: "lantern_2026-10", month: "2026-10", periodKind: "calendarMonth", periodStartMillis: 1e12,
  periodEndMillis: 2e12, plan: "ticketing", status: "sent", sales: {grossMinor: 1000, refundedMinor: 0},
  commission: {amountMinor: 50, capped: false}, gst: {amountMinor: 0}, totalMinor: 50,
  refundCredit: null, invoiceNumber: "CATCH-1", dueAtMillis: 3e12, paymentUrl: "https://rzp.io/l/bill",
  paidAtMillis: null};

/** The listeners answer at once; a value that is an Error arrives as the listener's error. */
function listen(organizers: unknown = [owned("lantern", "Lantern Lane"), owned("harbor", "Harbor Social")],
  bills: unknown = [], billing: unknown = status) {
  api.status.mockImplementation(async (_organizerId: string, onValue: (view: unknown) => void,
    onError: (error: unknown) => void) => {
    if (billing instanceof Error) onError(billing); else onValue(billing);
    return () => undefined;
  });
  api.organizers.mockImplementation(async (_uid: string, onValue: (rows: unknown) => void,
    onError: (error: unknown) => void) => {
    if (organizers instanceof Error) onError(organizers); else onValue(organizers);
    return () => undefined;
  });
  api.bills.mockImplementation(async (_organizerId: string, onValue: (rows: unknown) => void,
    onError: (error: unknown) => void) => {
    if (bills instanceof Error) onError(bills); else onValue(bills);
    return () => undefined;
  });
}

function answer(overrides: Record<string, unknown> = {}) {
  if (api.organizers.getMockImplementation() === undefined) listen();
  api.call.mockImplementation(async (name: string, payload: {action?: string}) => {
    if (name in overrides) {
      const value = overrides[name];
      if (value instanceof Error) throw value;
      return value;
    }
    if (name === "manageOrganizerBillingPlan" && payload.action === "buyToolsOnly") {
      return {...plan, revision: 1, paymentUrl: "https://rzp.io/l/tools", amountDueMinor: 500000,
        plan: {plan: "toolsOnly", status: "pendingPayment", startsAtMillis: 3e12, endsAtMillis: null}};
    }
    return plan;
  });
}

it("asks a signed-out visitor to sign in", async () => {
  answer();
  const {result} = renderHook(() => useHostBillingController(), {wrapper});
  expect(result.current.phase).toBe("loading");
  act(() => signIn(null));
  expect(result.current.phase).toBe("signedOut");
  expect(api.call).not.toHaveBeenCalled();
  expect(api.organizers).not.toHaveBeenCalled();
});

it("reads the owned organizer's trial, plan and bills", async () => {
  listen(undefined, [sentBill]);
  answer();
  const {result} = renderHook(() => useHostBillingController(), {wrapper});
  act(() => signIn({uid: "owner"} as User));
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  expect(result.current.organizers.map((item) => item.organizerId)).toEqual(["lantern", "harbor"]);
  expect(result.current.trial?.daysLeft).toBe(12);
  expect(result.current.planView?.prices?.toolsOnlyFeeMinor).toBe(500000);
  expect(api.call).toHaveBeenCalledWith("manageOrganizerBillingPlan",
    {organizerId: "lantern", action: "read", expectedRevision: null});
  expect(api.bills).toHaveBeenCalledWith("lantern", expect.any(Function), expect.any(Function));
  expect(result.current.bills.map((bill) => [bill.billId, bill.paymentUrl])).toEqual(
    [["lantern_2026-10", "https://rzp.io/l/bill"]]);
});

it("rules refusing the bills means only the owner sees billing", async () => {
  listen(undefined, Object.assign(new Error("denied"), {code: "permission-denied"}));
  answer();
  const {result} = renderHook(() => useHostBillingController(), {wrapper});
  act(() => signIn({uid: "manager"} as User));
  await waitFor(() => expect(result.current.phase).toBe("notOwner"));
});

it("an organizers read that fails shows the failure", async () => {
  listen(new Error("offline"));
  answer();
  const {result} = renderHook(() => useHostBillingController(), {wrapper});
  act(() => signIn({uid: "owner"} as User));
  await waitFor(() => expect(result.current.phase).toBe("failed"));
});

it("a manager is told only the owner sees billing", async () => {
  listen(undefined, [], Object.assign(new Error("denied"), {code: "permission-denied"}));
  answer();
  const {result} = renderHook(() => useHostBillingController(), {wrapper});
  act(() => signIn({uid: "manager"} as User));
  await waitFor(() => expect(result.current.phase).toBe("notOwner"));
});

it("buying tools-only names the reviewed revision and opens Razorpay's page", async () => {
  answer();
  const {result} = renderHook(() => useHostBillingController(), {wrapper});
  act(() => signIn({uid: "owner"} as User));
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  act(() => result.current.buyToolsOnly());
  await waitFor(() => expect(assign).toHaveBeenCalledWith("https://rzp.io/l/tools"));
  expect(api.call).toHaveBeenCalledWith("manageOrganizerBillingPlan",
    {organizerId: "lantern", action: "buyToolsOnly", expectedRevision: 0});
});

it("no organizer to bill says so", async () => {
  listen([]);
  answer();
  const {result} = renderHook(() => useHostBillingController(), {wrapper});
  act(() => signIn({uid: "guest"} as User));
  await waitFor(() => expect(result.current.phase).toBe("noOrganizers"));
});

it("lists every organizer the signed-in owner owns, without ?organizerId=", async () => {
  answer();
  const {result} = renderHook(() => useHostBillingController(), {wrapper});
  act(() => signIn({uid: "owner"} as User));
  await waitFor(() => expect(result.current.phase).toBe("ready"));
  expect(api.organizers).toHaveBeenCalledWith("owner", expect.any(Function), expect.any(Function));
  expect(result.current.organizers).toEqual([{organizerId: "lantern", organizerName: "Lantern Lane"},
    {organizerId: "harbor", organizerName: "Harbor Social"}]);
  expect(result.current.organizerId).toBe("lantern");
  act(() => result.current.selectOrganizer("harbor"));
  await waitFor(() => expect(api.bills).toHaveBeenCalledWith("harbor", expect.any(Function), expect.any(Function)));
});

it("message charges are asked for by period, and a failure leaves the rest of billing", async () => {
  const charges = {organizerId: "lantern", count: 3, amountMinor: 34, byKind: [], byEvent: [], byDay: []};
  answer({getOrganizerMessageCharges: charges});
  const {result} = renderHook(() => useHostBillingController(), {wrapper});
  act(() => signIn({uid: "owner"} as User));
  await waitFor(() => expect(result.current.messages.state).toBe("ready"));
  expect(api.call).toHaveBeenCalledWith("getOrganizerMessageCharges", {organizerId: "lantern", period: "current"});
  const asked = () => api.call.mock.calls.filter(([name]) => name === "getOrganizerMessageCharges");
  act(() => result.current.messages.selectPeriod("dates"));
  await waitFor(() => expect(asked()).toHaveLength(2));
  act(() => result.current.messages.setDates({from: "2026-12-20", to: "2026-12-01"}));
  expect(result.current.messages.state).toBe("invalidDates");
  expect(asked()).toHaveLength(2);
  answer({getOrganizerMessageCharges: new Error("offline")});
  act(() => result.current.messages.selectPeriod("last"));
  await waitFor(() => expect(result.current.messages.state).toBe("failed"));
  expect(result.current.phase).toBe("ready");
  answer({getOrganizerMessageCharges: charges});
  act(() => result.current.messages.retry());
  await waitFor(() => expect(result.current.messages.charges?.amountMinor).toBe(34));
});

it("a bill email's ?organizerId= preselects that organizer", async () => {
  vi.stubGlobal("location", {...window.location, assign, search: "?organizerId=harbor"});
  answer();
  const {result} = renderHook(() => useHostBillingController(), {wrapper});
  act(() => signIn({uid: "owner"} as User));

  await waitFor(() => expect(result.current.phase).toBe("ready"));
  expect(result.current.organizerId).toBe("harbor");
  expect(api.status).toHaveBeenCalledWith("harbor", expect.any(Function), expect.any(Function));
  expect(api.call).not.toHaveBeenCalledWith("getOrganizerBillingStatus", expect.anything());
});
