import {
  CatchButton,
  CatchDateField,
  CatchField,
  CatchFilePickerButton,
  CatchForm,
  CatchIndexRow,
  CatchMetricTile,
  CatchMoneyField,
  CatchNumberField,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {useId, type ReactNode} from "react";
import {interpolateContent as fill} from "@content/interpolate";
import {activeMarket} from "@content/markets";
import {marketCurrency} from "@content/markets/money";
import {pastSalesTryItCopy as copy} from "@content/pastSalesTryIt";
import {tryItCopy} from "@content/tryIt";
import type {PlaybookLeadForm} from "../../../content/playbook/playbookContract";
import type {TryItProblemStage} from "../../tryIt/model/tryItFrame";
import {tryItLocalDate} from "../../tryIt/model/tryItModel";
import {columnMappingFields} from "../../tryIt/ui/ColumnMapping";
import {TryItClaimInHost, TryItComeBack, TryItConfirm, TryItFrame, TryItSummaryText, type TryItProblemWords} from "../../tryIt/ui/TryItFrame";
import type {PastSalesFlowState, PastSalesStage} from "../model/pastSalesFlow";
import {
  formatPastSalesCount as count,
  formatPastSalesMoney,
  formatPastSalesRate,
  pastSalesAccept,
  pastSalesInputLimits,
  pastSalesMappingFields,
  pastSalesToday,
  type PastSalesDetailField,
  type PastSalesDetails,
  type PastSalesReport,
} from "../model/pastSalesModel";
import {usePastSalesToolController, type PastSalesToolController} from "../controllers/usePastSalesToolController";

const noop = () => undefined;
const dash = "–";

interface PastSalesToolProps {
  readonly form: PlaybookLeadForm;
  readonly analyticsPlacement: string;
}

/** The most each amount field takes, as its error line states it. */
const fieldMaxima: Partial<Record<PastSalesDetailField, string>> = {
  ticketPrice: formatPastSalesMoney(pastSalesInputLimits.ticketPrice, activeMarket.currencyCode),
  feePercent: `${pastSalesInputLimits.feePercent}%`,
  feePerTicket: formatPastSalesMoney(pastSalesInputLimits.feePerTicket, activeMarket.currencyCode),
};

function detailError(state: PastSalesFlowState, field: PastSalesDetailField): string | null {
  const problem = state.detailProblems[field];
  if (!problem) return null;
  return problem === "dateInFuture" ? copy.dateInFuture : fill(copy.errorTooLarge, {max: fieldMaxima[field] ?? ""});
}

function StartStep({controller, form}: {controller: PastSalesToolController; form: PlaybookLeadForm}) {
  const {state, flow} = controller;
  const fileLabelId = useId();
  const fileError = state.fields.file ? copy[state.fields.file] : null;
  const {details} = state;
  const detail = (field: PastSalesDetailField) => ({error: detailError(state, field), label: copy[field], labelMode: "visible"}) as const;
  const setDetail = <K extends PastSalesDetailField>(field: K) => state.busy ? null : (value: PastSalesDetails[K]) => flow.setDetail(field, value);
  return (
    <CatchStack gap={12}>
      <CatchForm aria-label={copy.title} noValidate onSubmit={controller.submit} pending={state.busy}>
        <CatchStack gap={16}>
          <CatchStack aria-labelledby={fileLabelId} gap={8} role="group">
            <CatchText as="p" id={fileLabelId} variant="title-row">{form.label}</CatchText>
            <CatchStack align="start">
              <CatchFilePickerButton accept={pastSalesAccept} label={state.file ? copy.changeFile : copy.chooseFile}
                onChanged={state.busy ? null : flow.chooseFile} />
            </CatchStack>
            {state.file ? <CatchText as="p" variant="body">{fill(copy.chosenFile, {name: state.file.name})}</CatchText> : null}
            {fileError ? (
              <CatchText aria-live="assertive" as="p" role="alert" tone="danger" variant="body-small">{fileError}</CatchText>
            ) : <CatchText as="p" tone="secondary" variant="body-small">{copy.fileHelp}</CatchText>}
          </CatchStack>
          <CatchText as="p" variant="title-row">{copy.eventTitle}</CatchText>
          <CatchField inputHint={copy.eventNameHint} inputMode={state.busy ? "inactive" : "editable"} labelMode="visible" maxLength={120}
            onChanged={(value) => flow.setDetail("eventName", value)} recipe="input" title={copy.eventName} value={details.eventName} />
          <CatchDateField {...detail("eventDate")} help={copy.eventDateHelp} last={pastSalesToday()} onChanged={setDetail("eventDate")} value={details.eventDate} />
          <CatchMoneyField {...detail("ticketPrice")} amount={details.ticketPrice} currency={marketCurrency} help={copy.ticketPriceHelp}
            onChanged={setDetail("ticketPrice")} />
          <CatchText as="p" variant="title-row">{copy.feeTitle}</CatchText>
          <CatchNumberField {...detail("feePercent")} decimals={2} help={copy.feePercentHelp} onChanged={setDetail("feePercent")} unit="%" value={details.feePercent} />
          <CatchMoneyField {...detail("feePerTicket")} amount={details.feePerTicket} currency={marketCurrency} help={copy.feePerTicketHelp}
            onChanged={setDetail("feePerTicket")} />
          <CatchStack align="start">
            <CatchButton label={form.submitLabel} onPressed={noop} status={state.busy ? "loading" : "idle"} type="submit" />
          </CatchStack>
        </CatchStack>
      </CatchForm>
      <CatchText as="p" tone="secondary" variant="body-meta">{form.note ?? copy.private}</CatchText>
    </CatchStack>
  );
}

function MappingStep({controller, headers, shapes}: {controller: PastSalesToolController; headers: readonly string[]; shapes: readonly string[]}) {
  const {state, flow} = controller;
  const mapping = copy.mapping;
  const problem = Object.values(state.mappingProblems)[0];
  return (
    <CatchForm aria-label={mapping.title} noValidate onSubmit={controller.submitMapping} pending={state.busy}>
      <CatchStack gap={12}>
        <TryItSummaryText summary={{headline: mapping.title, lines: [mapping.lead]}} />
        {columnMappingFields({
          busy: state.busy,
          errorText: problem ? mapping[problem] : null,
          fields: pastSalesMappingFields.map((field) => ({id: field, label: mapping.fields[field], required: field === "displayName"})),
          headers,
          hints: shapes.map((shape) => mapping.shapes[shape] ?? null),
          onChanged: flow.setMapping,
          value: state.mapping,
          words: {
            column: (header, hint) => hint ? fill(mapping.column, {header, hint}) : header,
            fieldLabel: (label) => label,
            none: mapping.none,
            untitled: (number) => fill(mapping.untitled, {number: String(number)}),
          },
        })}
        <CatchStack align="start" direction="row" gap={8} wrap>
          <CatchButton label={mapping.submit} onPressed={noop} status={state.busy ? "loading" : "idle"} type="submit" />
          <CatchButton label={copy.review.back} onPressed={state.busy ? null : flow.startOver} variant="quiet" />
        </CatchStack>
      </CatchStack>
    </CatchForm>
  );
}

/**
 * The night as the command read it. Every figure is the command's; where
 * one is missing (no check-ins, no earlier nights, no fee it can work out)
 * the tile shows a dash and its reason, never a number of its own.
 */
function ReportView({report}: {report: PastSalesReport}) {
  const words = copy.report;
  const currency = report.currency;
  const money = (minor: number | null) => minor !== null && currency ? formatPastSalesMoney(minor, currency) : dash;
  const salesNote = {file: words.salesFromFile, estimate: words.salesEstimate, mixed: words.salesMixed, none: words.salesNone}[report.amountSource];
  const {attendance, guests, fees} = report;
  const catchFee = fees.catch;
  const difference = fees.differenceMinor;
  const types = report.byTicketType.length > 1 || report.byTicketType.some((type) => type.ticketType) ? report.byTicketType : [];
  return (
    <CatchStack gap={16}>
      <CatchStack columns={2}>
        <CatchMetricTile label={words.tickets} value={count(report.ticketsSold)} />
        <CatchMetricTile label={words.sales} note={salesNote} value={money(report.grossSalesMinor)} />
        <CatchMetricTile label={words.came} value={attendance ? formatPastSalesRate(attendance.showRate) : dash}
          note={attendance ? fill(words.cameNote, {came: count(attendance.came), sold: count(attendance.came + attendance.noShows)}) : words.attendanceMissing} />
        <CatchMetricTile label={words.guests} value={guests ? count(guests.firstTime) : dash}
          note={guests ? fill(words.guestsNote, {repeat: count(guests.repeat)}) : words.guestsMissing} />
      </CatchStack>
      {types.length ? (
        <CatchSection container="tile" title={words.byType}>
          {types.map((type) => (
            <CatchIndexRow density="compact" key={type.ticketType ?? ""} subtitle={fill(words.typeCount, {count: count(type.count)})}
              title={type.ticketType ?? words.untypedTicket} value={type.grossMinor === null ? undefined : money(type.grossMinor)} wrap />
          ))}
        </CatchSection>
      ) : null}
      <CatchText as="p" variant="title-row">{words.feesTitle}</CatchText>
      <CatchStack columns={2}>
        <CatchMetricTile label={words.catchFee} value={catchFee ? money(catchFee.feeMinor) : dash}
          note={catchFee ? fill(words.catchFeeNote, {days: String(catchFee.freeTrialDays)}) :
            (fees.catchReason ? words.catchFeeReasons[fees.catchReason] : undefined) ?? words.catchFeeUnknown} />
        <CatchMetricTile label={words.currentFee} value={fees.current ? formatPastSalesMoney(fees.current.feeMinor, fees.current.currency) : dash}
          note={fees.current ? words.currentFeeNote : words.currentFeeMissing} />
      </CatchStack>
      <CatchMetricTile label={words.difference} value={difference === null ? dash : money(Math.abs(difference))}
        note={difference === null ? words.differenceMissing : difference > 0 ? words.differenceLess : difference < 0 ? words.differenceMore : words.differenceSame} />
      <CatchText as="p" tone="secondary" variant="body-meta">{fees.gatewayNote}</CatchText>
      {report.skippedRows > 0 ? <CatchText as="p" tone="secondary" variant="body-meta">{fill(words.skipped, {count: count(report.skippedRows)})}</CatchText> : null}
    </CatchStack>
  );
}

const shownRows = 5;

function ReviewStep({controller, stage}: {controller: PastSalesToolController; stage: Extract<PastSalesStage, {name: "review"}>}) {
  const {state, flow} = controller;
  const review = copy.review;
  const rows = stage.rows;
  return (
    <CatchStack gap={16}>
      <TryItSummaryText summary={{headline: fill(copy.report.title, {name: stage.report.eventName, date: tryItLocalDate(stage.report.localDate)}), lines: []}} />
      <ReportView report={stage.report} />
      {rows.length ? (
        <CatchStack gap={8}>
          <CatchSection container="tile" title={fill(review.rowsTitle, {count: count(rows.length)})}>
            {rows.slice(0, shownRows).map((row) => (
              <CatchIndexRow density="compact" key={row.rowId} title={row.displayName || fill(review.row, {number: String(row.sourceRowNumber)})} wrap
                subtitle={[fill(review.row, {number: String(row.sourceRowNumber)}), ...row.issues.map((issue) => review.issues[issue] ?? review.unknownIssue)].join(" · ")} />
            ))}
            {rows.length > shownRows ? <CatchIndexRow density="compact" title={fill(review.moreRows, {count: count(rows.length - shownRows)})} /> : null}
          </CatchSection>
          <CatchText as="p" tone="secondary" variant="body-small">{review.rowsLead}</CatchText>
        </CatchStack>
      ) : null}
      <CatchText as="p" tone="secondary" variant="body-small">{rows.length ? review.note : `${review.note} ${review.saveNote}`}</CatchText>
      <TryItConfirm back={review.back} busy={state.busy} label={rows.length ? review.leaveOut : review.save} onBack={flow.startOver}
        onConfirm={() => void (rows.length ? flow.leaveOutRows() : flow.confirm())} />
    </CatchStack>
  );
}

const finalProblems = new Set(["invalid", "refused", "market_not_open", "multiple_organizers", "not_configured", "not_allowed"]);

/** The problem's words: the command's own reason when the site words it, else the shared try-it words. */
function problemWords({reason, code, summary}: TryItProblemStage): TryItProblemWords {
  const known = code ? copy.reasons[code] : undefined;
  const problems: Readonly<Record<string, string>> = tryItCopy.problems;
  const lines = known ? [known] : reason === "refused" && summary ? [summary.headline, ...summary.lines] :
    [reason === "refused" || reason === "invalid" ? copy.fileUnreadable : problems[reason] ?? tryItCopy.problems.failed];
  return {lines, retriable: !known && !finalProblems.has(reason), startOver: copy.review.back};
}

function DoneStep({controller, stage, placement}: {controller: PastSalesToolController; stage: Extract<PastSalesStage, {name: "done"}>; placement: string}) {
  const {report, imported} = stage;
  return (
    <CatchStack gap={16}>
      <TryItSummaryText summary={{headline: fill(copy.done.title, {name: report.eventName}),
        lines: imported ? [fill(copy.done.guests, {count: count(imported.createdCount + imported.updatedCount)})] : []}} />
      <ReportView report={report} />
      <TryItClaimInHost lead={tryItCopy.nothingLive} phone={controller.state.caller?.phoneNumber ?? null} placement={placement} recordStep={controller.recordStep} />
      <TryItComeBack caller={controller.state.caller} />
    </CatchStack>
  );
}

function StageBody({controller, form, analyticsPlacement}: PastSalesToolProps & {controller: PastSalesToolController}) {
  const {stage} = controller.state;
  switch (stage.name) {
    case "mapping":
      return <MappingStep controller={controller} headers={stage.headers} shapes={stage.shapes} />;
    case "review":
      return <ReviewStep controller={controller} stage={stage} />;
    case "done":
      return <DoneStep controller={controller} placement={analyticsPlacement} stage={stage} />;
    // The frame draws the other shared steps.
    default:
      return <StartStep controller={controller} form={form} />;
  }
}

const words = {title: copy.title, private: copy.private, back: copy.review.back, working: tryItCopy.working.busy};

/**
 * Reports' export upload: the visitor's sales or guest export into a report
 * of that night and the fee comparison (sales.import-past), behind the
 * try-it phone step, saved to their private profile only when they say so.
 */
function PastSalesTool(props: PastSalesToolProps) {
  const controller = usePastSalesToolController();
  return (
    <TryItFrame controller={controller} problem={problemWords} words={words}>
      <StageBody {...props} controller={controller} />
    </TryItFrame>
  );
}

/**
 * Reports' tool in a tool form's place (the try band's second column),
 * keyed by page, band and form so each starts empty.
 */
export function pastSalesToolNode(props: {form: PlaybookLeadForm; placement: "split" | "cta"; pageId: string; sectionId: string}): ReactNode {
  const key = `${props.pageId}-${props.sectionId}-${props.form.id}`;
  return <PastSalesTool analyticsPlacement={`try_it_${props.pageId}_${props.sectionId}`} form={props.form} key={key} />;
}
