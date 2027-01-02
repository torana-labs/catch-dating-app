import {brand} from "@catch/brand";
import {CatchButton, CatchField, CatchStack, CatchMetaRow, CatchText} from "@catch/web-ui";
import {useEffect, useLayoutEffect, useMemo, useRef, useState} from "react";
import type {ReactNode} from "react";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import {errorText} from "../../../shared/errors/errorText";
import {selectChoices} from "../model/salesLabels";
import type {ApprovedClause, DraftFacts, DraftSourceRequest} from
  "../model/salesIntelligenceTypes";
import type {SalesContact, SalesOpportunity} from "../model/salesTypes";

type SubmitResult = unknown | null;

export interface SalesOutreachCompositionReviewProps {
  organizerId: string;
  evaluatedAt: string;
  /** Null while the host's record is still being read. */
  eligible: boolean | null;
  blocked: boolean;
  contacts: SalesContact[];
  opportunities: SalesOpportunity[];
  clauses: ApprovedClause[];
  nextContactCursor: string | null;
  hasPreviousContacts: boolean;
  onNextContacts: (cursor: string) => void;
  onPreviousContacts: () => void;
  /** Reads what the server would write from. Nothing is saved. */
  onCheckFacts: (request: DraftSourceRequest) => Promise<DraftFacts>;
  onGenerate: (request: DraftSourceRequest) => Promise<SubmitResult>;
}

function label(value: string): string {
  return value.replaceAll("_", " ").replace(/\b\w/gu,
    (letter) => letter.toUpperCase());
}

function isCurrentApprovedClause(row: ApprovedClause, evaluatedAt: string): boolean {
  return row.state === "approved" && row.permission !== "withdrawn" &&
    Date.parse(row.validUntil) > Date.parse(evaluatedAt) &&
    (row.kind !== "reference" || row.permission === "private_mention");
}

/**
 * Lower-case module API keeps this cohesive feature panel private while allowing
 * the owning Sales workspace and focused tests to render the exact same flow.
 */
export function salesOutreachCompositionReview(
  props: SalesOutreachCompositionReviewProps,
): ReactNode {
  return <SalesOutreachCompositionReviewBody key={props.organizerId} {...props} />;
}

