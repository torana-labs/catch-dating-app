import type {HostHomeController} from "../../features/hostHome/controllers/useHostHomeController";
import type {HomeEvent} from "../../features/hostHome/model/hostHomeModel";
import type {HostPaymentsState} from "../../features/hostStart/model/hostStartClient";
import {hostedRunners} from "./hostStart";

const noop = () => undefined;
const draft: HomeEvent = {eventId: "evtLongRun", name: "Sandbar 10K", localDate: "2027-01-17", localStartTime: "06:00"};
const coming: HomeEvent[] = [
  {eventId: "evtSunday", name: "Sunday Social Run", localDate: "2027-01-03", localStartTime: "06:30"},
  {eventId: "evtSaltAir", name: "Salt Air Social Run", localDate: "2027-01-10", localStartTime: "06:30"},
];

/** Your organizer for a fictional run club. */
export function hostHomeFixture({drafts = [draft], upcoming = coming, page = "/organizers/mumbai/driftwood-bay-runners/", bill = true, payments = "ready"}: {
  drafts?: readonly HomeEvent[]; upcoming?: readonly HomeEvent[]; page?: string | null; bill?: boolean; payments?: HostPaymentsState | null;
} = {}): HostHomeController {
  const day = Date.parse("2026-12-20T12:00:00+05:30");
  return {
    phase: "ready", organizers: [hostedRunners], organizer: hostedRunners, selectOrganizer: noop,
    drafts: {events: drafts, failed: false}, upcoming: {events: upcoming, failed: false}, pageHref: page,
    payments: {state: payments, loading: false, link: null, opened: false, connecting: false, failed: false, connect: noop},
    billDue: bill ? {billId: "runners_1", month: "2026-12", periodKind: "calendarMonth", periodStartMillis: null, periodEndMillis: null, toolsOnly: false,
      status: "sent", salesMinor: 6_000_000, commissionMinor: 300_000, capped: false, gstMinor: 0, totalMinor: 300_000, invoiceNumber: null,
      dueAtMillis: day, paymentUrl: "https://rzp.example/i/fixture", paidAtMillis: null} : null,
    trial: bill ? {state: "ended", startsAtMillis: day, endsAtMillis: day, daysLeft: null} : {state: "notStarted", startsAtMillis: null, endsAtMillis: null, daysLeft: null},
    canImport: true, creating: false, startCreating: noop, stopCreating: noop, created: null, saved: noop, retry: noop,
  };
}
