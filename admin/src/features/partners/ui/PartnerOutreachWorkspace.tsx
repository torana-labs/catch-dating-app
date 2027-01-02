import {monthDayYear, readerTimeZone} from "@catch/web-data/dates";
import {
  CatchButton,
  CatchCheckboxInput,
  CatchEmptyState,
  CatchField,
  CatchForm,
  CatchMetaRow,
  CatchMomentField,
  CatchNotice,
  CatchSection,
  CatchStack,
  CatchText, CatchErrorState, CatchSkeleton
} from "@catch/web-ui";
import {useEffect, useState} from "react";
import {displayAdminCode} from "../../../shared/ui/adminPresentation";
import {selectOptions} from "../../../shared/ui/selectOptions";
import {submitForm} from "../../../shared/ui/submitForm";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import {usePartnerOutreachController} from "../controllers/usePartnerOutreachController";
import type {PartnerOutreachApi, PartnerPreparation} from "../model/partnerOutreachTypes";

type Clause = PartnerPreparation["clauses"][number];
const clauseKinds: Record<Clause["kind"], string> = {
  observation: "About them", capability: "What we do", reference: "Another host", cta: "Question or next step",
};
const confidenceLabels: Record<Clause["evidence"][number]["confidence"], string> = {
  high: "we are sure", medium: "we are fairly sure", low: "we are not sure",
};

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
  const [occurredAt, setOccurredAt] = useState<string | null>(null);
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
  return <CatchSection dividers="none" title="Write to them"><CatchStack gap={12}>
    {c.error && <CatchNotice body={c.error} recipe="inline" tone="danger" />}
    {c.notice && <CatchText tone="secondary" as="p" variant="body-small" role="status">{c.notice}</CatchText>}
    <CatchStack direction="row" gap={8} wrap>
      <CatchButton label="Load the sentences again" onPressed={pending ? null : () => void c.refresh()} variant="secondary" />
      {c.ticket && <CatchButton label="Send it again" onPressed={pending || !prepared ? null : () => void c.retry()} variant="secondary" />}
    </CatchStack>
    {!prepared ? c.preparation.isFetching && !c.preparation.isError ? <CatchSkeleton label="Loading what you can use" shape="rows" /> :
      <CatchErrorState mode="inline" title="What you can use could not be loaded" message="You may have lost access to this lead, or the connection failed."
        onRetry={() => void c.refresh()} /> : <>
      {prepared.researchStatus === "qualified" ? null : <CatchText tone="secondary" as="p" variant="body-small">We are still checking this organizer, so you can't write a draft yet.</CatchText>}
      <CatchText tone="secondary" as="p" variant="body-small">Choose the sentences to use, and check that they are true. You see where a sentence comes from only when we may show you.</CatchText>
      <CatchForm onSubmit={(event) => {event.preventDefault(); if (!canGenerate) return;
        void c.generate({organizerId: props.organizerId, contactId, opportunityId,
          observationIds: ids("observation"), capabilityIds: ids("capability"),
          referenceIds: ids("reference"), ctaIds: ids("cta"), channel, purpose: "first_message"});
      }}><CatchStack gap={12}>
        <CatchField
          recipe="select"
          title="Who it is for"
          value={contactId}
          onChanged={(value) => setContactId(value ?? "")}
          inputMode={blocked ? "inactive" : "editable"}
          {...selectOptions([{value: "", label: "Choose someone"}, ...prepared.contacts.map((row) =>
            ({value: row.contactId, label: `${row.displayName} · ${row.role}`}))])}
        />
        <CatchField
          recipe="select"
          title="About"
          value={opportunityId}
          onChanged={(value) => setOpportunityId(value ?? "")}
          inputMode={blocked ? "inactive" : "editable"}
          {...selectOptions([{value: "", label: "Choose what it is about"}, ...prepared.opportunities.map((row) =>
            ({value: row.opportunityId, label: `${displayAdminCode(row.motion)} · ${displayAdminCode(row.stage)}`}))])}
        />
        {prepared.clauses.map((row) => <CatchStack gap={8} key={`${row.clauseId}:${row.revision}`}>
          <CatchCheckboxInput
            label={`${clauseKinds[row.kind]}: ${row.text}`}
            onChanged={blocked ? null : (checked) => setChosen((old) => ({...old, [row.clauseId]: checked ? row.revision : 0}))}
            value={chosen[row.clauseId] === row.revision}
          />
          {row.evidence.map((source) => <CatchStack gap={8} key={source.evidenceId}>
            <CatchMetaRow entries={[
              {label: "Where it comes from", value: source.sourceRef},
              {label: "Seen", value: `${monthDayYear(source.observedAt, readerTimeZone)} · ${confidenceLabels[source.confidence]}`},
            ]} />
            {source.excerpt && <CatchText tone="secondary" as="p" variant="body-small">{source.excerpt}</CatchText>}
          </CatchStack>)}
        </CatchStack>)}
        <CatchStack direction="row"><CatchButton label="Make the draft" onPressed={blocked || !canGenerate ? null : submitForm} type="submit" /></CatchStack>
      </CatchStack></CatchForm>
      {draft && <>
        {draft.draft.subject && <CatchField
          recipe="input"
          title="Subject"
          value={draft.draft.subject}
          onChanged={() => {}}
          inputMode="readOnly"
        />}
        <CatchField
          recipe="input"
          title="Your message"
          value={draft.draft.text}
          onChanged={() => {}}
          maxLines={8}
          inputMode="readOnly"
        />
        <CatchText tone="secondary" as="p" variant="body-small">To change it, choose other sentences above and make the draft again.</CatchText>
        {draft.status === "pending_review" && <>
          <CatchCheckboxInput label="I checked that this is true, sounds right and goes to them the way we normally talk."
            onChanged={blocked ? null : (checked) => setReviewedHash(checked ? reviewKey : null)}
            value={reviewedHash === reviewKey} />
          <CatchStack direction="row"><CatchButton label="It's right" onPressed={blocked || reviewedHash !== reviewKey ? null : () => void c.review()} variant="secondary" /></CatchStack>
        </>}
        {draft.status === "approved" && <>
          <CatchStack direction="row"><CatchButton label="Get it ready to copy" onPressed={blocked ? null : () => void c.copy()} variant="secondary" /></CatchStack>
          <CatchText tone="secondary" as="p" variant="body-small">Copy the message above and send it yourself, the way you normally talk to them.</CatchText>
          <CatchForm onSubmit={(event) => {event.preventDefault();
            if (sentHash !== reviewKey || !occurredAt || !["email", "whatsapp", "other"].includes(props.channel ?? "")) return;
            void c.record(props.channel as "email" | "whatsapp" | "other", occurredAt);
          }}><CatchStack gap={12}>
            <CatchMomentField label="When you sent it" value={occurredAt} onChanged={blocked ? null : setOccurredAt} />
            <CatchCheckboxInput label="I sent this message word for word."
              onChanged={blocked ? null : (checked) => setSentHash(checked ? reviewKey : null)}
              value={sentHash === reviewKey} />
            <CatchStack direction="row"><CatchButton label="Save that I sent it" onPressed={blocked || sentHash !== reviewKey || !occurredAt ? null : submitForm} type="submit" variant="secondary" /></CatchStack>
          </CatchStack></CatchForm>
        </>}
      </>}
    </>}
  </CatchStack></CatchSection>;
}
