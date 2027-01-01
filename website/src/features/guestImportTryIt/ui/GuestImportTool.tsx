import {
  CatchButton,
  CatchField,
  CatchFilePickerButton,
  CatchForm,
  CatchIcon,
  CatchIndexRow,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import type {ReactNode} from "react";
import {guestImportTryItCopy as copy} from "@content/guestImportTryIt";
import {interpolateContent as fill} from "@content/interpolate";
import {tryItCopy} from "@content/tryIt";
import type {PlaybookLeadForm} from "../../../content/playbook/playbookContract";
import type {TryItProblemStage} from "../../tryIt/model/tryItFrame";
import {columnMappingFields} from "../../tryIt/ui/ColumnMapping";
import {TryItClaimInHost, TryItComeBack, TryItConfirm, TryItFrame, TryItSummaryText, type TryItProblemWords} from "../../tryIt/ui/TryItFrame";
import type {GuestImportFieldProblem, GuestImportStage} from "../model/guestImportFlow";
import {
  guestColumnsRead,
  guestFileSize,
  guestImportAccept,
  guestMappingFields,
  guestMergeSuggestions,
  guestPhoneCounts,
  guestRowsToLookAt,
  guestTagSuggestions,
  type GuestImportResult,
  type GuestImportRow,
} from "../model/guestImportModel";
import {useGuestImportController, type GuestImportController} from "../controllers/useGuestImportController";

interface GuestImportToolProps {
  readonly form: PlaybookLeadForm;
  readonly analyticsPlacement: string;
}

const noop = () => undefined;
/** Rows of a long list shown before "And N more". */
const shownRows = 8;

function fieldText(problem: Exclude<GuestImportFieldProblem, "brandRequired" | "cityRequired"> | undefined): string | null {
  if (!problem) return null;
  if (problem === "nameRequired" || problem === "duplicateColumn" || problem === "invalidMapping") return copy.mapping[problem];
  return copy[problem];
}

function Where() {
  return <CatchText as="p" tone="secondary" variant="body-meta">{copy.where}</CatchText>;
}

function StartStep({controller, form}: {controller: GuestImportController; form: PlaybookLeadForm}) {
  const {state} = controller;
  const error = fieldText(state.fields.file);
  return (
    <CatchForm aria-label={copy.title} noValidate onSubmit={controller.submit} pending={state.busy}>
      <CatchStack gap={12}>
        <CatchText as="p" variant="title-bar">{form.label}</CatchText>
        <CatchStack align="center" direction="row" gap={12} wrap>
          <CatchFilePickerButton accept={guestImportAccept} label={state.file ? copy.chooseAnother : copy.choose}
            leading={<CatchIcon name={state.file ? "check" : "upload"} />} onChanged={state.busy ? null : controller.chooseFile}
            semanticsLabel={fill(copy.chooseFor, {action: state.file ? copy.chooseAnother : copy.choose, label: form.label})} />
          {state.file ? (
            <CatchText as="p" variant="body">{fill(copy.chosen, {name: state.file.name, size: guestFileSize(state.file.size)})}</CatchText>
          ) : null}
        </CatchStack>
        {error ? <CatchText as="p" role="alert" tone="danger" variant="body-small">{error}</CatchText> : (
          <CatchText as="p" tone="secondary" variant="body-small">{copy.accepts}</CatchText>
        )}
        <CatchStack align="start">
          <CatchButton label={form.submitLabel} onPressed={noop} status={state.busy ? "loading" : "idle"} type="submit" />
        </CatchStack>
        {form.note ? <CatchText as="p" tone="secondary" variant="body-small">{form.note}</CatchText> : null}
        <Where />
      </CatchStack>
    </CatchForm>
  );
}

function MappingStep({controller, stage}: {controller: GuestImportController; stage: Extract<GuestImportStage, {name: "mapping"}>}) {
  const {state, flow} = controller;
  const words = copy.mapping;
  return (
    <CatchForm aria-label={words.title} noValidate onSubmit={controller.submitMapping} pending={state.busy}>
      <CatchStack gap={12}>
        <TryItSummaryText summary={stage.summary} />
        <CatchText as="h3" variant="title-bar">{words.title}</CatchText>
        {columnMappingFields({
          fields: guestMappingFields.map((field) => ({id: field, label: copy.fields[field], required: field === "displayName"})),
          headers: stage.headers,
          hints: stage.shapes.map((shape) => shape === "empty" ? null : words.shapes[shape]),
          value: state.mapping,
          onChanged: flow.setColumn,
          words: {
            fieldLabel: (field) => fill(words.fieldLabel, {field}),
            none: words.none,
            column: (header, shape) => shape ? fill(words.column, {header, shape}) : header,
            untitled: (number) => fill(words.untitled, {number}),
          },
          busy: state.busy,
          errorText: fieldText(state.fields.mapping),
        })}
        <CatchStack align="start" direction="row" gap={8} wrap>
          <CatchButton label={words.submit} onPressed={noop} status={state.busy ? "loading" : "idle"} type="submit" />
          <CatchButton label={copy.review.back} onPressed={state.busy ? null : flow.startOver} variant="quiet" />
        </CatchStack>
      </CatchStack>
    </CatchForm>
  );
}

function issueText(row: GuestImportRow): string {
  const issues: Readonly<Record<string, string>> = copy.review.look.issues;
  return row.issueCode && Object.hasOwn(issues, row.issueCode) ? issues[row.issueCode] : issues.other;
}

/** The review's numbers: what saving would add and update, and what it leaves alone. */
function Counts({result}: {result: GuestImportResult}) {
  const words = copy.review;
  const {counts} = result;
  const rows = [
    {title: words.add, value: counts.add},
    {title: words.update, value: counts.update},
    {title: words.unchanged, value: counts.unchanged},
    {title: words.needsReview, value: counts.needsReview + counts.identityConflict},
    {title: words.excluded, value: counts.excluded},
    {title: words.skipped, value: counts.skipped},
  ].filter((row, index) => index < 2 || row.value > 0);
  return (
    <CatchSection container="tile" title={words.counts}>
      {rows.map((row) => <CatchIndexRow density="compact" key={row.title} title={row.title} value={String(row.value)} />)}
    </CatchSection>
  );
}

/** Which column filled each field, and how the phone numbers came out. */
function ColumnsRead({result}: {result: GuestImportResult}) {
  const columns = guestColumnsRead(result, (number) => fill(copy.mapping.untitled, {number}));
  const phones = guestPhoneCounts(result);
  if (!columns.length) return null;
  return (
    <CatchSection container="tile" title={copy.review.columns}>
      {columns.map(({field, header}) => <CatchIndexRow density="compact" key={field} subtitle={header} title={copy.fields[field]} wrap />)}
      {phones.formatted ? <CatchIndexRow density="compact" icon="check" title={fill(copy.review.phones, {count: phones.formatted})} wrap /> : null}
      {phones.invalid ? <CatchIndexRow density="compact" icon="warning" title={fill(copy.review.badPhones, {count: phones.invalid})} wrap /> : null}
    </CatchSection>
  );
}

/** Rows that need a look, each with why, and a switch to leave it out of this import. */
function LookAt({controller, result}: {controller: GuestImportController; result: GuestImportResult}) {
  const {state, flow} = controller;
  const look = copy.review.look;
  const rows = guestRowsToLookAt(result);
  const outRows = result.rows.filter((row) => row.kind === "excluded");
  if (!rows.length && !outRows.length) return null;
  const sent = new Set(outRows.map((row) => row.rowId));
  const changed = state.excluded.size !== sent.size || [...state.excluded].some((rowId) => !sent.has(rowId));
  return (
    <CatchStack gap={8}>
      <CatchText as="h3" variant="title-bar">{look.title}</CatchText>
      <CatchText as="p" tone="secondary" variant="body-small">{look.lead}</CatchText>
      {[...rows, ...outRows].slice(0, 250).map((row) => (
        <CatchField body={fill(look.line, {row: fill(look.row, {row: row.sourceRowNumber}), issue: row.kind === "excluded" ? copy.review.kinds.excluded : issueText(row)})}
          key={row.rowId} onChanged={state.busy ? null : () => flow.toggleExcluded(row.rowId)} recipe="toggle"
          title={fill(look.leaveOut, {name: row.displayName || look.unnamed})} value={state.excluded.has(row.rowId)} />
      ))}
      {changed ? (
        <CatchStack align="start">
          <CatchButton label={look.again} onPressed={state.busy ? null : () => void flow.previewAgain()} status={state.busy ? "loading" : "idle"}
            variant="secondary" />
        </CatchStack>
      ) : null}
    </CatchStack>
  );
}

/** Possible repeats and suggested tags, in the command's words; nothing is merged or tagged here. */
function Suggestions({result}: {result: GuestImportResult}) {
  const merges = guestMergeSuggestions(result);
  const tags = guestTagSuggestions(result);
  return (
    <>
      {merges.length ? (
        <CatchSection container="tile" footer={<CatchText as="p" tone="secondary" variant="body-small">{copy.review.merges.note}</CatchText>}
          title={copy.review.merges.title}>
          {merges.slice(0, shownRows).map((merge) => <CatchIndexRow density="compact" key={`${merge.rowId}-${merge.reason}`} title={merge.label} wrap />)}
          {merges.length > shownRows ? <CatchIndexRow density="compact" title={fill(copy.review.more, {count: merges.length - shownRows})} /> : null}
        </CatchSection>
      ) : null}
      {tags.length ? (
        <CatchSection container="tile" footer={<CatchText as="p" tone="secondary" variant="body-small">{copy.review.tags.note}</CatchText>}
          title={copy.review.tags.title}>
          {tags.slice(0, shownRows).map(({tag, count}) => (
            <CatchIndexRow density="compact" key={tag} title={tag} value={fill(copy.review.tags.count, {count})} />
          ))}
        </CatchSection>
      ) : null}
    </>
  );
}

/** The first guests in the list, with what saving does to each. */
function Guests({result}: {result: GuestImportResult}) {
  const rows = result.rows.filter((row) => row.kind === "add" || row.kind === "update" || row.kind === "unchanged");
  if (!rows.length) return null;
  return (
    <CatchSection container="tile" title={copy.review.guests}>
      {rows.slice(0, shownRows).map((row) => (
        <CatchIndexRow density="compact" key={row.rowId} status={copy.review.kinds[row.kind]} statusTone={row.kind === "add" ? "success" : "secondary"}
          subtitle={fill(copy.review.look.row, {row: row.sourceRowNumber})} title={row.displayName || copy.review.look.unnamed} wrap />
      ))}
      {rows.length > shownRows ? <CatchIndexRow density="compact" title={fill(copy.review.more, {count: rows.length - shownRows})} /> : null}
    </CatchSection>
  );
}

function ReviewStep({controller, stage}: {controller: GuestImportController; stage: Extract<GuestImportStage, {name: "review"}>}) {
  const {state, flow} = controller;
  const {result} = stage;
  const nothing = result.counts.add + result.counts.update === 0;
  return (
    <CatchStack gap={12}>
      <TryItSummaryText summary={stage.summary} />
      <Counts result={result} />
      <ColumnsRead result={result} />
      <LookAt controller={controller} result={result} />
      <Suggestions result={result} />
      <Guests result={result} />
      {nothing ? <CatchText as="p" variant="body">{copy.review.nothing}</CatchText> : null}
      {!nothing && !result.eligibleForApply ? <CatchText as="p" variant="body">{copy.review.blocked}</CatchText> : null}
      <CatchText as="p" tone="secondary" variant="body-small">{copy.review.note}</CatchText>
      <TryItConfirm back={copy.review.back} busy={state.busy} label={copy.review.confirm} onBack={flow.startOver}
        onConfirm={result.eligibleForApply ? () => void flow.confirm() : null} />
      <Where />
    </CatchStack>
  );
}

/** Saved: the import's numbers, then where to see the guests (Catch Host, signed in with the same phone). */
function DoneStep({controller, stage, placement}: {controller: GuestImportController; stage: Extract<GuestImportStage, {name: "done"}>; placement: string}) {
  const imported = stage.result.import;
  return (
    <CatchStack gap={16}>
      <TryItSummaryText summary={stage.summary} />
      {imported ? (
        <CatchSection container="tile" title={copy.done.title}>
          <CatchIndexRow density="compact" title={copy.done.added} value={String(imported.createdCount)} />
          <CatchIndexRow density="compact" title={copy.done.updated} value={String(imported.updatedCount)} />
          {imported.skippedCount ? <CatchIndexRow density="compact" title={copy.done.skipped} value={String(imported.skippedCount)} /> : null}
        </CatchSection>
      ) : null}
      <TryItClaimInHost lead={copy.done.lead} phone={controller.state.caller?.phoneNumber ?? null} placement={placement} recordStep={controller.recordStep} />
      <TryItComeBack caller={controller.state.caller} />
    </CatchStack>
  );
}

function problemText(reason: string): string {
  const refusals: Readonly<Record<string, string>> = copy.refusals;
  if (Object.hasOwn(refusals, reason)) return refusals[reason];
  const problems: Readonly<Record<string, string>> = tryItCopy.problems;
  return Object.hasOwn(problems, reason) ? problems[reason] : tryItCopy.problems.failed;
}

/** Problems a retry cannot fix: the file, the city, or the caller's rights. */
const final = new Set(["invalid", "market_not_open", "multiple_organizers", "not_configured", "not_allowed", "city_unavailable", "intake_refused",
  "unreadable", ...Object.keys(copy.refusals)]);

const problemWords = ({reason}: TryItProblemStage): TryItProblemWords => ({lines: [problemText(reason)], retriable: !final.has(reason)});

function StageBody({controller, form, analyticsPlacement}: GuestImportToolProps & {controller: GuestImportController}) {
  const {stage} = controller.state;
  switch (stage.name) {
    case "mapping":
      return <MappingStep controller={controller} stage={stage} />;
    case "review":
      return <ReviewStep controller={controller} stage={stage} />;
    case "done":
      return <DoneStep controller={controller} placement={analyticsPlacement} stage={stage} />;
    // The frame draws the other shared steps.
    default:
      return <StartStep controller={controller} form={form} />;
  }
}

const words = {title: copy.title, private: copy.where, back: copy.review.back, working: copy.working};

function GuestImportTool(props: GuestImportToolProps) {
  const controller = useGuestImportController();
  return (
    <TryItFrame controller={controller} problem={problemWords} words={words}>
      <StageBody {...props} controller={controller} />
    </TryItFrame>
  );
}

/**
 * Guest records' try-it tool in a tool form's place (features/playbook's
 * tool slot): choose a guest list, the phone step, then guests.import-list
 * end to end into the visitor's private draft event. The same card in a
 * try band or a closing band. Keyed by page, band and form, so each starts
 * empty.
 */
export function guestImportToolNode(props: {form: PlaybookLeadForm; pageId: string; sectionId: string}): ReactNode {
  const key = `${props.pageId}-${props.sectionId}-${props.form.id}`;
  return <GuestImportTool analyticsPlacement={`try_it_${props.pageId}_${props.sectionId}`} form={props.form} key={key} />;
}
