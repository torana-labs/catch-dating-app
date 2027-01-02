import {monthDayYear, readerTimeZone} from "@catch/web-data/dates";
import {brand} from "@catch/brand";
import {CatchButton, CatchCheckboxInput, CatchEmptyState, CatchField, CatchSkeleton, CatchStack, CatchIndexRow, CatchMetaRow, CatchSection, CatchText} from "@catch/web-ui";
import {useEffect, useLayoutEffect, useRef, useState} from "react";
import {dataMode} from "../../../shared/api/dataMode";
import {selectChoices} from "../model/salesLabels";
import type {ApprovedClause, IntelligenceApi,
  IntelligenceFactor, IntelligencePolicy,
  EvidenceClaim} from "../model/salesIntelligenceTypes";
import {useSalesIntelligenceController} from
  "../controllers/useSalesIntelligenceController";
import {salesLinkOpensText, salesLinkText} from "../model/salesLinkText";
import {salesOutreachCompositionReview} from
  "./SalesOutreachCompositionReview";

type Controller = ReturnType<typeof useSalesIntelligenceController>;
const small = {variant: "secondary", size: "sm"} as const;
function label(value: string): string {
  return value.replaceAll("_", " ").replace(/\b\w/gu,
    (letter) => letter.toUpperCase());
}
function date(value: string): string {
  const parsed = new Date(value);
  return Number.isNaN(parsed.getTime()) ? "Date unavailable" :
    monthDayYear(parsed, readerTimeZone);
}
function QueryProblem({message, retry}: {message: string; retry: () => void}) {
  return <CatchEmptyState title={message} actions={<CatchButton variant="secondary" label="Try again" onPressed={retry} />} />;
}

const claimOptions: Array<{value: EvidenceClaim; label: string}> = [
  {value: "identity", label: "Identity"},
  {value: "recurrence", label: "Repeat activity"},
  {value: "operation", label: "Current operations"},
  {value: "stack", label: "Current tools"},
  {value: "other", label: "Other reviewed evidence"},
];
type PolicyForm = {status: IntelligencePolicy["status"];
  high: string; medium: string; factors: Array<{
    name: string; weight: string; maxAgeDays: string;
    claimKeys: EvidenceClaim[]}>};
function blankPolicyForm(): PolicyForm {
  return {status: "paused", high: "", medium: "",
    factors: Array.from({length: 7}, () => ({name: "", weight: "",
      maxAgeDays: "", claimKeys: []}))};
}
function formFromPolicy(policy: IntelligencePolicy): PolicyForm {
  return {status: policy.status, high: String(policy.priorityBands.high),
    medium: String(policy.priorityBands.medium), factors: policy.factors.map(
      (factor) => ({name: label(factor.id), weight: String(factor.weight),
        maxAgeDays: String(factor.maxAgeDays), claimKeys: [...factor.claimKeys]}))};
}
function factorId(name: string): string {
  return name.normalize("NFKD").replace(/[^A-Za-z0-9]+/gu, "_")
    .replace(/^_+|_+$/gu, "").toLowerCase().slice(0, 96);
}
function resolvedFactorId(name: string, originalId?: string): string {
  return originalId && name === label(originalId) ? originalId : factorId(name);
}
function policyFromForm(form: PolicyForm, existing: IntelligencePolicy | null,
  newPolicyId: string, expectedRevision: number): Omit<IntelligencePolicy,
    "revision"> | null {
  const factors = form.factors.map((row, index) => ({id: resolvedFactorId(
    row.name, existing?.factors[index]?.id),
    weight: Number(row.weight), maxAgeDays: Number(row.maxAgeDays),
    claimKeys: [...row.claimKeys]}));
  const high = Number(form.high); const medium = Number(form.medium);
  if (factors.length !== 7 ||
      new Set(factors.map((row) => row.id)).size !== 7 ||
      factors.some((row) => !row.id || !Number.isInteger(row.weight) ||
        row.weight < 1 || row.weight > 100 ||
        !Number.isInteger(row.maxAgeDays) || row.maxAgeDays < 1 ||
        row.maxAgeDays > 365 || row.claimKeys.length < 1) ||
      factors.reduce((sum, row) => sum + row.weight, 0) !== 100 ||
      !Number.isFinite(high) || !Number.isFinite(medium) ||
      high > 100 || high <= medium || medium < 0 ||
      !form.high.trim() || !form.medium.trim()) return null;
  return {policyId: existing?.policyId ?? newPolicyId,
    version: `revision_${expectedRevision + 1}`, status: form.status,
    factors, priorityBands: {high, medium},
    promptVersion: existing?.promptVersion ?? "zero_model_v1",
    playbookVersion: existing?.playbookVersion ?? "reviewed_v1"};
}

