import {
  CatchButton, CatchCheckboxInput, CatchEmptyState, CatchField, CatchForm, CatchMetaRow, CatchSection, CatchStack, CatchStepList, CatchText, CatchErrorState, CatchSkeleton
} from "@catch/web-ui";
import {useEffect, useState} from "react";
import {submitForm} from "../../../shared/ui/submitForm";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import {usePartnerDemoReviewController} from "../controllers/usePartnerDemoReviewController";
import type {PartnerDemoReviewApi} from "../api/partnerDemoReview";
import type {PartnerDemoReviewRow, DemoReviewWording} from "../../../shared/domain/salesDemoReview";
export function PartnerDemoReviewWorkspace(props: {actorUid: string; organizerId: string; assignmentRevision: number;
  accessExpiresAt: string; isCurrentSession: () => boolean; parentAccessCurrent?: boolean;
  onRecoveryChange?: (scope: string, unresolved: boolean) => void; api?: PartnerDemoReviewApi}) {
  return <ReviewBody key={`${props.actorUid}:${props.organizerId}:${props.assignmentRevision}`} {...props} />;
}
function ReviewBody(props: Parameters<typeof PartnerDemoReviewWorkspace>[0]) {
  const c = usePartnerDemoReviewController(props); const operationPending = useAdminOperationPending();
  const recoveryScope = `demo:${props.actorUid}:${props.organizerId}:${props.assignmentRevision}`;
  const {onRecoveryChange} = props;
  useEffect(() => {onRecoveryChange?.(recoveryScope, Boolean(c.ticket));}, [c.ticket, onRecoveryChange, recoveryScope]);
  useEffect(() => () => {onRecoveryChange?.(recoveryScope, false);}, [onRecoveryChange, recoveryScope]);
  const visible = props.parentAccessCurrent !== false;
  const retained = props.isCurrentSession() && c.query.data?.organizerId === props.organizerId &&
    c.query.data.assignmentRevision === props.assignmentRevision ? c.query.data : null;
  return <>{visible && <CatchSection dividers="none" title="Private synthetic preview"><CatchStack gap={12}>
    <CatchText tone="secondary" as="p" variant="body-small">Review the sample and propose wording for Owner review. This review creates no invitation or organizer control.</CatchText>
    {c.error && <CatchText tone="secondary" as="p" variant="body-small" role="alert">{c.error}</CatchText>}{c.notice && <CatchText tone="secondary" as="p" variant="body-small" role="status">{c.notice}</CatchText>}
    <CatchStack direction="row" gap={8} wrap>
      <CatchButton label="Refresh private previews" onPressed={operationPending || c.busy ? null : () => void c.refresh()} variant="secondary" />
      {c.ticket && <CatchButton label="Retry unchanged preview proposal" onPressed={operationPending || c.busy || !c.data ? null : () => void c.retry()} variant="secondary" />}
    </CatchStack>
    {c.data?.rows.length ? null : c.data ? <CatchEmptyState icon="document" title="No preview is shared with you" /> :
      c.query.isError ? <CatchErrorState mode="inline" title="Private previews could not be loaded" onRetry={() => void c.refresh()} /> :
        <CatchSkeleton label="Loading shared previews" shape="rows" />}
  </CatchStack></CatchSection>}
    {retained?.rows.map((row) => <PreviewEditor key={`${row.blueprintId}:${row.previewHash}:${row.proposalRevision}`} row={row}
      visible={visible && !!c.data} disabled={operationPending || c.busy || !!c.ticket} propose={c.propose} />)}
  </>;
}
function PreviewEditor({row, visible, disabled, propose}: {row: PartnerDemoReviewRow; visible: boolean; disabled: boolean;
  propose: (row: PartnerDemoReviewRow, wording: DemoReviewWording) => Promise<boolean>}) {
  const [wording, setWording] = useState<DemoReviewWording>(row.proposedWording ?? {headline: row.preview.headline, scenario: row.preview.scenario, cta: row.preview.cta});
  const [reviewed, setReviewed] = useState(false);
  const edit = (patch: Partial<DemoReviewWording>) => {setWording((v) => ({...v, ...patch})); setReviewed(false);};
  const valid = Object.values(wording).every((v) => typeof v === "string" && v.trim().length > 0 && v.trim().length <= 160 && !/[<>\u0000-\u001f]/u.test(v));
  if (!visible) return null;
  return <CatchSection dividers="none" title="Review shared composition"><CatchForm onSubmit={(e) => {e.preventDefault(); if (reviewed && valid && !disabled) void propose(row, {
    headline: wording.headline.trim(), scenario: wording.scenario.trim(), cta: wording.cta.trim()});}}><CatchStack gap={12}>
    <CatchText as="h3" variant="title-row">{row.preview.brandName}</CatchText><CatchMetaRow columns={1} entries={[{label: "Approved headline", value: row.preview.headline}]} />
    <CatchText tone="secondary" as="p" variant="body-small">{row.preview.scenario}</CatchText>
    <CatchStepList steps={row.preview.steps.map((title) => ({title}))} />
    {row.preview.retainedTools.map((tool, i) => <CatchText tone="secondary" as="p" variant="body-small" key={i}>Keep: {tool}</CatchText>)}
    {row.preview.limitations.map((limit, i) => <CatchText tone="secondary" as="p" variant="body-small" key={i}>{limit}</CatchText>)}
    <CatchText tone="secondary" as="p" variant="body-small">Approved call to action: {row.preview.cta}</CatchText><CatchText tone="secondary" as="p" variant="body-small">Sample only. No guests, messages or admissions are real.</CatchText>
    {row.proposedWording && <CatchText tone="secondary" as="p" variant="body-small" role="status">Your wording is awaiting Owner review. The approved preview remains above.</CatchText>}
    <CatchField
      recipe="input"
      title="Proposed headline"
      value={wording.headline}
      inputMode={disabled ? "inactive" : "editable"}
      onChanged={(headline) => edit({headline})}
    />
    <CatchField
      recipe="input"
      maxLines={2}
      title="Proposed scenario"
      value={wording.scenario}
      inputMode={disabled ? "inactive" : "editable"}
      onChanged={(scenario) => edit({scenario})}
    />
    <CatchField
      recipe="input"
      title="Proposed call to action"
      value={wording.cta}
      inputMode={disabled ? "inactive" : "editable"}
      onChanged={(cta) => edit({cta})}
    />
    <CatchCheckboxInput label="I reviewed the wording and kept the simulation limitations truthful" onChanged={disabled ? null : setReviewed} value={reviewed} />
    <CatchStack direction="row"><CatchButton label="Propose wording for Owner review" onPressed={disabled || !reviewed || !valid ? null : submitForm} type="submit" variant="secondary" /></CatchStack>
  </CatchStack></CatchForm></CatchSection>;
}
