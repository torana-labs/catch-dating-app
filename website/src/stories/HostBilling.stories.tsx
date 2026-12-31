import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, within} from "storybook/test";
import {hostBillingCopy} from "../content/hostBilling";
import {HostBillingView} from "../features/hostBilling/ui/HostBillingPage";
import {charges, day, hostBilling, messages, now, ticketing, trialEnd} from "./fixtures/hostBilling";

// The organizer owner's /host/billing/: drawn from the system (no board) and
// reviewed at the phone's 390 and a desktop's 1280. Every name and number is
// synthetic; prices follow the owner's 30 Oct terms.
const viewports = {
  billingPhone: {name: "Host billing · phone 390", styles: {width: "390px", height: "900px"}, type: "mobile"},
  billingDesktop: {name: "Host billing · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
} as const;
const desktop = {globals: {viewport: {value: "billingDesktop", isRotated: false}}};

const meta = {
  title: "Marketing Website/Host Billing",
  component: HostBillingView,
  parameters: {viewport: {options: viewports}},
  globals: {viewport: {value: "billingPhone", isRotated: false}},
  args: hostBilling,
} satisfies Meta<typeof HostBillingView>;
export default meta;
type Story = StoryObj<typeof meta>;

const states = ["signed-out", "loading", "ticketing", "overdue", "trial-active", "tools-only-pending", "tools-only-active",
  "message-dates", "messages-loading", "messages-failed", "messages-empty", "not-owner", "failed"];

/** Ticketing after the trial: a bill to pay from its invoice, and a free month. */
export const Ticketing: Story = {
  parameters: {catchRoute: {id: "host_billing", path: "/host/billing/", reviewStates: states,
    stateCoverage: {storybook: states, manual: []}}},
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: hostBillingCopy.title})).toBeVisible();
    await expect(canvas.getByRole("button", {name: hostBillingCopy.plan.buy})).toBeEnabled();
    await expect(canvas.getByRole("button", {name: "Pay ₹7,000"})).toBeEnabled();
  },
};
export const TicketingDesktop: Story = {...desktop};
/** A late bill leads the page with its own pay button, and stays in the list. */
export const Overdue: Story = {args: {nowMillis: trialEnd + 47 * day}, play: async ({canvasElement}) => {
  const canvas = within(canvasElement);
  await expect(canvas.getAllByText(/^Overdue since/u)).toHaveLength(2);
  await expect(canvas.getAllByRole("button", {name: "Pay ₹7,000"})).toHaveLength(2);
}};
export const OverdueDesktop: Story = {...desktop, args: Overdue.args};
export const TrialActive: Story = {args: {trial: {state: "active", startsAtMillis: now - 18 * day,
  endsAtMillis: now + 12 * day, daysLeft: 12}, bills: []}};
export const ToolsOnlyPending: Story = {args: {planView: {...ticketing, revision: 1, paymentUrl: "https://rzp.io/l/fixture",
  amountDueMinor: 500_000, plan: {plan: "toolsOnly", status: "pendingPayment", startsAtMillis: trialEnd + 60 * day,
    endsAtMillis: null}}}};
export const ToolsOnlyActive: Story = {args: {planView: {...ticketing, revision: 2, plan: {plan: "toolsOnly",
  status: "active", startsAtMillis: trialEnd + 30 * day, endsAtMillis: null}}}};
export const ToolsOnlyActiveDesktop: Story = {...desktop, args: ToolsOnlyActive.args};
/** Any dates: a range picked, one not yet a range, and the reply on its way or failed. */
export const MessageDates: Story = {args: {messages: {...messages, period: "dates",
  charges: {...charges, period: "dates", billing: null}}}};
export const MessageDatesDesktop: Story = {...desktop, args: MessageDates.args};
export const MessageDatesInvalid: Story = {args: {messages: {...messages, period: "dates", state: "invalidDates",
  dates: {from: "2026-12-20", to: "2026-11-21"}, charges: null}}};
export const MessagesLoading: Story = {args: {messages: {...messages, state: "loading", charges: null}}};
export const MessagesFailed: Story = {args: {messages: {...messages, state: "failed", charges: null}}};
export const MessagesEmpty: Story = {args: {messages: {...messages, period: "last", charges: {...charges, period: "last",
  fromMillis: null, toMillis: null, billing: null, count: 0, freeCount: 0, amountMinor: 0, byKind: [], byEvent: [],
  byDay: []}}}};
export const SignedOut: Story = {args: {phase: "signedOut", organizers: [], organizerId: null}};
export const Loading: Story = {args: {phase: "loading"}};
export const NotOwner: Story = {args: {phase: "notOwner"}};
export const Failed: Story = {args: {phase: "failed"}};