/** Mount in a host detail tab; all authority remains in the callable services. */
export function SalesIntelligenceWorkspace({organizerId, organizerName,
  currentUserUid, isAdminOwner, api}: {organizerId: string;
    organizerName: string; currentUserUid: string; isAdminOwner: boolean;
    api?: IntelligenceApi}) {
  if (!api && dataMode() === "sample") return <CatchEmptyState title="Fit and private outreach" message="Fit and drafts require live Admin records. Sample hosts can't be scored." />;
  return <IntelligenceBody key={`${currentUserUid}:${organizerId}`}
    organizerId={organizerId} organizerName={organizerName}
    currentUserUid={currentUserUid} isAdminOwner={isAdminOwner} api={api} />;
}

function IntelligenceBody({organizerId, organizerName, currentUserUid,
  isAdminOwner, api}: {organizerId: string; organizerName: string;
    currentUserUid: string; isAdminOwner: boolean; api?: IntelligenceApi}) {
  const c = useSalesIntelligenceController({actorUid: currentUserUid,
    organizerId, api});
  return <CatchStack gap={28}>
    <CatchSection title="Fit and private outreach" dividers="none">
      <CatchStack gap={12}>
        <CatchText tone="secondary" as="p" variant="body-small">Evidence, reviewed wording and current contact restrictions decide what
          can be drafted for {organizerName}. Nothing here sends a message.</CatchText>
        {c.error ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">{c.error}</CatchText> : null}
        {c.notice ? <CatchText tone="secondary" as="p" variant="body-small" role="status">{c.notice}</CatchText> : null}
        {c.pending ? <CatchButton variant="secondary" label="Retry unchanged request" onPressed={c.busy ? null : () => void c.retry()} /> : null}
        <CatchButton variant="secondary" label="Refresh current source" onPressed={c.busy || c.pending ? null : () => void c.refresh()} />
      </CatchStack>
    </CatchSection>
    {isAdminOwner ? <PolicyPanel c={c} /> : null}
    <FitPanel c={c} organizerId={organizerId} />
    <WordingPanel c={c} isAdminOwner={isAdminOwner} />
    <DraftPanel c={c} organizerId={organizerId} />
  </CatchStack>;
}

function PolicyPanel({c}: {c: Controller}) {
  const [editing, setEditing] = useState(false);
  const [form, setForm] = useState<PolicyForm>(blankPolicyForm);
  const [formRevision, setFormRevision] = useState(0);
  const [dirty, setDirty] = useState(false);
  const [newPolicyId] = useState(() =>
    `policy_${crypto.randomUUID().replaceAll("-", "")}`);
  const existing = c.catalog.data?.policy ?? null;
  useEffect(() => {
    if (!existing || dirty || (c.confirmedPolicy &&
        existing.revision < c.confirmedPolicy.revision)) return;
    setForm(formFromPolicy(existing)); setFormRevision(existing.revision);
  }, [existing, dirty, c.confirmedPolicy]);
  useEffect(() => {
    if (!c.confirmedPolicy) return;
    setFormRevision(c.confirmedPolicy.revision);
    setDirty(false); setEditing(false);
  }, [c.confirmedPolicy]);
  const changeFactor = (index: number,
    patch: Partial<PolicyForm["factors"][number]>) => {
    setForm((prior) => ({...prior, factors: prior.factors.map((row, at) =>
      at === index ? {...row, ...patch} : row)}));
    setDirty(true);
  };
  const update = (patch: Partial<PolicyForm>) => {
    setForm((prior) => ({...prior, ...patch})); setDirty(true);
  };
  const candidate = policyFromForm(form, existing, newPolicyId, formRevision);
  const stale = Boolean(existing && existing.revision > formRevision);
  const save = async () => {
    if (!candidate || stale || c.busy || c.pending) return;
    await c.savePolicy(candidate, formRevision);
  };
  const locked = c.busy || Boolean(c.pending);
  const mode = locked ? "inactive" : "editable";
  return <CatchSection title="Private fit policy" dividers="none">
    <CatchStack gap={12}>
      <CatchText tone="secondary" as="p" variant="body-small">An Admin owner sets the seven reviewed factors, evidence kinds and
        thresholds. No weights or host strategy are supplied by this page.</CatchText>
      {existing ? <CatchMetaRow entries={[{label: "Current policy", value: `${label(existing.status)} · revision ${existing.revision}`}]} /> :
        <CatchText tone="secondary" as="p" variant="body-small">{c.catalog.isSuccess ? "No private fit policy has been saved yet." :
          c.catalog.isError ? "The private fit policy could not be loaded." : "Loading the private fit policy…"}</CatchText>}
      {stale ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">This policy changed since it was opened.
        Refresh and compare before saving.</CatchText> : null}
      {!editing && c.catalog.data ? <CatchButton variant="secondary" label={existing ? "Review policy settings" : "Set up private fit policy"} onPressed={locked ? null : () => setEditing(true)} /> : null}
      {editing ? <>
        <CatchText as="h3" variant="title-row">Seven factors</CatchText>
        {form.factors.map((row, index) => <CatchSection key={index} title={`Factor ${index + 1}`} dividers="none">
          <CatchStack gap={12}>
            <CatchField recipe="input" title={`Factor ${index + 1} name`} value={row.name} onChanged={(name) => changeFactor(index, {name})} inputMode={mode} />
            <CatchField recipe="input" title={`Factor ${index + 1} weight out of 100`} min="1" max="100" value={row.weight}
              onChanged={(weight) => changeFactor(index, {weight})} inputMode={mode} keyboardType="number" />
            <CatchField recipe="input" title={`Factor ${index + 1} evidence age limit in days`} min="1" max="365" value={row.maxAgeDays}
              onChanged={(maxAgeDays) => changeFactor(index, {maxAgeDays})} inputMode={mode} keyboardType="number" />
            <CatchText tone="secondary" as="p" variant="body-small">Evidence kinds for factor {index + 1}</CatchText>
            {claimOptions.map((option) => <CatchCheckboxInput key={`${index}-${option.value}`} value={row.claimKeys.includes(option.value)}
              label={`${option.label} · factor ${index + 1}`}
              onChanged={locked ? null : (checked) => changeFactor(index, {claimKeys: checked ?
                [...row.claimKeys, option.value] : row.claimKeys.filter((key) => key !== option.value)})} />)}
          </CatchStack>
        </CatchSection>)}
        <CatchText tone="secondary" as="p" variant="body-small">Weights must total 100. Current total: {form.factors.reduce((sum,
          row) => sum + (Number(row.weight) || 0), 0)}.</CatchText>
        <CatchField recipe="input" title="High priority begins at" min="0" max="100" value={form.high} onChanged={(high) => update({high})} inputMode={mode} keyboardType="number" />
        <CatchField recipe="input" title="Medium priority begins at" min="0" max="100" value={form.medium} onChanged={(medium) => update({medium})} inputMode={mode} keyboardType="number" />
        <CatchField recipe="select" title="Policy availability" value={form.status} inputMode={mode}
          onChanged={(status) => update({status: (status ?? "") as PolicyForm["status"]})}
          {...selectChoices([{value: "paused", label: "Paused · no scoring or drafting"}, {value: "active", label: "Active after owner review"}])} />
        {existing && form.factors.some((row, index) => resolvedFactorId(row.name, existing.factors[index]?.id) !== existing.factors[index]?.id) ?
          <CatchText tone="secondary" as="p" variant="body-small" role="alert">Changing a factor name creates a new factor. Its previous ratings will not carry over.</CatchText> : null}
        {!candidate ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">Enter seven distinct factor names,
          evidence kinds, freshness limits and weights totaling 100. High
          priority must be above medium priority.</CatchText> : null}
        <CatchStack gap={8} direction="row" wrap>
          <CatchButton label="Save reviewed policy" onPressed={!candidate || stale || locked || (Boolean(existing) && !dirty) ? null : () => void save()} />
          <CatchButton variant="secondary" label="Cancel changes" onPressed={locked ? null : () => {
            setEditing(false); setDirty(false);
            if (existing) {setForm(formFromPolicy(existing)); setFormRevision(existing.revision);} else setForm(blankPolicyForm());
          }} />
        </CatchStack>
      </> : null}
    </CatchStack>
  </CatchSection>;
}

function FitPanel({c, organizerId}: {c: Controller; organizerId: string}) {
  const [factorId, setFactorId] = useState("");
  const [reviewedRevision, setReviewedRevision] = useState(0);
  const [reviewedPolicyRevision, setReviewedPolicyRevision] = useState(0);
  const [state, setState] = useState<"known" | "unknown" | "disputed">("unknown");
  const [rating, setRating] = useState("3");
  const [evidenceId, setEvidenceId] = useState("");
  const [reason, setReason] = useState("");
  const policy = c.catalog.data?.policy;
  const factor = policy?.factors.find((item) => item.id === factorId);
  const assessment = c.catalog.data?.assessments.find((item) =>
    item.factorId === factorId);
  const stale = Boolean(factorId && ((assessment?.revision ?? 0) !==
    reviewedRevision || (policy?.revision ?? 0) !== reviewedPolicyRevision));
  const evidenceRows = c.evidence.data?.rows ?? [];
  const relevant = factor ? evidenceRows.filter((row) =>
    row.organizerId === organizerId && !row.contactId &&
    factor.claimKeys.includes(row.claimKey) &&
    (!row.validThrough || Date.parse(row.validThrough) > Date.now())) : [];
  const score = c.score.data?.snapshot;
  const selectFactor = (next: string) => {
    setFactorId(next); setEvidenceId(""); setReason("");
    const found = c.catalog.data?.assessments.find((item) => item.factorId === next);
    setReviewedRevision(found?.revision ?? 0);
    setReviewedPolicyRevision(policy?.revision ?? 0);
    setState(found?.state ?? "unknown"); setRating(String(found?.value ?? 3));
    setReason(found?.reason ?? "");
    setEvidenceId(found?.evidenceIds[0] ?? "");
  };
  const save = async () => {
    if (!factor || stale || c.busy || c.pending) return;
    if (state === "known" && (!evidenceId || !Number.isInteger(Number(rating)))) return;
    if (state !== "known" && !reason.trim()) return;
    await c.assess({factorId: factor.id, expectedRevision: reviewedRevision,
      state, value: state === "known" ? Number(rating) : null,
      evidenceIds: state === "known" ? [evidenceId] : [],
      reason: state === "known" ? null : reason.trim()});
  };
  return <CatchSection title="Evidence-backed fit" dividers="none">
    <CatchStack gap={12}>
      {c.catalog.isPending || c.score.isPending ? <CatchText tone="secondary" as="p" variant="body-small">Checking current fit…</CatchText> : null}
      {c.catalog.isError ? <QueryProblem message="Current fit policy could not load." retry={() => void c.catalog.refetch()} /> : null}
      {c.score.isError ? <QueryProblem message="Current fit could not be evaluated." retry={() => void c.score.refetch()} /> : null}
      {!policy && !c.catalog.isPending && !c.catalog.isError ?
        <CatchEmptyState title="An Admin owner must add a reviewed private fit policy before this host can be scored." /> : null}
      {policy ? <>
        <CatchMetaRow columns={2} entries={[
          {label: "Policy", value: `${policy.version} · ${label(policy.status)}`},
          {label: "Current fit", value: !score ? c.score.isError ? "Could not be checked" : "Checking…" : score.score === null || score.score === undefined ? "Unknown · more reviewed evidence needed" :
            `${score.score.toFixed(1)} / 100 · ${label(score.priority)} priority`},
          ...policy.factors.map((item: IntelligenceFactor) => {
            const current = c.catalog.data?.assessments.find((row) => row.factorId === item.id);
            return {label: label(item.id), value: current?.state === "known" ? `${current.value} of 5 · reviewed` :
              current?.state === "disputed" ? "Disputed · review needed" : "Unknown · evidence needed"};
          }),
        ]} />
        {score?.status === "review_required" ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">A factor needs
          review before a priority can be assigned.</CatchText> : null}
        <CatchText as="h3" variant="title-row">Review one fit factor</CatchText>
        {stale ? <CatchStack gap={8}>
          <CatchText as="p" variant="body-small" role="alert">This factor or policy changed during your review.
            Your edits are retained. Compare the current review before saving.</CatchText>
          <CatchButton variant="secondary" label="Use current factor review" onPressed={() => selectFactor(factorId)} />
        </CatchStack> : null}
        <CatchField recipe="select" title="Factor" value={factorId} onChanged={(value) => selectFactor(value ?? "")}
          {...selectChoices([{value: "", label: "Choose factor"}, ...policy.factors.map((item) => ({value: item.id, label: label(item.id)}))])} />
        {factor ? <>
          <CatchField recipe="select" title="What is known?" value={state} onChanged={(value) => setState((value ?? "") as typeof state)}
            {...selectChoices([{value: "unknown", label: "Not known yet"}, {value: "known", label: "Supported by evidence"}, {value: "disputed", label: "Conflicting evidence"}])} />
          {state === "known" ? <>
            <CatchField recipe="select" title="Rating" value={rating} onChanged={(value) => setRating(value ?? "")}
              {...selectChoices([0, 1, 2, 3, 4, 5].map((value) => ({value: String(value), label: `${value} of 5`})))} />
            <CatchField recipe="select" title="Reviewed host evidence on this page" value={evidenceId} onChanged={(value) => setEvidenceId(value ?? "")}
              {...selectChoices([{value: "", label: "Choose evidence"}, ...relevant.map((row) => ({value: row.evidenceId, label: `${label(row.claimKey)} · ${row.sourceRef}`}))])} />
          </> : <CatchField recipe="input" title="Why is this unknown or disputed?" maxLines={2} value={reason} onChanged={setReason} />}
          <CatchButton label="Record review" onPressed={c.busy || c.pending || stale || (state === "known" ? !evidenceId : !reason.trim()) ? null : () => void save()} />
        </> : null}
      </> : null}
      <CatchStack gap={8} direction="row" wrap>
        {c.evidence.data?.nextCursor ? <CatchButton {...small} label="More evidence" onPressed={() => c.nextEvidencePage(c.evidence.data!.nextCursor!)} /> : null}
        {c.evidenceHistory.length ? <CatchButton {...small} label="Previous evidence" onPressed={c.previousEvidencePage} /> : null}
      </CatchStack>
      {c.evidence.isError ? <QueryProblem message="Evidence could not load." retry={() => void c.evidence.refetch()} /> : null}
    </CatchStack>
  </CatchSection>;
}

function WordingPanel({c, isAdminOwner}: {c: Controller; isAdminOwner: boolean}) {
  const [kind, setKind] = useState<ApprovedClause["kind"]>("observation");
  const [wording, setWording] = useState("");
  const [evidenceId, setEvidenceId] = useState("");
  const [expires, setExpires] = useState("");
  const [citationSelections, setCitationSelections] = useState<Record<string, string[]>>({});
  const catalog = c.catalog.data;
  const save = async () => {
    const expiry = new Date(expires);
    if (!wording.trim() || Number.isNaN(expiry.getTime()) ||
        expiry.getTime() <= Date.now() || (kind !== "cta" && !evidenceId)) return;
    const result = await c.saveClause({kind, text: wording.trim(),
      evidenceIds: evidenceId ? [evidenceId] : [],
      validUntil: expiry.toISOString()});
    if (result) {setWording(""); setEvidenceId(""); setExpires("");}
  };
  const locked = c.busy || Boolean(c.pending);
  return <CatchSection title="Reviewed wording" dividers="none">
    <CatchStack gap={12}>
      <CatchText tone="secondary" as="p" variant="body-small">Only approved, current sentences can appear in a draft. A reference
        needs explicit private-mention permission.</CatchText>
      {catalog?.clauses.length ? catalog.clauses.map((row) => {
        const selectionKey = `${row.clauseId}:${row.revision}`;
        const selected = citationSelections[selectionKey] ?? [];
        return <CatchStack key={row.clauseId} gap={8}>
          <CatchIndexRow title={`${label(row.kind)} · ${row.text}`} titleVariant="body-small" subtitle={`${label(row.state)} · valid until ${date(row.validUntil)}`}
            {...(isAdminOwner && row.state === "draft" ? {trailing: <CatchButton {...small} label="Approve wording" onPressed={locked ? null : () => void
              c.reviewClause(row.clauseId, row.revision, "approve",
                (row.partnerCitationOptions ?? []).filter((citation) => selected.includes(citation.sourceHash))
                  .map((citation) => ({evidenceId: citation.evidenceId, sourceHash: citation.sourceHash})))} />} : {})}
            {...(isAdminOwner && row.state === "approved" ? {trailing: <CatchButton {...small} label="Withdraw wording" onPressed={locked ? null : () => void
              c.reviewClause(row.clauseId, row.revision, "withdraw")} />} : {})} />
          {isAdminOwner && row.state === "draft" ? (row.partnerCitationOptions ?? []).map((citation) =>
            <CatchCheckboxInput key={`${citation.evidenceId}:${citation.sourceHash}`}
              label={`Share this exact public citation with assigned partners: ${citation.sourceRef}. Excerpt: ${citation.excerpt ?? "No excerpt"}`}
              value={selected.includes(citation.sourceHash)}
              onChanged={locked ? null : (checked) => setCitationSelections((current) => ({...current,
                [selectionKey]: checked ? [...(current[selectionKey] ?? []), citation.sourceHash] :
                  (current[selectionKey] ?? []).filter((value) => value !== citation.sourceHash)}))} />) : null}
        </CatchStack>;
      }) : <CatchEmptyState title={c.catalog.isSuccess ? "No reviewed wording is available for this host." :
        c.catalog.isError ? "Reviewed wording could not be loaded." : "Loading reviewed wording…"} />}
      {isAdminOwner ? <>
        <CatchText as="h3" variant="title-row">Prepare an exact sentence for review</CatchText>
        <CatchField recipe="select" title="Sentence purpose" value={kind} onChanged={(value) => setKind((value ?? "") as typeof kind)}
          {...selectChoices([{value: "observation", label: "Host observation"}, {value: "capability", label: `${brand.name} capability`},
            {value: "reference", label: "Private reference"}, {value: "cta", label: "Question or next step"}])} />
        <CatchField recipe="input" title="Exact wording" maxLines={3} value={wording} onChanged={setWording} />
        <CatchField recipe="select" title="Reviewed evidence on this page" value={evidenceId} onChanged={(value) => setEvidenceId(value ?? "")}
          {...selectChoices([{value: "", label: kind === "cta" ? "No evidence needed" : "Choose evidence"},
            ...(c.evidence.data?.rows ?? []).map((row) => ({value: row.evidenceId, label: `${label(row.claimKey)} · ${row.sourceRef}`}))])} />
        {c.evidence.data ? null : <CatchText tone="secondary" as="p" variant="body-small" role={c.evidence.isError ? "alert" : "status"}>
          {c.evidence.isError ? "Reviewed evidence could not be loaded." : "Loading reviewed evidence…"}</CatchText>}
        {c.evidence.isError && !c.evidence.data ? <CatchButton variant="secondary" label="Try again" onPressed={() => void c.evidence.refetch()} /> : null}
        <CatchField recipe="input" title="Valid until" value={expires} onChanged={setExpires} keyboardType="datetime" />
        <CatchButton variant="secondary" label="Save sentence for approval" onPressed={locked || !wording.trim() || !expires || (kind !== "cta" && !evidenceId) ? null : () => void save()} />
      </> : null}
    </CatchStack>
  </CatchSection>;
}

function DraftPanel({c, organizerId}: {c: Controller; organizerId: string}) {
  const copyEpoch = useRef(0);
  useLayoutEffect(() => {
    copyEpoch.current += 1;
    return () => {copyEpoch.current += 1;};
  }, []);
  const [copyStatus, setCopyStatus] = useState("");
  const account = c.account.data?.account;
  const now = c.catalog.data?.evaluatedAt ?? new Date().toISOString();
  // Null until both answers are in: nothing is wrong with the host yet.
  const eligible = !c.account.data || !c.catalog.data ? null : account?.researchStatus === "qualified" &&
    account.suppressionStatus !== "held" &&
    account.suppressionStatus !== "suppressed" &&
    // A fit policy is optional; one that isn't active still stops drafting.
    (!c.catalog.data.policy || c.catalog.data.policy.status === "active");
  const selected = c.draft.data;
  const sent = c.drafts.data?.rows.find((row) => row.draftId === selected?.draftId);
  const link = sent?.linkOpens ? salesLinkOpensText(sent.linkOpens) : salesLinkText(sent?.link, sent?.linkNotice);
  useEffect(() => {
    setCopyStatus("");
  }, [selected?.draftId, selected?.draft.contentHash]);
  const copy = async () => {
    const epoch = copyEpoch.current;
    if (!selected || selected.status !== "approved") return;
    const receipt = await c.copy(selected.draftId, selected.draft.contentHash);
    if (!receipt || copyEpoch.current !== epoch) return;
    try {
      await navigator.clipboard.writeText(
        [receipt.subject, receipt.text].filter(Boolean).join("\n\n"));
      setCopyStatus("Reviewed text copied. Sending, if appropriate, is a separate manual action.");
    } catch {
      setCopyStatus("Copy was reviewed, but the browser clipboard failed. Select the text below manually.");
    }
  };
  const locked = c.busy || Boolean(c.pending);
  return <CatchSection title="Draft for manual review" dividers="none">
    <CatchStack gap={12}>
      {c.account.isError ? <QueryProblem message="Host details could not load." retry={() => void c.account.refetch()} /> : null}
      {c.contacts.isError ? <QueryProblem message="Contacts could not load." retry={() => void c.contacts.refetch()} /> : null}
      {c.catalog.isError && !c.catalog.data ? <QueryProblem message="Approved wording could not be loaded." retry={() => void c.catalog.refetch()} /> : null}
      {salesOutreachCompositionReview({organizerId, evaluatedAt: now,
        eligible, blocked: locked,
        contacts: c.contacts.data?.rows ?? [],
        opportunities: c.account.data?.opportunities ?? [],
        clauses: c.catalog.data?.clauses ?? [],
        nextContactCursor: c.contacts.data?.nextCursor ?? null,
        hasPreviousContacts: c.contactHistory.length > 0,
        onNextContacts: c.nextContactPage,
        onPreviousContacts: c.previousContactPage,
        onCheckFacts: c.draftFacts, onGenerate: c.generate})}
      {c.jobRequestId ? <CatchStack gap={8}>
        <CatchText as="p" variant="body-small" role="status">Preparation status: {
          c.job.data?.status === "completed" ? "Ready for review" :
            c.job.data?.status === "running" ? "Still preparing" :
              c.job.isError ? "Could not confirm status" : "Checking"}</CatchText>
        <CatchButton variant="secondary" label="Check again" onPressed={() => void c.job.refetch()} />
      </CatchStack> : null}
      <CatchText as="h3" variant="title-row">Saved drafts</CatchText>
      {c.drafts.isError ? <QueryProblem message="Saved drafts could not load." retry={() => void c.drafts.refetch()} /> : null}
      {c.drafts.data?.rows.length ? c.drafts.data.rows.map((row) => <CatchIndexRow key={row.draftId} title={row.subject ?? "Message draft"} titleVariant="body-small"
        subtitle={`${label(row.status)} · ${date(row.createdAt)}`}
        meta={row.linkOpens ? `Tracked link: ${salesLinkOpensText(row.linkOpens)}` : row.link === null ? "No tracked link" : undefined}
        trailing={<CatchButton {...small} label="Open draft" onPressed={locked ? null : () => {
          c.setSelectedDraftId(row.draftId); setCopyStatus("");
        }} />} />) : c.drafts.isError ? null : c.drafts.isPending ? <CatchSkeleton count={2} label="Loading saved drafts" shape="rows" /> :
        <CatchEmptyState title="No drafts have been prepared for this host." />}
      {c.draft.isError ? <QueryProblem message="This draft could not be loaded. It may no longer be current." retry={() => void c.draft.refetch()} /> : null}
      {selected ? <>
        <CatchText as="h3" variant="title-row">Review exact draft</CatchText>
        {selected.draft.subject ? <CatchMetaRow entries={[{label: "Subject", value: selected.draft.subject}]} /> : null}
        <CatchField recipe="input" title="Message as it goes out" maxLines={8} value={selected.sendText} onChanged={() => undefined} inputMode="readOnly" />
        <CatchMetaRow columns={2} entries={[
          {label: "Source", value: "Reviewed evidence and approved wording"},
          {label: "Model use", value: "None · deterministic wording"},
          {label: "Status", value: label(selected.status)},
          ...(link ? [{label: "Tracked link", value: link, wide: true}] : []),
        ]} />
        {selected.status === "pending_review" ? <>
          <CatchText tone="secondary" as="p" variant="body-small">Approve, edit or send it back in Messages, where you can see who gets it.</CatchText>
          <CatchButton variant="secondary" label="Open it in Messages" href={`/sales/messages/${encodeURIComponent(selected.draftId)}`} />
        </> : selected.status === "rejected" ? <CatchText tone="secondary" as="p" variant="body-small">
          Sent back: {selected.reviewReason ?? "no reason recorded"}</CatchText> :
          <CatchButton variant="secondary" label="Copy approved text" onPressed={locked ? null : () => void copy()} />}
        {copyStatus ? <CatchText tone="secondary" as="p" variant="body-small" role="status">{copyStatus}</CatchText> : null}
      </> : null}
    </CatchStack>
  </CatchSection>;
}
