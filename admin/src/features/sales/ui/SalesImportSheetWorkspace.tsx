import {brand} from "@catch/brand";
import {
  CatchButton,
  CatchCheckboxInput,
  CatchEmptyState,
  CatchField,
  CatchFilePickerButton,
  CatchStack,
  CatchIndexRow,
  CatchIcon,
  CatchText,
  CatchMetaRow,
  CatchNotice,
  CatchSection,
  CatchSheet,
} from "@catch/web-ui";
import {useState} from "react";
import {
  salesColumnLabel, salesImportColumns, salesImportTemplate, unusedSalesColumns, type SalesImportColumnKey,
} from "../model/salesImportColumns";
import {salesErrorMessage, selectChoices} from "../model/salesLabels";
import {
  salesHeldRowCount, salesImportRowProblem, salesImportSkipGroups, salesImportSkipped, type SalesImportSkipGroup,
} from "../model/salesImports";
import {salesImportBatchSize, type SalesImportSheetController} from "../controllers/useSalesImportSheetController";
import {salesCsvIdentityColumns} from "../model/salesCsv";

const dispositionLabels: Record<string, string> = {created: "New host", matched: "Updates a host"};
const identityLabels: Record<string, string> = {lead_index: "matched by phone or email", organizer_match: "matched by Instagram or site"};
const columnTitles = Object.fromEntries(salesImportColumns.map((column) => [column.key, column.title])) as
  Record<SalesImportColumnKey, string>;

const rowLabel = (sourceRowId: string) => sourceRowId.replace(/^row-/u, "Row ");
const rowCount = (count: number) => `${count} row${count === 1 ? "" : "s"}`;

function downloadTemplate() {
  const url = URL.createObjectURL(new Blob([salesImportTemplate], {type: "text/csv"}));
  const link = document.createElement("a");
  link.href = url;
  link.download = "sales-import-template.csv";
  link.click();
  URL.revokeObjectURL(url);
}

/** What a file can hold, before one is chosen. */
function AcceptedColumns() {
  return (
    <CatchSection title="Columns you can include"
      footer={<CatchStack gap={8} align="start">
        <CatchText tone="secondary" as="p" variant="body-small">
          A new host needs a name, a city and at least one of Instagram, website, email, phone or contact details. Other columns are
          kept privately with each row.
        </CatchText>
        <CatchButton label="Download a CSV template" variant="secondary" size="sm" onPressed={downloadTemplate} />
      </CatchStack>}>
      {salesImportColumns.map((column) => <CatchIndexRow key={column.key} title={column.title} titleVariant="body-small" wrap
        subtitle={column.use} {...(column.required ? {status: "Required"} : {})} />)}
    </CatchSection>
  );
}

/** Skipped rows, one line for each reason. */
function SkippedRows({groups, title = "Skipped"}: {groups: readonly SalesImportSkipGroup[]; title?: string}) {
  if (!groups.length) return null;
  return (
    <CatchSection title={title} count={groups.reduce((sum, group) => sum + group.count, 0)}>
      {groups.map((group) => <CatchIndexRow key={group.reason} titleVariant="body-small" titleMaxLines={3} wrap
        title={`${rowCount(group.count)}: ${salesImportRowProblem(group.reason)}`} subtitle={group.names} />)}
    </CatchSection>
  );
}

function outcomeFacts(counts: Record<string, number>) {
  const skipped = salesImportSkipped(counts);
  return [
    {label: "New hosts", value: counts.created ?? 0},
    {label: "Match a host", value: counts.matched ?? 0},
    {label: "Skipped", value: skipped, ...(skipped ? {tone: "warning" as const} : {})},
  ];
}

const appliedFacts = (counts: Record<string, number>) => outcomeFacts(counts).map((fact, index) =>
  ({...fact, label: ["Hosts added", "Hosts updated", "Rows skipped"][index]!}));

/** What an import did, once every batch is applied. It stays until the sheet is closed. */
function ImportSummary({c}: {c: SalesImportSheetController}) {
  if (!c.finished) return null;
  const waiting = salesHeldRowCount(c.finished.rows);
  return (
    <CatchStack gap={16}>
      <CatchSection title={`${c.name} is imported`}>
        <CatchMetaRow columns={2} entries={[{label: "Rows in the file", value: c.rowCount}, ...appliedFacts(c.finished.counts)]} />
      </CatchSection>
      <SkippedRows groups={salesImportSkipGroups(c.finished.rows, c.nameOf)} />
      {waiting ? <CatchNotice recipe="inline" body={`${rowCount(waiting)} ${waiting === 1 ? "is" : "are"} kept in Leads to check, below Imports. Complete them there, or import the file again with the missing details.`} /> : null}
    </CatchStack>
  );
}

