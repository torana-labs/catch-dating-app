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
  return <>{visible && <CatchSection dividers="none" title="A demo for them"><CatchStack gap={12}>
    <CatchText tone="secondary" as="p" variant="body-small">Read the demo we made for this organizer and suggest better words. Only we see what you suggest.</CatchText>
    {c.error && <CatchText tone="secondary" as="p" variant="body-small" role="alert">{c.error}</CatchText>}{c.notice && <CatchText tone="secondary" as="p" variant="body-small" role="status">{c.notice}</CatchText>}
    <CatchStack direction="row" gap={8} wrap>
      <CatchButton label="Load the demo again" onPressed={operationPending || c.busy ? null : () => void c.refresh()} variant="secondary" />
      {c.ticket && <CatchButton label="Send it again" onPressed={operationPending || c.busy || !c.data ? null : () => void c.retry()} variant="secondary" />}
    </CatchStack>
    {c.data?.rows.length ? null : c.data ? <CatchEmptyState icon="document" title="No demo is shared with you" /> :
      c.query.isError ? <CatchErrorState mode="inline" title="The demo could not be loaded" onRetry={() => void c.refresh()} /> :
        <CatchSkeleton label="Loading the demo" shape="rows" />}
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
  return <CatchSection dividers="none" title="Suggest better words"><CatchForm onSubmit={(e) => {e.preventDefault(); if (reviewed && valid && !disabled) void propose(row, {
    headline: wording.headline.trim(), scenario: wording.scenario.trim(), cta: wording.cta.trim()});}}><CatchStack gap={12}>
    <CatchText as="h3" variant="title-row">{row.preview.brandName}</CatchText><CatchMetaRow columns={1} entries={[{label: "Headline now", value: row.preview.headline}]} />
    <CatchText tone="secondary" as="p" variant="body-small">{row.preview.scenario}</CatchText>
    <CatchStepList steps={row.preview.steps.map((title) => ({title}))} />
    {row.preview.retainedTools.map((tool, i) => <CatchText tone="secondary" as="p" variant="body-small" key={i}>Keep: {tool}</CatchText>)}
    {row.preview.limitations.map((limit, i) => <CatchText tone="secondary" as="p" variant="body-small" key={i}>{limit}</CatchText>)}
    <CatchText tone="secondary" as="p" variant="body-small">Button: {row.preview.cta}</CatchText><CatchText tone="secondary" as="p" variant="body-small">Only an example. No guests or messages are real.</CatchText>
    {row.proposedWording && <CatchText tone="secondary" as="p" variant="body-small" role="status">We have your suggestion. Until we decide, the demo stays as it is above.</CatchText>}
    <CatchField
      recipe="input"
      title="Your headline"
      value={wording.headline}
      inputMode={disabled ? "inactive" : "editable"}
      onChanged={(headline) => edit({headline})}
    />
    <CatchField
      recipe="input"
      maxLines={2}
      title="Your story"
      value={wording.scenario}
      inputMode={disabled ? "inactive" : "editable"}
      onChanged={(scenario) => edit({scenario})}
    />
    <CatchField
      recipe="input"
      title="Your words on the button"
      value={wording.cta}
      inputMode={disabled ? "inactive" : "editable"}
      onChanged={(cta) => edit({cta})}
    />
    <CatchCheckboxInput label="I checked that it is true and still says it is an example" onChanged={disabled ? null : setReviewed} value={reviewed} />
    <CatchStack direction="row"><CatchButton label="Send your suggestion" onPressed={disabled || !reviewed || !valid ? null : submitForm} type="submit" variant="secondary" /></CatchStack>
  </CatchStack></CatchForm></CatchSection>;
}
