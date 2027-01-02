import {monthDayYear, readerTimeZone} from "@catch/web-data/dates";
import {
  CatchButton, CatchCheckboxInput, CatchEmptyState, CatchField, CatchForm, CatchMetaRow, CatchNotice, CatchSection, CatchStack, CatchText,
} from "@catch/web-ui";
import {useEffect, useState} from "react";
import {selectOptions} from "../../../shared/ui/selectOptions";
import {submitForm} from "../../../shared/ui/submitForm";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import {usePartnerOutreachController} from "../controllers/usePartnerOutreachController";
import type {PartnerOutreachApi} from "../model/partnerOutreachTypes";

export function PartnerOutreachWorkspace(props: {actorUid: string; organizerId: string;
  assignmentRevision: number; accessExpiresAt: string; channel: string | null;
  isCurrentSession: () => boolean; parentAccessCurrent?: boolean; onRecoveryChange?: (scope: string, unresolved: boolean) => void; api?: PartnerOutreachApi}) {
  return <OutreachBody key={`${props.actorUid}:${props.organizerId}:${props.assignmentRevision}`} {...props} />;
}
function OutreachBody(props: Parameters<typeof PartnerOutreachWorkspace>[0]) {
  const c = usePartnerOutreachController(props);
  const recoveryScope = `${props.actorUid}:${props.organizerId}:${props.assignmentRevision}`;
  const {onRecoveryChange} = props;
  useEffect(() => {onRecoveryChange?.(recoveryScope, Boolean(c.ticket));},
    [c.ticket, onRecoveryChange, recoveryScope]);
  useEffect(() => () => {onRecoveryChange?.(recoveryScope, false);},
    [onRecoveryChange, recoveryScope]);
  const operationPending = useAdminOperationPending();
  const [contactId, setContactId] = useState("");
  const [opportunityId, setOpportunityId] = useState("");
  const [chosen, setChosen] = useState<Record<string, number>>({});
  const [reviewedHash, setReviewedHash] = useState<string | null>(null);
  const [sentHash, setSentHash] = useState<string | null>(null);
  const [occurredAt, setOccurredAt] = useState("");
  const prepared = c.prepared;
  const draft = c.currentDraft;
  const reviewKey = draft ? `${draft.draftId}:${draft.draft.contentHash}` : null;
  const pending = operationPending || c.busy;
  const blocked = pending || !!c.ticket;
  const selections = prepared?.clauses.filter((row) => chosen[row.clauseId] === row.revision) ?? [];
  const ids = (kind: "observation" | "capability" | "reference" | "cta") =>
    selections.filter((row) => row.kind === kind).map((row) => row.clauseId);
  const channel = props.channel === "email" ? "email" : "message";
  const canGenerate = prepared?.researchStatus === "qualified" && prepared.contacts.some((row) => row.contactId === contactId) &&
    prepared.opportunities.some((row) => row.opportunityId === opportunityId) &&
    ["email", "whatsapp", "other"].includes(props.channel ?? "") &&
    ids("observation").length > 0 && ids("capability").length > 0 && ids("cta").length > 0 &&
    ids("observation").length <= 12 && ids("capability").length <= 12 &&
    ids("reference").length <= 8 && ids("cta").length <= 8;
  if (props.parentAccessCurrent === false) return null;
  return <CatchSection dividers="none" title="Private preparation and manual outreach"><CatchStack gap={12}>
    {c.error && <CatchNotice body={c.error} recipe="inline" tone="danger" />}
    {c.notice && <CatchText tone="secondary" as="p" variant="body-small" role="status">{c.notice}</CatchText>}
    <CatchStack direction="row" gap={8} wrap>
      <CatchButton label="Refresh preparation and access" onPressed={pending ? null : () => void c.refresh()} size="sm" variant="secondary" />
      {c.ticket && <CatchButton label="Retry unchanged outreach action" onPressed={pending || !prepared ? null : () => void c.retry()} size="sm" variant="secondary" />}
    </CatchStack>
    {!prepared ? <CatchEmptyState variant="inline" title={c.preparation.isFetching && !c.preparation.isError ? "Checking preparation and access…" :
      "Current preparation is unavailable. Refresh this lead to check access and source freshness."} /> : <>
      <CatchMetaRow columns={1} entries={[{label: "Research status", value: prepared.researchStatus.replaceAll("_", " ")}]} />
      <CatchText tone="secondary" as="p" variant="body-small">Choose reviewed wording and confirm its facts before using it. Source details appear only when separately approved for partner sharing.</CatchText>
      <CatchForm onSubmit={(event) => {event.preventDefault(); if (!canGenerate) return;
        void c.generate({organizerId: props.organizerId, contactId, opportunityId,
          observationIds: ids("observation"), capabilityIds: ids("capability"),
          referenceIds: ids("reference"), ctaIds: ids("cta"), channel, purpose: "first_message"});
      }}><CatchStack gap={12}>
        <CatchField
          recipe="select"
          title="Current contact"
          value={contactId}
          onChanged={(value) => setContactId(value ?? "")}
          inputMode={blocked ? "inactive" : "editable"}
          {...selectOptions([{value: "", label: "Choose a contact"}, ...prepared.contacts.map((row) =>
            ({value: row.contactId, label: `${row.displayName} · ${row.role}`}))])}
        />
        <CatchField
          recipe="select"
          title="Opportunity"
          value={opportunityId}
          onChanged={(value) => setOpportunityId(value ?? "")}
          inputMode={blocked ? "inactive" : "editable"}
          {...selectOptions([{value: "", label: "Choose an opportunity"}, ...prepared.opportunities.map((row) =>
            ({value: row.opportunityId, label: `${row.motion} · ${row.stage.replaceAll("_", " ")}`}))])}
        />
        {prepared.clauses.map((row) => <CatchStack gap={8} key={`${row.clauseId}:${row.revision}`}>
          <CatchCheckboxInput
            label={`${row.kind}: ${row.text}`}
            onChanged={blocked ? null : (checked) => setChosen((old) => ({...old, [row.clauseId]: checked ? row.revision : 0}))}
            value={chosen[row.clauseId] === row.revision}
          />
          {row.evidence.map((source) => <CatchStack gap={8} key={source.evidenceId}>
            <CatchMetaRow entries={[
              {label: "Approved source", value: source.sourceRef},
              {label: "Observed", value: `${monthDayYear(source.observedAt, readerTimeZone)} · ${source.confidence} confidence`},
            ]} />
            {source.excerpt && <CatchText tone="secondary" as="p" variant="body-small">{source.excerpt}</CatchText>}
          </CatchStack>)}
        </CatchStack>)}
        <CatchStack direction="row"><CatchButton label="Prepare draft from selected wording" onPressed={blocked || !canGenerate ? null : submitForm} type="submit" size="sm" /></CatchStack>
      </CatchStack></CatchForm>
      {draft && <>
        {draft.draft.subject && <CatchField
          recipe="input"
          title="Reviewed draft subject"
          value={draft.draft.subject}
          onChanged={() => {}}
          inputMode="readOnly"
        />}
        <CatchField
          recipe="input"
          title="Exact draft wording"
          value={draft.draft.text}
          onChanged={() => {}}
          maxLines={8}
          inputMode="readOnly"
        />
        <CatchText tone="secondary" as="p" variant="body-small">Select different approved wording to prepare another draft.</CatchText>
        {draft.status === "pending_review" && <>
          <CatchCheckboxInput label="I verified these facts, the tone and my established contact channel."
            onChanged={blocked ? null : (checked) => setReviewedHash(checked ? reviewKey : null)}
            value={reviewedHash === reviewKey} />
          <CatchStack direction="row"><CatchButton label="Confirm exact composition review" onPressed={blocked || reviewedHash !== reviewKey ? null : () => void c.review()} size="sm" variant="secondary" /></CatchStack>
        </>}
        {draft.status === "approved" && <>
          <CatchStack direction="row"><CatchButton label="Prepare exact wording for manual copy" onPressed={blocked ? null : () => void c.copy()} size="sm" variant="secondary" /></CatchStack>
          <CatchText tone="secondary" as="p" variant="body-small">Copy the reviewed text above into your established contact channel and send it yourself.</CatchText>
          <CatchForm onSubmit={(event) => {event.preventDefault();
            if (sentHash !== reviewKey || !/^\d{4}-\d\d-\d\dT\d\d:\d\d$/u.test(occurredAt)) return;
            const date = new Date(`${occurredAt}:00.000Z`);
            if (!Number.isFinite(date.getTime()) || !["email", "whatsapp", "other"].includes(props.channel ?? "")) return;
            void c.record(props.channel as "email" | "whatsapp" | "other", date.toISOString());
          }}><CatchStack gap={12}>
            <CatchField
              recipe="input"
              title="When you manually sent it (UTC)"
              value={occurredAt}
              onChanged={setOccurredAt}
              inputMode={blocked ? "inactive" : "editable"}
              keyboardType="datetime"
            />
            <CatchCheckboxInput label="I manually sent this exact reviewed draft."
              onChanged={blocked ? null : (checked) => setSentHash(checked ? reviewKey : null)}
              value={sentHash === reviewKey} />
            <CatchStack direction="row"><CatchButton label="Record my manual-send attestation" onPressed={blocked || sentHash !== reviewKey || !occurredAt ? null : submitForm} type="submit" size="sm" variant="secondary" /></CatchStack>
          </CatchStack></CatchForm>
        </>}
      </>}
    </>}
  </CatchStack></CatchSection>;
}