/** Which of the file's columns were matched, which need a choice and which no field uses. */
function ColumnMatches({c}: {c: SalesImportSheetController}) {
  const label = (index: number) => salesColumnLabel(c.headers, index);
  const automatic = salesImportColumns.filter(({key}) => (c.mapping[key] ?? -1) >= 0 && c.mapping[key] === c.matched.mapping[key]);
  const unclear = c.matched.unclear.filter(({key}) => (c.mapping[key] ?? -1) < 0);
  const unused = unusedSalesColumns(c.headers, c.mapping);
  return (
    <CatchMetaRow columns={1} entries={[
      ...(automatic.length ? [{label: "Matched automatically", value: automatic.map(({key, title}) =>
        `${title}: ${label(c.mapping[key] ?? -1)}`).join(", ")}] : []),
      ...(unclear.length ? [{label: "More than one column fits, so choose one", tone: "warning" as const,
        value: unclear.map(({key, columns}) => `${columnTitles[key]}: ${columns.map(label).join(" or ")}`).join(", ")}] : []),
      ...(unused.length ? [{label: "Not used, but kept with each row", value: unused.map(label).join(", ")}] : []),
    ]} />
  );
}

/** Reviews one CSV a batch at a time. The server's preview changes nothing until a batch is applied. */
export function SalesImportSheetWorkspace({controller: c, isSaving, onClose}: {
  controller: SalesImportSheetController; isSaving: boolean; onClose: () => void;
}) {
  const [choosing, setChoosing] = useState(false);
  // A file whose columns were all matched goes straight to what it would do.
  const mustChoose = c.mapping.name < 0 || c.matched.unclear.some(({key}) => (c.mapping[key] ?? -1) < 0);
  const preview = c.preview.data && !c.batchApplied ? c.preview.data : null;
  const counts = preview?.counts ?? {};
  const planned = preview ? `: add ${counts.created ?? 0}, update ${counts.matched ?? 0}` : "";
  // Rows skipped only because new hosts are off get one message of their own.
  const skipGroups = salesImportSkipGroups(preview?.rows.filter((row) =>
    !(c.skippedForChoice && row.reason === "identity_unresolved")) ?? [], c.nameOf);
  const inBatch = Math.min(salesImportBatchSize, c.rowCount - c.batch * salesImportBatchSize);
  const columns = [{value: "-1", label: "None"},
    ...c.headers.map((_, index) => ({value: String(index), label: salesColumnLabel(c.headers, index)}))];
  const column = (title: string, key: keyof typeof c.mapping) => <CatchField key={key} recipe="select" title={title}
    value={String(c.mapping[key] ?? -1)} inputMode={isSaving ? "inactive" : "editable"}
    onChanged={(value) => { setChoosing(true); c.setMapping({[key]: Number(value ?? -1)}); }} {...selectChoices(columns)} />;
  const shown = c.results.get(c.batchApplied ? c.batch : c.lastApplied ?? -1);
  const shownBatch = (c.batchApplied ? c.batch : c.lastApplied ?? 0) + 1;
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title="Import a CSV" subtitle="Settings · Sales"
      footer={c.finished ? <CatchButton label="Done" fullWidth onPressed={onClose} /> : <CatchButton fullWidth
        label={!c.rows.length ? "Apply" : `Apply batch ${c.batch + 1}${planned}`}
        onPressed={preview && c.reviewed && !isSaving ? () => void c.apply() : null} />}>
      {c.finished ? <ImportSummary c={c} /> : <CatchStack gap={16}>
        {c.hasApplied ? <CatchMetaRow columns={1} entries={[{label: "Import", value: c.name}]} /> :
          <CatchField recipe="input" title="Name this import" value={c.name} onChanged={c.setName}
            inputMode={isSaving ? "inactive" : "editable"}
            helperText="Keeps batches from the same file together, so it can't change once a batch is applied." />}
        <CatchStack gap={8} align="start">
          <CatchFilePickerButton accept=".csv,text/csv" label="Choose CSV" leading={<CatchIcon name="upload" size={16} />}
            onChanged={isSaving ? null : (file) => void c.chooseFile(file)} />
          {c.fileName ? <CatchText tone="secondary" as="p" variant="body-small" role="status">
            {c.fileName} · {c.rowCount} rows, in {c.batchCount} batch{c.batchCount === 1 ? "" : "es"} of up to {salesImportBatchSize}.
            Nothing changes until you apply a batch.
          </CatchText> : null}
          {c.fileError ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">{c.fileError}</CatchText> : null}
        </CatchStack>
        {c.rows.length ? null : <AcceptedColumns />}
        {c.rows.length ? <>
          <ColumnMatches c={c} />
          {choosing || mustChoose ? <>
            {column("Host name column", "name")}
            {column("Summary column", "summary")}
            {column(`${brand.name} host ID (optional)`, "organizerId")}
            {column("Past research (optional)", "researchStatus")}
            <CatchSection title="Identity columns (optional)">
              <CatchStack gap={16}>
                {salesCsvIdentityColumns.map((key) => column(columnTitles[key], key))}
              </CatchStack>
            </CatchSection>
            <CatchText tone="secondary" as="p" variant="body-small">
              A row without a {brand.name} host ID is matched by its phone, email, Instagram or site. A row that matches no host, or
              could be more than one, waits in Leads to check. A name alone never matches. New hosts start as Needs research; past
              research is kept as history and doesn't qualify anyone.
            </CatchText>
          </> : null}
          {mustChoose ? null : <CatchButton recipe="text" label={choosing ? "Hide the columns" : "Change columns"}
            onPressed={() => setChoosing(!choosing)} />}
          {c.canCreate ? <>
            <CatchCheckboxInput label="Add a new host for each row that matches none" value={c.createMissing}
              onChanged={c.hasApplied || isSaving ? null : c.setCreateMissing} />
            <CatchText tone="secondary" as="p" variant="body-small">
              A new host is private: no public page, hidden in the app, unclaimed, and checked against the do-not-list
              first. It needs a city and an Instagram, site, email or phone.
            </CatchText>
          </> : null}
          {c.batchCount > 1 ? <CatchField recipe="select" title="Batch to review" value={String(c.batch)}
            inputMode={isSaving ? "inactive" : "editable"} onChanged={(value) => c.setBatch(Number(value ?? 0))}
            {...selectChoices(Array.from({length: c.batchCount}, (_, index) => ({value: String(index),
              label: `Batch ${index + 1}${c.applied.includes(index) ? ", applied" : ""}`})))} /> : null}
        </> : null}
        {c.packetError ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">{c.packetError}</CatchText> : null}
        {c.rows.length && c.mapping.name < 0 ? <CatchText tone="secondary" as="p" variant="body-small" role="status">
          Choose the host name column to see this batch.</CatchText> : null}
        {c.batchCount > 1 && (c.forecast.data || c.forecast.isFetching || c.forecast.isError || c.fileProblem) ?
          <CatchSection title={c.hasApplied ? "Whole file, as forecast before the first batch" : "Whole file"}>
            {c.forecast.data ? <CatchStack gap={12}>
              <CatchMetaRow columns={2} entries={[{label: "Rows", value: c.forecast.data.packetRowCount},
                ...outcomeFacts(c.forecast.data.counts)]} />
              <CatchText tone="secondary" as="p" variant="body-small">
                This counts rows that match a host an earlier batch adds. A later batch on its own can show more new hosts than it will
                add, until the ones before it are applied.
              </CatchText>
            </CatchStack> : c.forecast.isFetching ? <CatchText tone="secondary" as="p" variant="body-small" role="status">Checking the whole file…</CatchText> :
              <CatchEmptyState title="The whole file could not be forecast"
                message={c.fileProblem || `${salesErrorMessage(c.forecast.error, "The check did not finish. Try again.")} Each batch is still checked before you apply it.`}
                {...(c.fileProblem ? {} : {actions: <CatchButton label="Try again" variant="secondary" size="sm"
                  onPressed={() => void c.forecast.refetch()} />})} />}
          </CatchSection> : null}
        {shown ? <>
          <CatchSection title={`Batch ${shownBatch} is applied`}>
            <CatchMetaRow columns={2} entries={appliedFacts(shown.counts)} />
          </CatchSection>
          <SkippedRows title={`Skipped in batch ${shownBatch}`} groups={salesImportSkipGroups(shown.rows, c.nameOf)} />
        </> : null}
        {c.skippedForChoice ? <CatchNotice recipe="inline" tone="warning"
          body={`${rowCount(c.skippedForChoice)} will be skipped because adding new hosts is off.`}
          {...(c.hasApplied || isSaving ? {} : {action: {label: "Add them as new hosts", onPressed: () => c.setCreateMissing(true)}})} /> : null}
        {c.preview.isFetching && !preview ? <CatchText tone="secondary" as="p" variant="body-small" role="status">Checking this batch…</CatchText> : null}
        {c.preview.isError ? <CatchEmptyState title="This batch could not be checked" message={salesErrorMessage(c.preview.error, "Nothing was added or updated. Try again.")}
          actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={() => void c.preview.refetch()} />} /> : null}
        {preview ? <>
          <CatchSection title={`Batch ${c.batch + 1} of ${c.batchCount}`}>
            <CatchMetaRow columns={2} entries={[{label: "Rows", value: inBatch}, ...outcomeFacts(counts)]} />
          </CatchSection>
          <SkippedRows groups={skipGroups} />
          <CatchButton recipe="text" label={c.showAllRows ? "Hide the rows" : `See all ${preview.rows.length} rows in this batch`}
            onPressed={() => c.setShowAllRows(!c.showAllRows)} />
          {c.showAllRows ? <CatchSection title="This batch" count={preview.rows.length}>
            {preview.rows.map((row) => <CatchIndexRow key={row.sourceRowId} titleVariant="body-small"
              title={`${rowLabel(row.sourceRowId)}: ${c.nameOf(row.sourceRowId) ?? "Unnamed"}`}
              subtitle={dispositionLabels[row.disposition] ?
                [row.reason === "new_organizer" ? "New host, private, no page" : dispositionLabels[row.disposition],
                  row.identityMethod ? identityLabels[row.identityMethod] : null]
                  .filter(Boolean).join(", ") :
                `Skipped: ${salesImportRowProblem(row.reason)}`} />)}
          </CatchSection> : null}
          <CatchCheckboxInput label="I reviewed every row in this batch" value={c.reviewed}
            onChanged={isSaving ? null : c.setReviewed} />
        </> : null}
      </CatchStack>}
    </CatchSheet>
  );
}
