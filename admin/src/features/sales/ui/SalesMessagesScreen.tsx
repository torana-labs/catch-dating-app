import {CatchEmptyState, CatchPaneLayout, CatchWorkspaceHeader} from "@catch/web-ui";
import type {SalesApprovalsController} from "../controllers/useSalesApprovalsController";
import type {SalesOutreachController} from "../controllers/useSalesOutreachController";
import {SalesApprovalsWorkspace, SalesApprovalWorkspace} from "./SalesApprovalsWorkspace";
import {SalesOutreachWorkspace} from "./SalesOutreachWorkspace";

export type SalesMessagesView = "approve" | "send";

/** Sales → Messages: approve the exact words of each message, then send what is approved. */
export function SalesMessagesScreen({approvals, outreach, view, onView, selectedDraftId, onSelect}: {
  approvals: SalesApprovalsController;
  outreach: SalesOutreachController;
  view: SalesMessagesView;
  onView: (view: SalesMessagesView) => void;
  selectedDraftId: string | null;
  onSelect: (draftId: string | null) => void;
}) {
  const {data: status} = outreach.status;
  const toSend = status ? status.waiting + outreach.items.length + (status.unconfirmed?.count ?? 0) : undefined;
  const header = <CatchWorkspaceHeader title="Messages" filters={{chips: [
    {label: "To approve", selected: view === "approve", onPressed: () => onView("approve"),
      ...(approvals.approvals.data ? {count: approvals.waiting} : {})},
    {label: "To send", selected: view === "send", onPressed: () => onView("send"), ...(toSend === undefined ? {} : {count: toSend})},
  ]}} />;
  if (view === "send") {
    return <CatchPaneLayout pattern="reading" main={<>{header}<SalesOutreachWorkspace controller={outreach} /></>} />;
  }
  const {selected} = approvals;
  return (
    <CatchPaneLayout pattern="queue" detailOpen={selectedDraftId !== null}
      main={<>
        {header}
        <SalesApprovalsWorkspace controller={approvals} selectedDraftId={selectedDraftId} onSelect={onSelect} />
      </>}
      detail={selected ? <SalesApprovalWorkspace key={selected.draftId} card={selected} controller={approvals}
        onClose={() => onSelect(null)} onSelect={onSelect} /> :
        selectedDraftId && approvals.approvals.data ? <>
          <CatchWorkspaceHeader title="Message" kicker="Messages" back={{label: "Back to messages", onPressed: () => onSelect(null), close: true}} />
          {approvals.moreWaiting ? <CatchEmptyState title="This message isn't in the oldest 25" message="It opens here once the older ones are decided, unless someone already decided it." /> :
            <CatchEmptyState title="This message isn't waiting any more" message="It was approved, sent back or replaced." />}
        </> : <CatchEmptyState title="Pick a message" message="The exact words, who gets them and what they rest on open here." />} />
  );
}
