import type {Meta, StoryObj} from "@storybook/react-vite";
import type {SalesProposal} from "../features/sales/api/salesProposalsRepository";
import type {SalesApprovalsController} from "../features/sales/controllers/useSalesApprovalsController";
import type {SalesOutreachController} from "../features/sales/controllers/useSalesOutreachController";
import type {SalesProposalsController} from "../features/sales/controllers/useSalesProposalsController";
import {SalesMessagesScreen} from "../features/sales/ui/SalesMessagesScreen";

const meta = {
  title: "Admin Dashboard/Sales new hosts",
  parameters: {catchComponentRegistry: {path: "design/admin/components.json"}},
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

const noop = () => undefined;
const done = async () => true;

const rows = ([["lantern", "Lantern Board Games", "lantern.boardgames", "Your Tuesday game nights have filled up three weeks in a row."],
  ["harbor", "Harbor Sketch Club", "harbor.sketch", "You meet to draw by the water on the first Saturday of each month."]] as const)
  .map(([id, organizerName, recipient, observation], index): SalesProposal => ({proposalId: `proposal-${id}`, organizerId: id, organizerName,
    city: "Mumbai", recipient, addsHandle: index === 0, person: {name: "Asha Menon", role: "Founder", isNew: true}, observation,
    text: `${observation}\n\nOur page takes bookings and keeps the waitlist for you.\n\nWould it help with the next one?`,
    contentHash: String(index).repeat(64), started: false, createdAt: "2026-10-30T09:00:00.000Z",
    problems: index ? ["Another host already has this Instagram handle."] : [],
    evidence: [
      {claimKey: "recurrence", signalId: null, sourceRef: `https://example.com/${id}/events`, observedAt: "2026-10-29T09:00:00.000Z",
        confidence: "high", excerpt: "Game night every Tuesday, 7 pm. Sold out.", inferred: false, supports: true, accepted: false},
      {claimKey: "identity", signalId: null, sourceRef: `https://example.com/${id}`, observedAt: "2026-10-29T09:00:00.000Z",
        confidence: "high", excerpt: `${organizerName}, Mumbai`, inferred: false, supports: false, accepted: true},
    ]}));

const controllerFor = (index: number, canDecide: boolean) => ({proposals: {data: {proposals: rows, waiting: 2, moreWaiting: false}, isError: false, refetch: noop},
  rows, next: rows[1 - index]!, canDecide, waiting: 2, moreWaiting: false, selected: rows[index]!,
  position: {index: index + 1, of: 2, previous: index ? rows[0]!.proposalId : null, next: index ? null : rows[1]!.proposalId},
  approve: done, reject: done, edit: done, isSaving: false}) as unknown as SalesProposalsController;
const approvals = {approvals: {data: {approvals: [], waiting: 0, moreWaiting: false}, isError: false, refetch: noop}, rows: [], next: null,
  waiting: 0, moreWaiting: false, selected: null, position: null, approve: done, reject: done, edit: done, isSaving: false} as unknown as SalesApprovalsController;
const outreach = {status: {}, items: []} as unknown as SalesOutreachController;
const draw = (index: number, canDecide = true) => <SalesMessagesScreen approvals={approvals} proposals={controllerFor(index, canDecide)}
  outreach={outreach} view="approve" onView={noop} selectedDraftId={rows[index]!.proposalId} onSelect={noop} />;

export const SalesProposalStory: Story = {
  name: "New host · one decision",
  parameters: {catchComponent: {id: "workspace_sales_proposal", states: ["exact-text", "evidence", "review-dock"]}},
  render: () => draw(0),
};

export const SalesProposalBlockedStory: Story = {
  name: "New host · can't be approved now",
  parameters: {catchComponent: {id: "workspace_sales_proposals", states: ["waiting", "blocked"]}},
  render: () => draw(1),
};
