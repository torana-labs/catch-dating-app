import {
  CatchDock, CatchButton, CatchEmptyState, CatchMetaRow, CatchPaneLayout, CatchSection, CatchStack, CatchTable, CatchText,
  CatchWorkspaceHeader, type CatchTableColumn,
} from "@catch/web-ui";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {AssistantRequest} from "../../../shared/api/assistantRequestsApi";
import type {RequestsController} from "../controllers/useRequestsController";

interface Row {
  key: string;
  request: {title: string; subtitle: string};
  asked: string;
}

const columns: CatchTableColumn<Row>[] = [
  {key: "request", label: "Request", kind: "title"},
  {key: "asked", label: "Asked", width: "110px", align: "end"},
];

/** Requests: what a person's assistants prepared, each with everything that would be sent. */
export function RequestsScreen({controller, selectedId, onSelect}: {
  controller: RequestsController; selectedId: string | null; onSelect: (approvalId: string | null) => void;
}) {
  const {requests, rows, selected} = controller;
  const list = requests.isError && !requests.data ? (
    <CatchEmptyState title="Requests could not be loaded" message="Nothing was approved or declined."
      actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={() => void requests.refetch()} />} />
  ) : !requests.data ? <CatchEmptyState title="Loading requests…" announce="polite" /> :
    !rows.length ? <CatchEmptyState kind="done" title="Nothing to approve" message="When your assistant prepares a change, it waits here for you." /> : (
      <CatchTable columns={columns} label="Requests to approve" rowKey="key" density="compact" selectedKey={selectedId}
        onRowPressed={(row) => onSelect(row.key)} rows={rows.map((request) => ({key: request.approvalId,
          request: {title: request.summary.headline, subtitle: `${request.agentName} · ${request.permission}`},
          asked: shortDateLabel(request.requestedAt)}))} />
    );
  return (
    <CatchPaneLayout pattern="queue" detailOpen={selectedId !== null}
      main={<><CatchWorkspaceHeader title="Requests" count={requests.data?.length} />{list}</>}
      detail={selected ? <RequestDetail key={selected.approvalId} controller={controller} request={selected} onSelect={onSelect} /> :
        selectedId && requests.data ? <>
          <CatchWorkspaceHeader title="Request" back={{label: "Back to requests", onPressed: () => onSelect(null), close: true}} />
          <CatchEmptyState title="This request isn't waiting any more" message="It was answered, it ran out of time, or the assistant lost its access." />
        </> : <CatchEmptyState title="Pick a request" message="Everything it would change opens here." />} />
  );
}

function RequestDetail({controller, request, onSelect}: {
  controller: RequestsController; request: AssistantRequest; onSelect: (approvalId: string | null) => void;
}) {
  const {isSaving, next, position, rows} = controller;
  const move = (label: string, approvalId: string | null | undefined) =>
    approvalId ? {label, onPressed: () => onSelect(approvalId)} : {label};
  return <>
    <CatchWorkspaceHeader title={request.summary.headline} back={{label: "Back to requests", onPressed: () => onSelect(null), close: true}}
      {...(position ? {position: {label: `${position.index} of ${position.of}`, previous: move("Previous request", position.previous),
        next: move("Next request", position.next)}} : {})} />
    <CatchMetaRow columns={2} entries={[
      {label: "Asked by", value: request.agentName},
      {label: "Permission", value: request.permission},
      {label: "Answer by", value: shortDateLabel(request.approveBy)},
      {label: "By hand", value: "Open this area", href: request.guiPath},
    ]} />
    {request.summary.lines.length ? (
      <CatchSection title="On the record now" dividers="none">
        <CatchStack gap={8}>
          {request.summary.lines.map((line) => <CatchText key={line} as="p" variant="body">{line}</CatchText>)}
        </CatchStack>
      </CatchSection>
    ) : null}
    <CatchSection title="What it would send" dividers="none">
      <CatchMetaRow entries={request.rows.map((row) => ({...row, wide: true}))} />
    </CatchSection>
    <CatchDock recipe="pane" danger={{label: "Decline", isLoading: isSaving, onPressed: () => controller.decline(request)}}
      primary={{label: request.status === "approving" ? "Finish approving" : "Approve", isLoading: isSaving, onPressed: () => controller.approve(request)}}
      next={next ? `Then ${rows.length - 1} left` : "This is the last one"} />
  </>;
}
