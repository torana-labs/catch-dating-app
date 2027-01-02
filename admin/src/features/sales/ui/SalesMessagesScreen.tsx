import {CatchButton, CatchEmptyState, CatchErrorState, CatchPaneLayout, CatchSkeleton, CatchStack, CatchWorkspaceHeader} from "@catch/web-ui";
import type {SalesApprovalsController} from "../controllers/useSalesApprovalsController";
import type {SalesOutreachController} from "../controllers/useSalesOutreachController";
import {SalesApprovalsWorkspace, SalesApprovalWorkspace} from "./SalesApprovalsWorkspace";
import type {SalesProposalsController} from "../controllers/useSalesProposalsController";
import {SalesProposalsWorkspace, SalesProposalWorkspace} from "./SalesProposalsWorkspace";
import {SalesOutreachWorkspace} from "./SalesOutreachWorkspace";

export type SalesMessagesView = "approve" | "send";

/** Sales → Messages: approve the exact words of each message, then send what is approved. */
export function SalesMessagesScreen({approvals, proposals, outreach, view, onView, selectedDraftId, onSelect}: {
  approvals: SalesApprovalsController;
  /** New hosts, each with its first message, listed above the other messages. */
  proposals?: SalesProposalsController;
  outreach: SalesOutreachController;
  view: SalesMessagesView;
  onView: (view: SalesMessagesView) => void;
  selectedDraftId: string | null;
  onSelect: (draftId: string | null) => void;
}) {
  const {data: status} = outreach.status;
  const toSend = status ? status.waiting + outreach.items.length + (status.unconfirmed?.count ?? 0) : undefined;
  // Both lists hold messages to approve, so a count or "not waiting" needs both.
  const lists = [approvals.approvals, ...(proposals ? [proposals.proposals] : [])];
  const loaded = lists.every((list) => list.data);
  const failed = lists.filter((list) => list.isError && !list.data);
  const header = <CatchWorkspaceHeader title="Messages" filters={{chips: [
    {label: "To approve", selected: view === "approve", onPressed: () => onView("approve"),
      ...(loaded ? {count: approvals.waiting + (proposals?.waiting ?? 0)} : {})},
    {label: "To send", selected: view === "send", onPressed: () => onView("send"), ...(toSend === undefined ? {} : {count: toSend})},
  ]}} />;
  if (view === "send") {
    return <CatchPaneLayout pattern="reading" main={<>{header}<SalesOutreachWorkspace controller={outreach} /></>} />;
  }
  const {selected} = approvals;
  const proposal = proposals?.selected;
  // An empty list of other messages says something only when no new hosts are waiting, and that is known.
  const showApprovals = !proposals || proposals.proposals.data?.proposals.length === 0 || approvals.rows.length > 0 || approvals.approvals.isError;
  return (
    <CatchPaneLayout pattern="queue" detailOpen={selectedDraftId !== null}
      main={<>
        {header}
        <CatchStack gap={28}>
          {proposals ? <SalesProposalsWorkspace controller={proposals} selectedId={selectedDraftId} onSelect={onSelect} /> : null}
          {showApprovals ? <SalesApprovalsWorkspace controller={approvals} selectedDraftId={selectedDraftId} onSelect={onSelect} /> : null}
        </CatchStack>
      </>}
      detail={proposal && proposals ? <SalesProposalWorkspace key={proposal.proposalId} card={proposal} controller={proposals}
        onClose={() => onSelect(null)} onSelect={onSelect} /> : selected ? <SalesApprovalWorkspace key={selected.draftId} card={selected} controller={approvals}
        onClose={() => onSelect(null)} onSelect={onSelect} /> :
        selectedDraftId ? <>
          <CatchWorkspaceHeader title="Message" kicker="Messages" back={{label: "Back to messages", onPressed: () => onSelect(null), close: true}} />
          {failed.length ? <CatchErrorState mode="inline" title="This message could not be loaded"
            onRetry={() => failed.forEach((list) => void list.refetch())} /> :
            !loaded ? <CatchSkeleton label="Loading this message" shape="rows" /> : approvals.moreWaiting ? <CatchEmptyState icon="conversations" title="This message isn't in the oldest 25" message="It opens here once the older ones are decided, unless someone already decided it." /> :
            <CatchEmptyState icon="conversations" title="This message isn't waiting any more" message="It was approved, sent back or replaced." />}
        </> : <CatchEmptyState icon="conversations" title="Pick a message" message="The exact words, who gets them and what they rest on open here." />} />
  );
}
