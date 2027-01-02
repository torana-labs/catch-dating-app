import {monthDayYear, readerTimeZone} from "@catch/web-data/dates";
import {CatchButton, CatchEmptyState, CatchErrorState, CatchStack, CatchIndexRow, CatchSection, CatchText, CatchSkeleton} from "@catch/web-ui";
import {dataMode} from "../../../shared/api/dataMode";
import type {SalesImportedHistoryRecord, SalesImportedHistoryRow} from "../model/salesHistoryTypes";
import {useSalesHistoryController} from "../controllers/useSalesHistoryController";

const dispositionLabels: Record<SalesImportedHistoryRow["disposition"], string> = {
  promoted: "Kept", skipped: "Left out", review_needed: "To check",
};
const kindLabels: Record<SalesImportedHistoryRecord["kind"], string> = {
  activity: "Something that happened", observation: "Something noticed", benchmark: "A comparison",
};
const chronologyLabels: Record<SalesImportedHistoryRecord["relativeChronology"], string | null> = {
  first_touch: "first contact", last_touch: "last contact", unspecified: null,
};

function sourceDate(record: SalesImportedHistoryRecord): string {
  return record.dateCertainty === "source_exact" && record.occurredAt ? monthDayYear(record.occurredAt, readerTimeZone) : "Date not known";
}

function Paging({back, next, onBack, onNext, what}: {back: boolean; next: boolean; onBack: () => void; onNext: () => void; what: string}) {
  if (!back && !next) return null;
  return (
    <CatchStack direction="row" gap={12} wrap>
      <CatchButton label={`Previous ${what}`} variant="secondary" size="sm" onPressed={back ? onBack : null} />
      <CatchButton label={`Next ${what}`} variant="secondary" size="sm" onPressed={next ? onNext : null} />
    </CatchStack>
  );
}

function ImportedHistory({actorUid, organizerId}: {actorUid: string; organizerId: string}) {
  const c = useSalesHistoryController({organizerId, actorUid});
  const records = c.records.data?.records ?? [];
  const rows = c.rows.data?.rows ?? [];
  const count = (disposition: string) => rows.filter((row) => row.disposition === disposition).length;
  if (c.rows.isError || c.records.isError) {
    return <CatchSection title="From old spreadsheets" dividers="none">
      <CatchErrorState mode="inline" title="The old spreadsheets could not be loaded"
        onRetry={() => {
                 void c.rows.refetch(); void c.records.refetch();
               }} />
    </CatchSection>;
  }
  return (
    <CatchStack gap={28}>
      <CatchText tone="secondary" as="p" variant="body-small">
        What earlier spreadsheets said. It may be out of date, and it doesn't mean we may contact them or that a message arrived.
      </CatchText>
      <CatchSection title="From old spreadsheets" dividers="none"
        empty={c.records.isPending ? <CatchSkeleton label="Loading the old spreadsheets" shape="rows" /> : <CatchEmptyState icon="history" title="Nothing on this page" />}>
        {records.map((record) => <CatchIndexRow key={record.recordId} title={record.sourceValue} titleVariant="body-small"
          subtitle={[kindLabels[record.kind], `column ${record.sourceColumn}`, sourceDate(record),
            chronologyLabels[record.relativeChronology], `row ${record.sourceRowId}`].filter(Boolean).join(" · ")} />)}
      </CatchSection>
      <Paging back={c.recordBack.length > 0} next={Boolean(c.records.data?.nextCursor)} onBack={c.previousRecords} onNext={c.nextRecords} what="records" />
      <CatchSection title="Rows we looked at" dividers="none"
        empty={c.rows.isPending ? <CatchSkeleton label="Loading the rows" shape="rows" /> : <CatchEmptyState title="No rows on this page" />}>
        {rows.map((row) => <CatchIndexRow key={row.rowId} title={dispositionLabels[row.disposition]} titleVariant="body-small"
          subtitle={[row.reason, `row ${row.sourceRowId}`].join(" · ")} />)}
      </CatchSection>
      {c.rows.isSuccess ? <CatchText tone="secondary" as="p" variant="body-small" role="status">
        On this page: {count("promoted")} kept, {count("skipped")} left out, {count("review_needed")} to check.
      </CatchText> : null}
      <Paging back={c.rowBack.length > 0} next={Boolean(c.rows.data?.nextCursor)} onBack={c.previousRows} onNext={c.nextRows} what="rows" />
    </CatchStack>
  );
}

/**
 * A host's past: next steps already finished and, for the team, what earlier spreadsheets said. Imported material
 * doesn't establish a current fit, contact permission, message delivery or next step. Unknown dates stay unknown.
 */
export function SalesHostHistoryWorkspace({actorUid, canSeeImported, finished, organizerId}: {
  actorUid: string;
  canSeeImported: boolean;
  finished: ReadonlyArray<{taskId: string; title: string; subtitle: string}>;
  organizerId: string;
}) {
  return (
    <CatchStack gap={28}>
      <CatchSection title="Finished next steps" count={finished.length} dividers="none" empty="None finished yet.">
        {finished.map((task) => <CatchIndexRow key={task.taskId} title={task.title} titleVariant="body-small" subtitle={task.subtitle} />)}
      </CatchSection>
      {!canSeeImported ? null : dataMode() === "sample" ?
        <CatchSection title="From old spreadsheets" dividers="none">
          <CatchEmptyState icon="history" title="Sample hosts have no old spreadsheets" />
        </CatchSection> :
        <ImportedHistory key={`${actorUid}:${organizerId}`} actorUid={actorUid} organizerId={organizerId} />}
    </CatchStack>
  );
}
