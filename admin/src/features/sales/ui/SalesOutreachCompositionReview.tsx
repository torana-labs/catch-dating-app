import {brand} from "@catch/brand";
import {CatchButton, CatchField, CatchGap, CatchMetaRow, CatchLegacyText} from "@catch/web-ui";
import {useEffect, useLayoutEffect, useMemo, useRef, useState} from "react";
import type {ReactNode} from "react";
import {selectChoices} from "../controllers/salesLabels";
import type {ApprovedClause, DraftSourceRequest} from
  "../api/salesIntelligenceTypes";
import type {SalesContact, SalesOpportunity} from "../api/salesTypes";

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
  onPreviousContacts, onGenerate}: SalesOutreachCompositionReviewProps) {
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
  }, [compositionKey]);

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
        setError("This composition plan was not confirmed. Retry the unchanged request above.");
        return;
      }
      setSubmittedKey(frozenKey);
      setNotice("Composition plan submitted. This is not the final draft; review the exact server draft below.");
    } catch {
      if (!mounted.current || currentEpoch !== epoch.current) return;
      setError("This composition plan was not confirmed. Retry the unchanged request above.");
    } finally {
      submission.current = false;
      if (mounted.current && currentEpoch === epoch.current) setSubmitting(false);
    }
  };

  const options = (kind: ApprovedClause["kind"], optional = false) => [
    {value: "", label: optional ? "No reference" : "Choose approved wording"},
    ...ofKind(kind).map((row) => ({value: row.clauseId, label: row.text})),
  ];

  const mode = interactionBlocked ? "inactive" : "editable";
  return <>
    <CatchLegacyText as="p" variant="supporting">This editable composition plan chooses current approved wording. It is
      not the final draft, cannot send a message, and does not grant contact
      authority. The deterministic server draft still needs separate exact-content review.</CatchLegacyText>
    {eligible === false ? <CatchLegacyText as="p" variant="supporting" role="alert">This host needs a qualified
      Sales record and clear contact restrictions before drafting. A saved fit policy must also be active.</CatchLegacyText> : null}
    <CatchGap size="related">
      <CatchLegacyText as="h3" variant="sectionTitle">Review a first-message composition plan</CatchLegacyText>
      <CatchField recipe="select" title="Reviewed contact" value={contactId} onChanged={(value) => setContactId(value ?? "")} inputMode={mode}
        {...selectChoices([{value: "", label: "Choose contact"},
          ...contacts.map((row) => ({value: row.contactId, label: `${row.displayName} · ${row.relationship.role}`}))])} />
      <CatchGap size="inline" direction="horizontal" wrap>
        {nextContactCursor ? <CatchButton variant="secondary" size="sm" label="More contacts" onPressed={interactionBlocked ? null : () => onNextContacts(nextContactCursor)} /> : null}
        {hasPreviousContacts ? <CatchButton variant="secondary" size="sm" label="Previous contacts" onPressed={interactionBlocked ? null : onPreviousContacts} /> : null}
      </CatchGap>
      <CatchField recipe="select" title="Opportunity ready for contact" value={opportunityId} onChanged={(value) => setOpportunityId(value ?? "")} inputMode={mode}
        {...selectChoices([{value: "", label: "Choose opportunity"},
          ...opportunities.map((row) => ({value: row.opportunityId, label: `${label(row.motion)} · ${label(row.stage)}`}))])} />
      <CatchField recipe="select" title="Host observation" value={observationId} onChanged={(value) => setObservationId(value ?? "")} inputMode={mode}
        {...selectChoices(options("observation"))} />
      <CatchField recipe="select" title={`${brand.name} capability`} value={capabilityId} onChanged={(value) => setCapabilityId(value ?? "")} inputMode={mode}
        {...selectChoices(options("capability"))} />
      <CatchField recipe="select" title="Private reference (optional)" value={referenceId} onChanged={(value) => setReferenceId(value ?? "")} inputMode={mode}
        {...selectChoices(options("reference", true))} />
      <CatchField recipe="select" title="Question or next step" value={ctaId} onChanged={(value) => setCtaId(value ?? "")} inputMode={mode}
        {...selectChoices(options("cta"))} />
      <CatchField recipe="select" title="Draft channel" value={channel} onChanged={(value) => setChannel((value ?? "") as typeof channel)} inputMode={mode}
        {...selectChoices([{value: "email", label: "Email draft"}, {value: "message", label: "Message draft"}])} />
      <CatchLegacyText as="h3" variant="sectionTitle">Composition review</CatchLegacyText>
      <CatchMetaRow columns={2} entries={[
        {label: "Contact", value: selectedContact?.displayName ?? "Not selected"},
        {label: "Opportunity", value: selectedOpportunity ? `${label(selectedOpportunity.motion)} · ${label(selectedOpportunity.stage)}` : "Not selected"},
        {label: "Approved wording", value: request ?
          `${request.observationIds.length} observation · ${request.capabilityIds.length} capability · ${request.referenceIds.length} reference · ${request.ctaIds.length} next step` :
          "Complete every required selection", wide: true},
        {label: "Output", value: "Deterministic private draft · separate exact review · manual copy only", wide: true},
      ]} />
      <CatchButton size="sm" label={submitting ? "Submitting composition plan" : "Review plan and prepare private draft"} onPressed={canSubmit ? () => void submit() : null} />
    </CatchGap>
    {notice ? <CatchLegacyText as="p" variant="supporting" role="status">{notice}</CatchLegacyText> : null}
    {error ? <CatchLegacyText as="p" variant="supporting" role="alert">{error}</CatchLegacyText> : null}
  </>;
}