function SalesOutreachCompositionReviewBody({organizerId, evaluatedAt,
  eligible, blocked, contacts: sourceContacts, opportunities: sourceOpportunities,
  clauses, nextContactCursor, hasPreviousContacts, onNextContacts,
  onPreviousContacts, onCheckFacts, onGenerate}: SalesOutreachCompositionReviewProps) {
  const [contactId, setContactId] = useState("");
  const [opportunityId, setOpportunityId] = useState("");
  const [observationId, setObservationId] = useState("");
  const [capabilityId, setCapabilityId] = useState("");
  const [referenceId, setReferenceId] = useState("");
  const [ctaId, setCtaId] = useState("");
  const [channel, setChannel] = useState<"email" | "message">("email");
  const [submitting, setSubmitting] = useState(false);
  const [submittedKey, setSubmittedKey] = useState("");
  const [notice, setNotice] = useState("");
  const [error, setError] = useState("");
  const [facts, setFacts] = useState<DraftFacts["bundle"] | null>(null);
  const [checking, setChecking] = useState(false);
  const [refusal, setRefusal] = useState("");
  const factsRead = useRef(0);
  const mounted = useRef(false);
  const submission = useRef(false);
  const epoch = useRef(0);

  useLayoutEffect(() => {
    mounted.current = true;
    epoch.current += 1;
    return () => {
      mounted.current = false;
      epoch.current += 1;
      submission.current = false;
    };
  }, []);

  const contacts = sourceContacts.filter((row) =>
    row.relationship.contactabilityStatus === "draft_reviewed");
  const opportunities = sourceOpportunities.filter((row) =>
    row.stage === "ready_to_contact");
  const approved = clauses.filter((row) =>
    isCurrentApprovedClause(row, evaluatedAt));
  const ofKind = (kind: ApprovedClause["kind"]) => approved.filter((row) =>
    row.kind === kind);
  const selectedContact = contacts.find((row) => row.contactId === contactId);
  const selectedOpportunity = opportunities.find((row) =>
    row.opportunityId === opportunityId);
  const selectedObservation = ofKind("observation").find((row) =>
    row.clauseId === observationId);
  const selectedCapability = ofKind("capability").find((row) =>
    row.clauseId === capabilityId);
  const selectedReference = referenceId ? ofKind("reference").find((row) =>
    row.clauseId === referenceId) : null;
  const selectedCta = ofKind("cta").find((row) => row.clauseId === ctaId);
  const request = selectedContact && selectedOpportunity &&
    selectedObservation && selectedCapability && selectedCta &&
    (!referenceId || selectedReference) ? {
      organizerId,
      contactId: selectedContact.contactId,
      opportunityId: selectedOpportunity.opportunityId,
      observationIds: [selectedObservation.clauseId],
      capabilityIds: [selectedCapability.clauseId],
      referenceIds: selectedReference ? [selectedReference.clauseId] : [],
      ctaIds: [selectedCta.clauseId],
      channel,
      purpose: "first_message" as const,
    } satisfies DraftSourceRequest : null;
  const compositionKey = useMemo(() => request ? JSON.stringify(request) : "",
    [request]);
  const interactionBlocked = blocked || submitting;
  const canSubmit = Boolean(eligible && request && !interactionBlocked &&
    compositionKey !== submittedKey);

  useEffect(() => {
    setNotice("");
    setError("");
    // Facts belong to the choices they were read for, so a late answer for other choices is dropped.
    factsRead.current += 1;
    setFacts(null);
    setRefusal("");
    setChecking(false);
  }, [compositionKey]);

  const checkFacts = async (chosen: DraftSourceRequest) => {
    const read = ++factsRead.current;
    setChecking(true);
    setFacts(null);
    setRefusal("");
    try {
      const {bundle} = await onCheckFacts(chosen);
      if (mounted.current && read === factsRead.current) setFacts(bundle);
    } catch (failure) {
      if (mounted.current && read === factsRead.current) {
        setRefusal(errorText(failure, "The facts could not be read. Try again."));
      }
    } finally {
      if (mounted.current && read === factsRead.current) setChecking(false);
    }
  };

  const submit = async () => {
    if (!canSubmit || !request || submission.current) return;
    const frozen = structuredClone(request);
    const frozenKey = compositionKey;
    const currentEpoch = epoch.current;
    submission.current = true;
    setSubmitting(true);
    setNotice("");
    setError("");
    try {
      const result = await onGenerate(frozen);
      if (!mounted.current || currentEpoch !== epoch.current) return;
      if (result === null) {
        setError("We couldn't confirm that the draft was started. Try again above.");
        return;
      }
      setSubmittedKey(frozenKey);
      setNotice("The draft is being written. Read it below before you use it.");
    } catch {
      if (!mounted.current || currentEpoch !== epoch.current) return;
      setError("We couldn't confirm that the draft was started. Try again above.");
    } finally {
      submission.current = false;
      if (mounted.current && currentEpoch === epoch.current) setSubmitting(false);
    }
  };

  const options = (kind: ApprovedClause["kind"], optional = false) => [
    {value: "", label: optional ? "No one" : "Choose a sentence"},
    ...ofKind(kind).map((row) => ({value: row.clauseId, label: row.text})),
  ];

  const mode = interactionBlocked ? "inactive" : "editable";
  return <>
    <CatchText tone="secondary" as="p" variant="body-small">Choose a person and the approved sentences. We put them together as a draft. Nothing is sent, and someone approves the draft first.</CatchText>
    {eligible === false ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">You can't write to this host yet. It must be marked as a good fit and not on hold, and scoring must not be paused.</CatchText> : null}
    <CatchStack gap={12}>
      <CatchText as="h3" variant="title-row">Write the first message</CatchText>
      <CatchField recipe="select" title="Who it is for" value={contactId} onChanged={(value) => setContactId(value ?? "")} inputMode={mode}
        {...selectChoices([{value: "", label: "Choose someone"},
          ...contacts.map((row) => ({value: row.contactId, label: `${row.displayName} · ${row.relationship.role}`}))])} />
      <CatchStack gap={8} direction="row" wrap>
        {nextContactCursor ? <CatchButton variant="secondary" size="sm" label="Next page of people" onPressed={interactionBlocked ? null : () => onNextContacts(nextContactCursor)} /> : null}
        {hasPreviousContacts ? <CatchButton variant="secondary" size="sm" label="Previous page of people" onPressed={interactionBlocked ? null : onPreviousContacts} /> : null}
      </CatchStack>
      <CatchField recipe="select" title="Deal" value={opportunityId} onChanged={(value) => setOpportunityId(value ?? "")} inputMode={mode}
        {...selectChoices([{value: "", label: "Choose a deal"},
          ...opportunities.map((row) => ({value: row.opportunityId, label: `${label(row.motion)} · ${label(row.stage)}`}))])} />
      <CatchField recipe="select" title="Something we noticed about them" value={observationId} onChanged={(value) => setObservationId(value ?? "")} inputMode={mode}
        {...selectChoices(options("observation"))} />
      <CatchField recipe="select" title={`Something ${brand.name} does`} value={capabilityId} onChanged={(value) => setCapabilityId(value ?? "")} inputMode={mode}
        {...selectChoices(options("capability"))} />
      <CatchField recipe="select" title="Another host we may name (optional)" value={referenceId} onChanged={(value) => setReferenceId(value ?? "")} inputMode={mode}
        {...selectChoices(options("reference", true))} />
      <CatchField recipe="select" title="A question or next step" value={ctaId} onChanged={(value) => setCtaId(value ?? "")} inputMode={mode}
        {...selectChoices(options("cta"))} />
      <CatchField recipe="select" title="Sent as" value={channel} onChanged={(value) => setChannel((value ?? "") as typeof channel)} inputMode={mode}
        {...selectChoices([{value: "email", label: "An email"}, {value: "message", label: "A message"}])} />
      <CatchText as="h3" variant="title-row">What goes in</CatchText>
      <CatchMetaRow columns={2} entries={[
        {label: "For", value: selectedContact?.displayName ?? "Not chosen yet"}, {label: "Deal", value: selectedOpportunity ? `${label(selectedOpportunity.motion)} · ${label(selectedOpportunity.stage)}` : "Not chosen yet"},
        {label: "Sentences", value: request ? `${request.observationIds.length + request.capabilityIds.length + request.referenceIds.length + request.ctaIds.length} approved` : "Choose the ones above first", wide: true},
        
      ]} />
      {facts ? <CatchStack gap={8}>
        <CatchText as="h3" variant="title-row">What the draft will be written from</CatchText>
        <CatchMetaRow columns={2} entries={[
          {label: "Host", value: facts.organizer.name},
          {label: "Their role", value: facts.contact.role},
          ...([["About them", facts.observations], [`What ${brand.name} does`, facts.capabilities],
            ["Another host", facts.references], ["Question or next step", facts.ctas]] as const)
            .flatMap(([title, rows]) => rows.map((row) => ({label: "validUntil" in row ?
              `${title} · good until ${shortDateLabel(row.validUntil)}` : title, value: row.text, wide: true}))),
        ]} />
      </CatchStack> : null}
      {refusal ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">{`This can't be drafted yet: ${refusal}`}</CatchText> : null}
      <CatchButton variant="secondary" label="Check the facts first" status={checking ? "loading" : "idle"}
        onPressed={request && !interactionBlocked ? () => void checkFacts(request) : null} />
      <CatchButton label={submitting ? "Writing the draft" : "Write the draft"} onPressed={canSubmit ? () => void submit() : null} />
    </CatchStack>
    {notice ? <CatchText tone="secondary" as="p" variant="body-small" role="status">{notice}</CatchText> : null}
    {error ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">{error}</CatchText> : null}
  </>;
}
