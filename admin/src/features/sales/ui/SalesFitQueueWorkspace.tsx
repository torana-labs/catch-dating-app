import {monthDayYear, readerTimeZone} from "@catch/web-data/dates";
import {dataMode} from "../../../shared/api/dataMode";
import {useSalesFitQueueController} from
  "../controllers/useSalesFitQueueController";
import type {FitQueueEntry, FitQueueView} from
  "../model/salesFitQueueTypes";
import {holdLabels} from "../model/salesLabels";
import {CatchButton, CatchEmptyState, CatchErrorState, CatchStack, CatchIndexRow, CatchPageTabBar, CatchSection, CatchTable, CatchText, type CatchTableColumn, CatchSkeleton} from "@catch/web-ui";

const views: Array<{id: FitQueueView; label: string}> = [
  {id: "ranked", label: "Scored"},
  {id: "needs_research", label: "Needs research"},
  {id: "outreach_review_candidate", label: "Ready to check"},
];
function fitLabel(row: FitQueueEntry): string {
  if (row.score === null) return row.status === "review_required" ?
    "The proof disagrees" : "No score yet, more proof needed";
  return `${row.score.toFixed(1)} of 100 · ${row.priority} priority`;
}
function dateLabel(value: string | null): string {
  if (!value) return "No end date";
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? "Date not known" :
    monthDayYear(date, readerTimeZone);
}

export function renderSalesFitQueueWorkspace(actorUid: string,
  onOpenHost: (organizerId: string) => void) {
  return dataMode() === "sample" ? <CatchEmptyState title="How well hosts fit"
    message="This works only with real records. Sample hosts have no scores." /> : <SalesFitQueueWorkspace actorUid={actorUid}
    onOpenHost={onOpenHost} />;
}

interface QueueRow {
  key: string;
  host: {title: string; subtitle?: string};
  fit: string;
  state: string;
  through: string;
  actions: {refresh: () => void; open: () => void};
}

const small = {variant: "secondary", size: "sm"} as const;

function SalesFitQueueWorkspace({actorUid, onOpenHost}: {
  actorUid: string;
  onOpenHost: (organizerId: string) => void;
}) {
  const c = useSalesFitQueueController({actorUid});
  const rows = c.page.data?.rows ?? [];
  const locked = c.busy || Boolean(c.pending);
  const columns: CatchTableColumn<QueueRow>[] = [
    {key: "host", label: "Host", kind: "title"},
    {key: "fit", label: "Score", width: "230px"},
    {key: "state", label: "Where it is", width: "170px"},
    {key: "through", label: "Good until", width: "150px"},
    {key: "actions", label: "Actions", width: "210px", render: (row) => <CatchStack gap={8} direction="row">
      <CatchButton {...small} label="Score again" onPressed={locked ? null : row.actions.refresh} />
      <CatchButton {...small} label="Open host" onPressed={row.actions.open} />
    </CatchStack>},
  ];
  const tableRows: QueueRow[] = rows.map((row) => ({key: row.organizerId,
    host: {title: row.name, ...(row.city ? {subtitle: row.city} : {})},
    fit: fitLabel(row),
    state: row.suppressionStatus !== "clear" ? holdLabels[row.suppressionStatus] :
      row.duplicateReviewRequired ? "May be the same host twice" :
      row.status === "review_required" ? "The proof disagrees" :
      row.status === "needs_research" ? "Needs research" :
      c.view === "outreach_review_candidate" ? "Check who to contact" : "Scored",
    through: row.expiresAt ? dateLabel(row.expiresAt) : "Needs proof",
    actions: {refresh: () => void c.refreshHost(row.organizerId), open: () => onOpenHost(row.organizerId)},
  }));
  return <CatchSection title="How well hosts fit" dividers="none">
    <CatchStack gap={12}>
      <CatchText tone="secondary" as="p" variant="body-small">Scores come from the proof we have. This list helps you choose whom to look into next. It doesn't mean we may contact them.</CatchText>
      <CatchPageTabBar label="Which hosts" selected={c.view} size="sm" fill={false}
        options={views.map((view) => ({value: view.id, label: view.label}))}
        onChanged={(value) => c.changeView(value as FitQueueView)} />
      {c.view === "outreach_review_candidate" ? <CatchText tone="secondary" as="p" variant="body-small">
        These hosts have a score, meet our outreach rules, and aren't on hold or listed twice. Check the person and the sources before anyone writes to them.</CatchText> : null}
      {c.page.isPending ? <CatchSkeleton label="Loading scores" shape="rows" /> : null}
      {c.page.isError ? <CatchErrorState mode="inline" title={c.view === "outreach_review_candidate" ?
               "The outreach rules or the list could not be loaded" : "The scores could not be loaded"}
        onRetry={() => void c.page.refetch()} /> : null}
      {c.error ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">{c.error}</CatchText> : null}
      {c.notice ? <CatchText tone="secondary" as="p" variant="body-small" role="status">{c.notice}</CatchText> : null}
      {c.page.data?.omittedExpiredInPage ? <CatchText tone="secondary" as="p" variant="body-small" role="status">
        {c.page.data.omittedExpiredInPage} {c.page.data.omittedExpiredInPage === 1 ? "score is" : "scores are"} too old and left out here. Score from the start and go on until they are back.
      </CatchText> : null}
      {c.page.isSuccess && !rows.length ? <CatchEmptyState title={c.page.data.nextCursor ?
        "None on this page. Look at the next one." : "No hosts here yet. Score hosts from the start, or add proof to a host."} /> : null}
      {tableRows.length ? <CatchTable columns={columns} rows={tableRows} label="How well hosts fit" rowKey="key" density="compact" /> : null}
      <CatchStack gap={8} direction="row" wrap>
        <CatchButton {...small} label="Previous page" onPressed={!c.history.length || c.busy ? null : c.previousPage} />
        <CatchButton {...small} label="Next page" onPressed={!c.page.data?.nextCursor || c.busy ? null : c.nextPage} />
        <CatchButton {...small} label="Score from the start, 10 at a time" onPressed={locked ? null : () => void c.startBatch()} />
        {c.nextBatchCursor ? <CatchButton {...small} label="Go on with 10 more" onPressed={locked ? null : () => void c.continueBatch()} /> : null}
        {c.pending ? <CatchButton {...small} label="Send it again" onPressed={c.busy ? null : () => void c.retryPending()} /> : null}
      </CatchStack>
      {c.lastBatch ? <CatchText tone="secondary" as="p" variant="body-small" role="status">
        {c.lastBatch.rows.filter((row) => row.result === "refreshed").length} scored again.{" "}
        {c.lastBatch.rows.filter((row) => row.result === "needs_review").length}
        {" "}need someone to check their sources.
      </CatchText> : null}
      {c.lastBatch?.rows.filter((row) => row.result === "needs_review").map((row) => <CatchIndexRow key={row.organizerId} titleVariant="body-small"
        title={row.reason || "A source needs checking."}
        trailing={<CatchButton {...small} label="Open host" onPressed={() => onOpenHost(row.organizerId)} />} />)}
    </CatchStack>
  </CatchSection>;
}
