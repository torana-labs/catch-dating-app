import {brand} from "@catch/brand";
import {
  CatchBadge,
  CatchButton,
  CatchCheckboxInput,
  CatchEmptyState,
  CatchField,
  CatchSkeleton,
  CatchStack,
  CatchIndexRow,
  CatchMetaRow,
  CatchPageTabBar,
  CatchPaneLayout,
  CatchSection,
  CatchSheet,
  CatchTable,
  CatchText,
  CatchWorkspaceHeader,
  type CatchTableColumn,
} from "@catch/web-ui";
import {useState, type ReactNode} from "react";
import type {
  SalesAccountDetail,
  SalesContact,
  SalesEndpoint,
  SalesEvidence,
  SalesEvidenceProposal,
  SalesHoldStatus,
  SalesImportedRoute,
  SalesLifecycle,
  SalesOpportunity,
  SalesOrganizerSummary,
  SalesPolicySignal,
  SalesResearchStatus,
  SalesTaskKind,
} from "../model/salesTypes";
import {
  contactReviewLabels,
  decisionInfluences,
  dueLabel,
  endpointLabels,
  endpointText,
  evidenceClaimLabels,
  evidenceConfidenceLabels,
  evidenceSourceLabels,
  holdLabels,
  dealMotions,
  hostActivityTypes,
  messageLogEffect,
  replyLogEffect,
  isoFrom,
  localInput,
  movableStages,
  researchLabels,
  stageLabel,
  selectChoices,
  taskKindLabels,
  lifecycleLabels,
} from "../model/salesLabels";
import type {HostTab, SalesHostsController} from "../controllers/useSalesHostsController";
import {SalesHostCommercialWorkspace, type SalesHostCommercialModel} from "./SalesHostCommercialWorkspace";
import {SalesHostDetailsWorkspace} from "./SalesHostDetailsWorkspace";
import {SalesHostDuplicateWorkspace} from "./SalesHostDuplicateWorkspace";
import {SalesHostHistoryWorkspace} from "./SalesHostHistoryWorkspace";

export type SalesHostsModel = Pick<SalesHostsController,
  "query" | "setQuery" | "rows" | "hasNextPage" | "hasPreviousPage" | "nextPage" | "previousPage" | "tab" | "setTab" |
  "contacts" | "logActivity" | "addNextStep" | "completeNextStep" | "saveDeal" | "saveHost" | "addPerson" | "savePerson" | "canEditResearch" | "isSaving" |
  "evidence" | "evidenceSignals" | "evidenceLoading" | "evidenceFailed" | "retryEvidence" | "hasMoreEvidence" | "moreEvidence" | "addEvidence" | "suggestions" | "suggestionsFailed" |
  "retrySuggestions" | "hasMoreSuggestions" | "moreSuggestions" | "reviewSuggestion" | "setHold" | "settleDuplicate" |
  "contactsFailed" | "retryContacts" | "hasMoreContacts" | "moreContacts" | "reviewContact" | "importedRoutes" |
  "isLoading" | "isFailed" | "isSearching" | "retry" | "offset" | "hostFailed" | "retryHost" |
  "validSearch" | "researchStatus" | "setResearchStatus" | "mineOnly" | "setMineOnly" |
  "privateFields" | "privateFieldsLoading" | "privateFieldsFailed" | "retryPrivateFields" | "saveCustomValue"> &
  Partial<Pick<SalesHostsController, "contactsLoading">> & {
  /** Who "Assign to me" means. */
  uid: string | null;
  host: SalesAccountDetail | null;
  /** A deal's pilot, quote and payment; null for a sales associate, who doesn't see these. */
  commercial: SalesHostCommercialModel | null;
  isAdminOwner: boolean;
  /** The partner-offer row, with its own controller; null for a sales associate. */
  renderPartnerAccess: ((organizerId: string, organizerName: string) => ReactNode) | null;
};

interface Row {
  key: string;
  host: {title: string; subtitle?: string};
  research: {text: string; tone?: "success" | "warning"};
  lifecycle: string;
  next: string;
}

/** Where the organizer is with us. Older hosts without growth facts fall back to the claim. */
function lifecycleText(lifecycle: SalesLifecycle | null | undefined, organizer?: SalesOrganizerSummary): string {
  if (lifecycle) {
    const hidden = lifecycle.stage === "listed" && organizer?.appVisibility && organizer.appVisibility !== "discoverable";
    return hidden ? "Listed, hidden" : lifecycleLabels[lifecycle.stage];
  }
  if (!organizer) return "—";
  if (organizer.claimStatus === "claimed" || organizer.claimStatus === "verified") return "Claimed";
  if (organizer.claimStatus === "claimPending") return "Claim requested";
  return organizer.appVisibility === "discoverable" ? "Listed" : "Listed, hidden";
}

const researchFilters: SalesResearchStatus[] = ["new", "needs_research", "ready_for_review", "qualified"];

const columns: CatchTableColumn<Row>[] = [
  {key: "host", label: "Host", kind: "title"},
  {key: "research", label: "Research", width: "170px"},
  {key: "lifecycle", label: `On ${brand.name}`, width: "170px"},
  {key: "next", label: "Next step", width: "260px"},
];

const tabs: Array<{value: HostTab; label: string}> = [
  {value: "overview", label: "Overview"}, {value: "conversations", label: "Conversations"},
  {value: "deals", label: "Deals"}, {value: "notes", label: "Notes"}, {value: "history", label: "History"},
];

const nextStepKinds: SalesTaskKind[] = ["follow_up", "reply", "demo", "pilot", "research"];

function tomorrowMorning(): string {
  const at = new Date(Date.now() + 86_400_000);
  at.setHours(10, 0, 0, 0);
  return localInput(at);
}

/** In a form, why there is nothing to choose: the list failed or is still loading. Null once it is there. */
function listProblem(name: string, {failed, loading, retry}: {failed: boolean; loading: boolean; retry: () => void}) {
  if (failed) {
    return <>
      <CatchText as="p" variant="body-small" role="alert">{name} could not be loaded.</CatchText>
      <CatchButton label="Try again" variant="secondary" size="sm" onPressed={retry} />
    </>;
  }
  return loading ? <CatchText as="p" variant="body-small" role="status">{`Loading ${name.toLowerCase()}…`}</CatchText> : null;
}
const peopleProblem = (model: SalesHostsModel) =>
  listProblem("People", {failed: model.contactsFailed, loading: model.contactsLoading === true, retry: model.retryContacts});
const evidenceProblem = (model: SalesHostsModel, name = "Evidence") =>
  listProblem(name, {failed: model.evidenceFailed, loading: model.evidenceLoading, retry: model.retryEvidence});

function LogActivitySheet({model, onClose}: {model: SalesHostsModel; onClose: () => void}) {
  const [type, setType] = useState<typeof hostActivityTypes[number]["value"]>("note");
  const [channel, setChannel] = useState<"email" | "whatsapp" | "instagram_dm" | "other">("whatsapp");
  const [note, setNote] = useState("");
  const [when, setWhen] = useState(() => localInput(new Date()));
  const occurredAt = isoFrom(when);
  const manual = type === "outreach_sent_manual";
  const submit = async () => {
    if (await model.logActivity({type, note: note.trim(), ...(occurredAt ? {occurredAt} : {}), ...(manual ? {channel, attestation: "sent_elsewhere_by_actor" as const} : {})})) onClose();
  };
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title="Log activity" subtitle="Hosts"
      footer={<CatchButton label={model.isSaving ? "Saving" : "Log it"} onPressed={note.trim() && occurredAt && !model.isSaving ? () => void submit() : null} />}>
      <CatchStack gap={12}>
        <CatchField recipe="select" title="What happened" value={type} values={hostActivityTypes.map((entry) => entry.value)}
          itemLabelBuilder={(value) => hostActivityTypes.find((entry) => entry.value === value)?.label ?? value}
          helperText={type === "reply" ? replyLogEffect : manual ? messageLogEffect : undefined}
          onChanged={(value) => setType((value ?? "note") as typeof type)} />
        {manual ? <CatchField recipe="select" title="Where" value={channel} values={["whatsapp", "instagram_dm", "email", "other"]}
          itemLabelBuilder={(value) => ({whatsapp: "WhatsApp", instagram_dm: "Instagram DM", email: "Email", other: "Somewhere else"})[value] ?? value}
          helperText={`You're saying you sent this outside ${brand.name}. ${brand.name} can't confirm it arrived.`}
          onChanged={(value) => setChannel((value ?? "whatsapp") as typeof channel)} /> : null}
        <CatchField recipe="input" title="When" value={when} onChanged={setWhen} keyboardType="datetime" />
        <CatchField recipe="input" title="What should the team know?" maxLines={3} value={note} onChanged={setNote} />
      </CatchStack>
    </CatchSheet>
  );
}

function NextStepSheet({model, onClose}: {model: SalesHostsModel; onClose: () => void}) {
  const [title, setTitle] = useState("");
  const [kind, setKind] = useState<SalesTaskKind>("follow_up");
  const [due, setDue] = useState(tomorrowMorning);
  const [contactId, setContactId] = useState("");
  const dueAt = isoFrom(due);
  // Following up or arranging a demo needs someone reviewed for drafts; the server checks that again when saving.
  const outbound = kind === "follow_up" || kind === "demo";
  const reviewed = model.contacts.filter((contact) => contact.relationship.contactabilityStatus === "draft_reviewed");
  const chosen = reviewed.some((contact) => contact.contactId === contactId);
  const submit = async () => {
    if (dueAt && await model.addNextStep({kind, title: title.trim(), dueAt, ...(outbound ? {contactId} : {})})) onClose();
  };
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title="Add a next step" subtitle="Hosts"
      footer={<CatchButton label={model.isSaving ? "Saving" : "Add"} onPressed={title.trim() && dueAt && (!outbound || chosen) && !model.isSaving ? () => void submit() : null} />}>
      <CatchStack gap={12}>
        <CatchField recipe="input" title="What's next" value={title} onChanged={setTitle} inputHint="Send pilot terms" />
        <CatchField recipe="select" title="Kind" value={kind} values={nextStepKinds}
          itemLabelBuilder={(value) => taskKindLabels[value as SalesTaskKind] ?? value}
          onChanged={(value) => setKind((value ?? "follow_up") as SalesTaskKind)} />
        {outbound ? (reviewed.length ? (
          <CatchField recipe="select" title="With" value={contactId} values={["", ...reviewed.map((contact) => contact.contactId)]}
            itemLabelBuilder={(value) => reviewed.find((contact) => contact.contactId === value)?.displayName ?? "Choose someone"}
            helperText="Only people reviewed for drafts. This records the step; it doesn't send anything."
            onChanged={(value) => setContactId(value ?? "")} />
        ) : peopleProblem(model) ?? <CatchText as="p" variant="body-small" role="alert">
          {model.canEditResearch ? "Nobody here is reviewed for drafts yet. Review someone under People, or choose another kind." :
            "Nobody here is reviewed for drafts yet. Ask a reviewer, or choose another kind."}</CatchText>) : null}
        <CatchField recipe="input" title="Due" value={due} onChanged={setDue} keyboardType="datetime" />
      </CatchStack>
    </CatchSheet>
  );
}

/** Moving a deal says what happens next and when. A closed deal needs a reason, closing or reopening. */
function DealSheet({model, deal, onClose}: {model: SalesHostsModel; deal: SalesOpportunity | null; onClose: () => void}) {
  const [motion, setMotion] = useState(deal?.motion ?? "first_workflow_pilot");
  const [owner, setOwner] = useState(deal?.ownerUid ?? model.uid ?? "");
  const [stage, setStage] = useState(deal?.stage ?? "new_enquiry");
  const [nextStep, setNextStep] = useState(deal?.nextStep ?? "");
  const [due, setDue] = useState(deal?.nextStepAt ? localInput(new Date(deal.nextStepAt)) : tomorrowMorning());
  const [reason, setReason] = useState("");
  const nextStepAt = isoFrom(due);
  const needsReason = stage === "closed_lost" || deal?.stage === "closed_lost";
  const won = deal?.stage === "closed_won";
  const ready = !won && owner && nextStep.trim() && nextStepAt && (!needsReason || reason.trim());
  const stages = deal && !movableStages.includes(deal.stage) ? [deal.stage, ...movableStages] : movableStages;
  const submit = async () => {
    if (await model.saveDeal(deal, {motion, ownerUid: owner, stage, nextStep: nextStep.trim(), nextStepAt, ...(needsReason ? {transitionReason: reason.trim()} : {})})) onClose();
  };
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title={deal ? "Move this deal" : "Start a deal"} subtitle="Hosts"
      footer={<CatchButton label={model.isSaving ? "Saving" : "Save"} onPressed={ready && !model.isSaving ? () => void submit() : null} />}>
      <CatchStack gap={12}>
        <CatchField recipe="select" title="Kind of deal" value={motion} onChanged={(value) => setMotion(value ?? motion)}
          {...selectChoices(dealMotions.some((item) => item.value === motion) ? dealMotions : [{value: motion, label: motion}, ...dealMotions])} />
        {model.canEditResearch && model.uid && owner !== model.uid ?
          <CatchButton label="Assign to me" variant="secondary" size="sm" onPressed={() => setOwner(model.uid ?? owner)} /> : null}
        <CatchField recipe="select" title="Stage" value={stage} values={stages} itemLabelBuilder={stageLabel}
          helperText={won ? "A won deal is closed by its payment." : "Closing as won needs a recorded payment, under Payment and close."}
          onChanged={(value) => setStage(value ?? stage)} />
        <CatchField recipe="input" title="Next step" value={nextStep} onChanged={setNextStep} />
        <CatchField recipe="input" title="Due" value={due} onChanged={setDue} keyboardType="datetime" />
        {needsReason ? <CatchField recipe="input" title="Why it closed, or why it's reopening" maxLines={3} value={reason} onChanged={setReason} /> : null}
      </CatchStack>
    </CatchSheet>
  );
}

const researchStatuses = Object.keys(researchLabels) as SalesResearchStatus[];

/** Saves against the revision it opened with, so someone else's change comes back as an error, not an overwrite. */
function EditHostSheet({model, host, onClose}: {model: SalesHostsModel; host: SalesAccountDetail; onClose: () => void}) {
  const {account} = host;
  const [revision] = useState(account.revision);
  const [researchStatus, setResearchStatus] = useState(account.researchStatus);
  const [owner, setOwner] = useState(account.assignedOwnerUid ?? null);
  const [summary, setSummary] = useState(account.summary || (host.imported?.summary ?? ""));
  const [nextAction, setNextAction] = useState(account.nextAction ?? "");
  const submit = async () => {
    if (await model.saveHost(revision, {researchStatus, assignedOwnerUid: owner, summary, nextAction})) onClose();
  };
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title="Edit host" subtitle={host.organizerSummary.name}
      footer={<CatchButton label={model.isSaving ? "Saving" : "Save"} onPressed={model.isSaving ? null : () => void submit()} />}>
      <CatchStack gap={12}>
        {model.canEditResearch ? <CatchField recipe="select" title="Research" value={researchStatus} values={researchStatuses}
          itemLabelBuilder={(value) => researchLabels[value as SalesResearchStatus]?.text ?? value}
          onChanged={(value) => setResearchStatus((value ?? researchStatus) as SalesResearchStatus)} /> : null}
        {model.canEditResearch && model.uid && owner !== model.uid ?
          <CatchButton label="Assign to me" variant="secondary" size="sm" onPressed={() => setOwner(model.uid)} /> : null}
        <CatchField recipe="input" title="Summary" maxLines={4} value={summary} onChanged={setSummary}
          helperText={!account.summary && host.imported?.summary ? "From the import. Save to keep it." : undefined} />
        <CatchField recipe="input" title="Next action" value={nextAction} onChanged={setNextAction} />
      </CatchStack>
    </CatchSheet>
  );
}

const keysOf = <T extends string>(labels: Record<T, unknown>) => Object.keys(labels) as T[];
const endpointKinds = keysOf(endpointLabels);

/**
 * Adds a person or changes one. Ways to reach them start unverified, and saving never grants permission to message them.
 * From an import, the email or phone is the one the import listed, and the import becomes the evidence a reviewer cites.
 */
function PersonSheet({model, person, imported, hostName, onClose}: {model: SalesHostsModel; person: SalesContact | null;
  imported: SalesImportedRoute | null; hostName: string; onClose: () => void}) {
  // What the person opened, so a change someone else makes meanwhile comes back as an error, not an overwrite.
  const [opened] = useState(person);
  const known = opened?.relationship.endpoints ?? [];
  const [name, setName] = useState(opened?.displayName ?? (imported ? hostName : ""));
  const [role, setRole] = useState(opened?.relationship.role ?? (imported ? "Listed business contact" : ""));
  const [influence, setInfluence] = useState<SalesContact["relationship"]["decisionInfluence"]>(opened?.relationship.decisionInfluence ?? "unknown");
  const [primary, setPrimary] = useState(opened?.relationship.primary ?? false);
  const first = (kind: SalesEndpoint["kind"]) => known.find((endpoint) => endpoint.kind === kind);
  const [values, setValues] = useState<Record<SalesEndpoint["kind"], string>>(() => Object.fromEntries(endpointKinds.map((kind) =>
    [kind, imported?.kind === kind ? imported.value : first(kind)?.value ?? ""])) as Record<SalesEndpoint["kind"], string>);
  const changed = endpointKinds.some((kind) => values[kind].trim() !== (first(kind)?.value ?? ""));
  const endpoints = endpointKinds.flatMap((kind): SalesEndpoint[] => {
    const value = values[kind].trim();
    const [before, ...others] = known.filter((endpoint) => endpoint.kind === kind);
    if (!value) return others;
    return [before?.value === value ? before : {kind, value, verificationStatus: "unverified"}, ...others];
  });
  const submit = async () => {
    const input = {contact: {displayName: name.trim()}, relationship: {role: role.trim(), decisionInfluence: influence, primary,
      ...(changed ? {endpoints} : {})}, ...(imported ? {importRowId: imported.importRowId} : {})};
    if (await (opened ? model.savePerson(opened, input) : model.addPerson(input))) onClose();
  };
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title={opened ? `Edit ${opened.displayName}` : "Add a person"} subtitle="Hosts"
      footer={<CatchButton label={model.isSaving ? "Saving" : opened ? "Save" : "Add"}
        onPressed={name.trim() && role.trim() && !model.isSaving ? () => void submit() : null} />}>
      <CatchStack gap={12}>
        {opened ? null : <CatchField recipe="input" title="Name" value={name} onChanged={setName} />}
        <CatchField recipe="input" title="Role with the host" value={role} onChanged={setRole} inputHint="Founder" />
        <CatchField recipe="select" title="Their say" value={influence} values={decisionInfluences.map((entry) => entry.value)}
          itemLabelBuilder={(value) => decisionInfluences.find((entry) => entry.value === value)?.label ?? value}
          onChanged={(value) => setInfluence((value ?? "unknown") as typeof influence)} />
        <CatchCheckboxInput label="Our main contact here" value={primary} onChanged={setPrimary} />
        {endpointKinds.filter((kind) => !imported || imported.kind === kind).map((kind) => (
          <CatchField recipe="input" key={kind} title={endpointLabels[kind].title} value={values[kind]} inputHint={endpointLabels[kind].hint}
            onChanged={(value) => setValues((current) => ({...current, [kind]: value}))}
            {...(imported ? {inputMode: "readOnly" as const, helperText: importedRouteHelp(imported)} : {})} />
        ))}
        {imported ? null : <CatchText tone="secondary" as="p" variant="body-small">
          {opened ? "New ways to reach them stay unverified, and need another contact review before a draft." :
            "Each is optional and stays unverified. Adding one doesn't mean we can message them."}</CatchText>}
      </CatchStack>
    </CatchSheet>
  );
}

/** Where an imported email or phone came from, and what adding it does and doesn't allow. */
function importedRouteHelp(route: SalesImportedRoute): string {
  const when = route.importedAt ? ` on ${new Date(route.importedAt).toLocaleDateString()}` : "";
  return `From the import ${route.sourceId ?? ""}${when}. It's recorded as this person's evidence, so you can review them for drafts. ` +
    "It stays unverified, and adding it doesn't mean we can message them.";
}

type ContactStatus = SalesContact["relationship"]["contactabilityStatus"];

/** A decision about one person. It stays bound to what the reviewer opened, so a change made meanwhile is seen first. */
function ContactReviewSheet({model, contact, onClose}: {model: SalesHostsModel; contact: SalesContact; onClose: () => void}) {
  const {relationship} = contact;
  const [openedRevision, setOpenedRevision] = useState(relationship.revision);
  const [status, setStatus] = useState<ContactStatus>(relationship.contactabilityStatus);
  const [evidenceId, setEvidenceId] = useState(relationship.draftReviewEvidenceId ?? "");
  const [reason, setReason] = useState("");
  const changed = openedRevision !== relationship.revision;
  const useLatest = () => {
    setOpenedRevision(relationship.revision);
    setStatus(relationship.contactabilityStatus);
    setEvidenceId(relationship.draftReviewEvidenceId ?? "");
    setReason("");
  };
  const about = model.evidence.filter((item) => item.contactId === contact.contactId);
  const draft = status === "draft_reviewed";
  const ready = reason.trim() && (!draft || about.some((item) => item.evidenceId === evidenceId));
  const submit = async () => {
    if (await model.reviewContact(contact, openedRevision, status, reason.trim(), draft ? evidenceId : null)) onClose();
  };
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title={`Review ${contact.displayName}`} subtitle="Contact review"
      footer={changed ? <CatchButton label="Use the latest" variant="secondary" onPressed={useLatest} /> :
        <CatchButton label={model.isSaving ? "Saving" : "Save"} onPressed={ready && !model.isSaving ? () => void submit() : null} />}>
      <CatchStack gap={12}>
        {changed ? <CatchText as="p" variant="body-small" role="alert">
          This person changed since you opened this. They're now {contactReviewLabels[relationship.contactabilityStatus].text.toLowerCase()}. Check that before you decide.</CatchText> : null}
        <CatchField recipe="select" title="Status" value={status} values={keysOf(contactReviewLabels)}
          itemLabelBuilder={(value) => contactReviewLabels[value as ContactStatus].text}
          onChanged={(value) => setStatus((value ?? status) as ContactStatus)} />
        {draft ? (about.length ? (
          <CatchField recipe="select" title="Evidence about them" value={evidenceId} values={["", ...about.map((item) => item.evidenceId)]}
            itemLabelBuilder={(value) => {
              const item = about.find((entry) => entry.evidenceId === value);
              return item ? `${evidenceClaimLabels[item.claimKey]}: ${item.sourceRef}` : "Choose evidence";
            }}
            onChanged={(value) => setEvidenceId(value ?? "")} />
        ) : evidenceProblem(model) ?? <CatchText as="p" variant="body-small" role="alert">{model.hasMoreEvidence ? "No evidence about them is loaded yet." :
          "Add evidence about them on this page before reviewing them for drafts."}</CatchText>) : null}
        {draft && model.hasMoreEvidence ? <CatchButton label="Show more evidence" variant="secondary" size="sm" onPressed={model.moreEvidence} /> : null}
        <CatchField recipe="input" title="Why" maxLines={2} value={reason} onChanged={setReason}
          helperText="A review for drafts doesn't verify their details, give consent or send anything." />
      </CatchStack>
    </CatchSheet>
  );
}

type ClaimKey = SalesEvidence["claimKey"];
type SourceType = SalesEvidence["sourceType"];
type Confidence = SalesEvidence["confidence"];

const date = (value: string) => new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short", year: "numeric"}).format(new Date(value));

/** "competitor-tie" reads "Competitor tie". */
const signalLabel = (signalId: string) => {
  const words = signalId.replace(/[._:-]+/gu, " ").trim();
  return words.charAt(0).toUpperCase() + words.slice(1);
};

/** The label our outreach rules look for. Picked, never typed: a mistyped one would skip a hold unnoticed. */
function PolicySignalField({signals, value, onChanged}: {signals: SalesPolicySignal[]; value: string; onChanged: (value: string) => void}) {
  const chosen = signals.find((signal) => signal.signalId === value);
  return <CatchField recipe="select" title="Outreach rule it meets" value={value} values={["", ...signals.map((signal) => signal.signalId)]}
    itemLabelBuilder={(id) => id ? signalLabel(id as string) : "None of these"} onChanged={(id) => onChanged(id ?? "")}
    helperText={chosen?.holds ? "This puts the host on hold, so no one contacts them." : undefined} />;
}

/** Records what was seen and where, apart from any conclusion. Evidence is private and publishes nothing. */
function AddEvidenceSheet({model, onClose}: {model: SalesHostsModel; onClose: () => void}) {
  const [contactId, setContactId] = useState("");
  const [claimKey, setClaimKey] = useState<ClaimKey>("identity");
  const [signalId, setSignalId] = useState("");
  const [sourceType, setSourceType] = useState<SourceType>("human_note");
  const [sourceRef, setSourceRef] = useState("");
  const [observedAt, setObservedAt] = useState(() => localInput(new Date()));
  const [confidence, setConfidence] = useState<Confidence>("medium");
  const [learned, setLearned] = useState("");
  const [excerpt, setExcerpt] = useState("");
  const observed = isoFrom(observedAt);
  const signals = model.evidenceSignals.filter((signal) => signal.claimKey === claimKey);
  const ruleSignal = signals.some((signal) => signal.signalId === signalId) ? signalId : "";
  const ready = sourceRef.trim().length > 0 && observed !== null && (claimKey !== "operation" || signalId.trim().length > 0);
  const submit = async () => {
    if (!ready) return;
    const saved = await model.addEvidence({contactId: contactId || null, claimKey,
      ...(ruleSignal || claimKey === "operation" ? {signalId: signalId.trim()} : {}),
      sourceType, sourceRef: sourceRef.trim(), observedAt: observed, confidence,
      normalizedValue: learned.trim() || null, excerpt: excerpt.trim() || null});
    if (saved) onClose();
  };
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title="Add evidence" subtitle="Private to Sales"
      footer={<CatchButton label={model.isSaving ? "Saving" : "Add evidence"} onPressed={ready && !model.isSaving ? () => void submit() : null} />}>
      <CatchStack gap={12}>
        <CatchField recipe="select" title="What this helps establish" value={claimKey} values={keysOf(evidenceClaimLabels)}
          itemLabelBuilder={(value) => evidenceClaimLabels[value as ClaimKey]}
          onChanged={(value) => { setClaimKey((value ?? claimKey) as ClaimKey); setSignalId(""); }} />
        {signals.length ? <PolicySignalField signals={signals} value={ruleSignal} onChanged={setSignalId} /> : evidenceProblem(model, "Outreach rules")}
        {claimKey === "operation" && !ruleSignal ?
          <CatchField recipe="input" title="What they run" value={signalId} onChanged={setSignalId} helperText="A short label, like Waitlists." /> : null}
        <CatchField recipe="select" title="Where it came from" value={sourceType} values={keysOf(evidenceSourceLabels)}
          itemLabelBuilder={(value) => evidenceSourceLabels[value as SourceType]}
          onChanged={(value) => setSourceType((value ?? sourceType) as SourceType)} />
        <CatchField recipe="input" title="Source" maxLength={320} value={sourceRef} onChanged={setSourceRef}
          helperText="A link, or where someone can find it." />
        <CatchField recipe="input" keyboardType="datetime" title="Seen on" value={observedAt} onChanged={setObservedAt} />
        <CatchField recipe="select" title="Confidence" value={confidence} values={keysOf(evidenceConfidenceLabels)}
          itemLabelBuilder={(value) => evidenceConfidenceLabels[value as Confidence]}
          onChanged={(value) => setConfidence((value ?? confidence) as Confidence)} />
        <CatchField recipe="input" title="What you learned" maxLength={500} value={learned} onChanged={setLearned} />
        <CatchField recipe="input" title="Short excerpt from the source" maxLines={2} maxLength={500} value={excerpt} onChanged={setExcerpt} />
        <CatchField recipe="select" title="About" value={contactId} values={["", ...model.contacts.map((contact) => contact.contactId)]}
          itemLabelBuilder={(value) => model.contacts.find((contact) => contact.contactId === value)?.displayName ?? "The host"}
          onChanged={(value) => setContactId(value ?? "")} />
        {peopleProblem(model)}
      </CatchStack>
    </CatchSheet>
  );
}

/** A suggestion counts toward qualification only after someone checks its source and accepts it. */
function SuggestionSheet({model, proposal, onClose}: {model: SalesHostsModel; proposal: SalesEvidenceProposal; onClose: () => void}) {
  const [reason, setReason] = useState("");
  const {evidence} = proposal;
  const pending = proposal.status === "pending";
  const signals = model.evidenceSignals.filter((signal) => signal.claimKey === evidence.claimKey);
  const suggested = evidence.signalId ?? "";
  const [signalId, setSignalId] = useState(suggested);
  const known = signals.some((signal) => signal.signalId === suggested);
  const review = async (decision: "accept" | "reject") => {
    if (await model.reviewSuggestion(proposal, decision, reason.trim(),
      ...(decision === "accept" && signalId !== suggested ? [signalId || null] : []))) onClose();
  };
  const canDecide = reason.trim().length > 0 && !model.isSaving;
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title={evidenceClaimLabels[evidence.claimKey]} subtitle="Suggested evidence"
      footer={pending && model.canEditResearch ? <CatchStack gap={8} direction="row">
        <CatchButton label="Accept" onPressed={canDecide ? () => void review("accept") : null} />
        <CatchButton label="Reject" variant="secondary" onPressed={canDecide ? () => void review("reject") : null} />
      </CatchStack> : undefined}>
      <CatchStack gap={12}>
        <CatchMetaRow columns={1} entries={[
          ...(evidence.normalizedValue ? [{label: "What it says", value: evidence.normalizedValue}] : []),
          {label: "Source", value: evidence.sourceRef},
          {label: "Seen on", value: date(evidence.observedAt)},
          {label: "Suggested confidence", value: evidenceConfidenceLabels[evidence.confidence]},
          ...(evidence.excerpt ? [{label: "Excerpt", value: evidence.excerpt}] : []),
          {label: "Good until", value: evidence.validThrough ? date(evidence.validThrough) : "No end date"},
          ...(suggested && !known ? [{label: "Suggested label", value: signalLabel(suggested)}] : []),
          {label: "Suggested by", value: proposal.clientId ? "Assistant" : "Staff"},
          ...(pending ? [] : [{label: proposal.status === "accepted" ? "Accepted because" : "Rejected because", value: proposal.reviewReason ?? "Not recorded"}]),
        ]} />
        {/^https?:\/\//u.test(evidence.sourceRef) ?
          <CatchButton label="Open the source" variant="secondary" size="sm" href={evidence.sourceRef} newTab onPressed={() => undefined} /> : null}
        {pending && model.canEditResearch && signals.length ?
          <PolicySignalField signals={signals} value={signals.some((signal) => signal.signalId === signalId) ? signalId : ""}
            onChanged={(value) => setSignalId(value || (known ? "" : suggested))} /> :
          pending && model.canEditResearch ? evidenceProblem(model, "Outreach rules") : null}
        {pending && model.canEditResearch ?
          <CatchField recipe="input" title="Why" maxLines={2} maxLength={2000} value={reason} onChanged={setReason}
            helperText="Check the source first." /> : null}
        {pending && !model.canEditResearch ?
          <CatchText tone="secondary" as="p" variant="body-small">Waiting for a reviewer.</CatchText> : null}
      </CatchStack>
    </CatchSheet>
  );
}

/** The host's research on Overview: what's on record, and what's suggested and waiting for a person. */
function HostResearch({model}: {model: SalesHostsModel}) {
  const [adding, setAdding] = useState(false);
  const [reviewingId, setReviewingId] = useState<string | null>(null);
  const reviewing = model.suggestions.find((proposal) => proposal.proposalId === reviewingId) ?? null;
  const contactName = (contactId: string | null) => model.contacts.find((contact) => contact.contactId === contactId)?.displayName;
  return (
    <>
      <CatchSection title="Evidence" {...(evidenceProblem(model) ? {} : {count: model.evidence.length})} dividers="none" action={{label: "Add", onPressed: () => setAdding(true)}}
        empty={model.evidenceFailed ?
          <CatchEmptyState title="Evidence could not be loaded" actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={model.retryEvidence} />} /> :
          model.evidenceLoading ? <CatchSkeleton count={2} label="Loading evidence" shape="rows" /> : <CatchEmptyState title="No evidence yet" />}>
        {model.evidence.map((item) => <CatchIndexRow key={item.evidenceId} title={item.normalizedValue ?? item.excerpt ?? item.sourceRef} titleVariant="body-small"
          subtitle={[evidenceClaimLabels[item.claimKey], contactName(item.contactId), item.sourceRef, date(item.observedAt),
            `${evidenceConfidenceLabels[item.confidence]} confidence`].filter(Boolean).join(" · ")} />)}
      </CatchSection>
      {model.hasMoreEvidence ? <CatchButton label="Show more evidence" variant="secondary" size="sm" onPressed={model.moreEvidence} /> : null}
      {model.suggestions.length || model.suggestionsFailed ? (
        <CatchSection title="Suggestions to review" dividers="none"
          {...(model.suggestionsFailed ? {} : {count: model.suggestions.filter((proposal) => proposal.status === "pending").length})}
          empty={<CatchEmptyState title="Suggestions could not be loaded" actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={model.retrySuggestions} />} />}>
          {model.suggestions.map((proposal) => <CatchIndexRow key={proposal.proposalId} titleVariant="body-small"
            title={proposal.evidence.normalizedValue ?? proposal.evidence.excerpt ?? proposal.evidence.sourceRef}
            subtitle={[evidenceClaimLabels[proposal.evidence.claimKey], proposal.clientId ? "From the assistant" : "From staff",
              proposal.status === "pending" ? "Waiting" : proposal.status === "accepted" ? "Accepted" : "Rejected"].join(" · ")}
            onTap={() => setReviewingId(proposal.proposalId)} />)}
        </CatchSection>
      ) : null}
      {model.hasMoreSuggestions ? <CatchButton label="Show more suggestions" variant="secondary" size="sm" onPressed={model.moreSuggestions} /> : null}
      {adding ? <AddEvidenceSheet model={model} onClose={() => setAdding(false)} /> : null}
      {reviewing ? <SuggestionSheet key={`${reviewing.proposalId}:${reviewing.revision}`} model={model} proposal={reviewing}
        onClose={() => setReviewingId(null)} /> : null}
    </>
  );
}

/** A decision about this host as a whole. It stays bound to what the person opened, so a change made meanwhile is seen first. */
function HoldSheet({model, host, onClose}: {
  model: SalesHostsModel;
  host: SalesAccountDetail;
  onClose: () => void;
}) {
  const current = host.account.suppressionStatus ?? "clear";
  const [opened, setOpened] = useState({revision: host.account.revision, status: current});
  const [status, setStatus] = useState<SalesHoldStatus>(current);
  const [reason, setReason] = useState("");
  const changed = opened.revision !== host.account.revision;
  const useLatest = () => {
    setOpened({revision: host.account.revision, status: current});
    setStatus(current);
    setReason("");
  };
  const submit = async () => {
    if (await model.setHold(opened.revision, status, reason.trim())) onClose();
  };
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title="Account hold" subtitle={host.organizerSummary.name}
      footer={changed ? <CatchButton label="Use the latest" variant="secondary" onPressed={useLatest} /> :
        <CatchButton label={model.isSaving ? "Saving" : "Save"} onPressed={reason.trim() && !model.isSaving ? () => void submit() : null} />}>
      <CatchStack gap={12}>
        {changed ? <CatchText as="p" variant="body-small" role="alert">
          This host changed since you opened this. It's now {holdLabels[current].toLowerCase()}. Check that before you decide.</CatchText> : null}
        <CatchField recipe="select" title="Status" value={status} values={keysOf(holdLabels)}
          itemLabelBuilder={(value) => holdLabels[value as SalesHoldStatus]}
          onChanged={(value) => setStatus((value ?? status) as SalesHoldStatus)} />
        <CatchField recipe="input" title="Why" maxLines={2} value={reason} onChanged={setReason}
          helperText="Clearing a hold doesn't give permission to draft or send outreach." />
      </CatchStack>
    </CatchSheet>
  );
}

type HostSheet = {kind: "log"} | {kind: "step"} | {kind: "edit"} | {kind: "person"; imported?: SalesImportedRoute; person?: SalesContact} | {kind: "hold"} | {kind: "merge"} | {kind: "deal"; deal: SalesOpportunity | null} |
  {kind: "contact"; contactId: string};

/** The scores the host's sheet gave it, one fact each. */
function scoreEntries(score: Record<string, string | number | boolean | null> | null | undefined) {
  return Object.entries(score ?? {}).filter(([, value]) => value !== null && value !== "").slice(0, 4).map(([key, value]) => ({
    label: key === "score" ? "Score from the import" : `${key.replace(/_/gu, " ").replace(/^./u, (first) => first.toUpperCase())} from the import`,
    value: String(value)}));
}

/** One host: its facts and history beside what's next and who's involved. */
function HostPage({model, host, onBack, onOpenOrganizer, onOpenFit, onOpenPrivacy, onOpenDemo}: {
  model: SalesHostsModel;
  host: SalesAccountDetail;
  onBack: () => void;
  onOpenOrganizer: () => void;
  onOpenFit: () => void;
  onOpenPrivacy: () => void;
  onOpenDemo: () => void;
}) {
  const [sheet, setSheet] = useState<HostSheet | null>(null);
  const close = () => setSheet(null);
  const reviewingContact = sheet?.kind === "contact" ? model.contacts.find((contact) => contact.contactId === sheet.contactId) ?? null : null;
  const research = researchLabels[host.account.researchStatus];
  const deal = host.opportunities[0];
  const openTasks = host.tasks.filter((task) => task.status === "open");
  const conversations = host.activities.filter((activity) => activity.type !== "note");
  const notes = host.activities.filter((activity) => activity.type === "note");
  const date = (value: string) => new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short"}).format(new Date(value));
  const counts: Partial<Record<HostTab, number>> = {conversations: conversations.length, deals: host.opportunities.length};
  let body;
  if (model.tab === "overview") {
    body = (
      <CatchStack gap={28}>
        <CatchMetaRow columns={2} entries={[
          {label: "Stage", value: deal ? stageLabel(deal.stage) : "No deal yet"},
          {label: "Research", value: research.text, ...(research.tone ? {tone: research.tone} : {})},
          {label: "City", value: host.organizerSummary.city ?? "Not set"},
          {label: `On ${brand.name}`, value: lifecycleText(host.organizerSummary.lifecycle, host.organizerSummary) +
            (host.organizerSummary.lifecycle?.since ? `, ${date(host.organizerSummary.lifecycle.since)}` : "")},
          ...(host.account.summary ? [{label: "Summary", value: host.account.summary, wide: true}] :
            host.imported?.summary ? [{label: "Summary from the import", value: host.imported.summary, wide: true}] : []),
          ...scoreEntries(host.imported?.score),
        ]} />
        <HostResearch model={model} />
        {model.canEditResearch ? <SalesHostDetailsWorkspace host={host} model={model} /> : null}
      </CatchStack>
    );
  } else if (model.tab === "history") {
    body = <SalesHostHistoryWorkspace actorUid={model.uid ?? ""} canSeeImported={model.canEditResearch} organizerId={host.account.organizerId}
      finished={host.tasks.filter((task) => task.status !== "open").map((task) => ({taskId: task.taskId, title: task.title,
        subtitle: `${taskKindLabels[task.kind]} · ${task.status.replace(/_/gu, " ")}${task.dueAt ? ` · ${date(task.dueAt)}` : ""}`}))} />;
  } else if (model.tab === "deals") {
    body = <CatchStack gap={28}><CatchSection title="Deals" count={host.opportunities.length} dividers="none"
      action={{label: "Start a deal", onPressed: () => setSheet({kind: "deal", deal: null})}}
      empty={<CatchEmptyState title="No deal yet" />}>
      {host.opportunities.map((item) => <CatchIndexRow key={item.opportunityId} title={stageLabel(item.stage)} titleVariant="body-small"
        subtitle={[item.nextStep, item.nextStepAt ? date(item.nextStepAt) : null].filter(Boolean).join(" · ") || undefined}
        trailing={<CatchButton label="Move" variant="secondary" size="sm" onPressed={() => setSheet({kind: "deal", deal: item})} />} />)}
    </CatchSection>
      {model.commercial ? <SalesHostCommercialWorkspace model={model.commercial} deals={host.opportunities} evidence={model.evidence}
        evidenceProblem={evidenceProblem(model)} hasMoreEvidence={model.hasMoreEvidence} moreEvidence={model.moreEvidence} isAdminOwner={model.isAdminOwner} /> : null}
    </CatchStack>;
  } else {
    const list = model.tab === "conversations" ? conversations : notes;
    body = <CatchSection title={model.tab === "conversations" ? "Conversations" : "Notes"} count={list.length} dividers="none"
      empty={<CatchEmptyState title={model.tab === "conversations" ? "No conversations logged" : "No notes yet"} />}>
      {list.map((activity) => <CatchIndexRow key={activity.activityId} title={activity.note || activity.type} titleVariant="body-small"
        subtitle={`${activity.type.replace(/_/gu, " ")} · ${date(activity.occurredAt)}`} />)}
    </CatchSection>;
  }
  return (
    <CatchPaneLayout pattern="reading"
      main={<>
        <CatchWorkspaceHeader title={host.organizerSummary.name} kicker="Sales · Hosts" back={{label: "Back to hosts", onPressed: onBack}}
          actions={<CatchButton label="Log activity" size="sm" onPressed={() => setSheet({kind: "log"})} />} />
        <CatchPageTabBar label="Host" selected={model.tab} size="sm" onChanged={(value) => model.setTab(value as HostTab)}
          options={tabs.map((tab) => ({...tab, ...(counts[tab.value] !== undefined ? {count: counts[tab.value]} : {})}))} />
        {model.canEditResearch ? <SalesHostDuplicateWorkspace host={host} model={model} isMerging={sheet?.kind === "merge"}
          onMerge={() => setSheet({kind: "merge"})} onClose={close} /> : null}
        {body}
        {sheet?.kind === "log" ? <LogActivitySheet model={model} onClose={close} /> : null}
        {sheet?.kind === "step" ? <NextStepSheet model={model} onClose={close} /> : null}
        {sheet?.kind === "deal" ? <DealSheet model={model} deal={sheet.deal} onClose={close} /> : null}
        {sheet?.kind === "edit" ? <EditHostSheet model={model} host={host} onClose={close} /> : null}
        {sheet?.kind === "person" ? <PersonSheet model={model} person={sheet.person ?? null} imported={sheet.imported ?? null}
          hostName={host.organizerSummary.name} onClose={close} /> : null}
        {sheet?.kind === "hold" ? <HoldSheet model={model} host={host} onClose={close} /> : null}
        {reviewingContact ? <ContactReviewSheet key={reviewingContact.contactId} model={model} contact={reviewingContact} onClose={close} /> : null}
      </>}
      aside={<CatchStack gap={28}>
        <CatchSection title="Next steps" count={openTasks.length} dividers="none" action={{label: "Add", onPressed: () => setSheet({kind: "step"})}}
          empty={<CatchEmptyState title="No next step" kind="done" />}>
          {openTasks.map((task) => <CatchIndexRow key={task.taskId} title={task.title} titleVariant="body-small"
            subtitle={`${taskKindLabels[task.kind]} · ${dueLabel(task.dueAt).text}`}
            trailing={<CatchButton label="Done" variant="secondary" size="sm"
              onPressed={model.isSaving ? null : () => void model.completeNextStep(task)} />} />)}
        </CatchSection>
        <CatchSection title="People" {...(peopleProblem(model) ? {} : {count: model.contacts.length})} dividers="none" action={{label: "Add", onPressed: () => setSheet({kind: "person"})}}
          empty={model.contactsFailed ?
            <CatchEmptyState title="People could not be loaded" actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={model.retryContacts} />} /> :
            model.contactsLoading ? <CatchSkeleton count={2} label="Loading people" shape="rows" /> : <CatchEmptyState title="Nobody yet" />}>
          {model.contacts.map((contact) => {
            const {relationship} = contact;
            const review = contactReviewLabels[relationship.contactabilityStatus];
            const influence = decisionInfluences.find((entry) => entry.value === relationship.decisionInfluence && entry.value !== "unknown")?.label;
            return <CatchIndexRow key={contact.contactId} title={contact.displayName} titleVariant="body-small"
              subtitle={[relationship.role, influence, relationship.primary ? "Main contact" : null].filter(Boolean).join(" · ") || undefined}
              {...(relationship.endpoints?.length ? {body: relationship.endpoints.map((endpoint) =>
                `${endpointText(endpoint)}${endpoint.verificationStatus === "unverified" ? " (unverified)" : ""}`).join(" · ")} : {})}
              footer={<CatchBadge recipe="status" tone={review.tone ?? "neutral"} label={review.text} />}
              trailing={<CatchStack gap={8}>
                <CatchButton label="Edit" semanticsLabel={`Edit ${contact.displayName}`} variant="secondary" size="sm"
                  onPressed={() => setSheet({kind: "person", person: contact})} />
                {model.canEditResearch ? <CatchButton label="Review" variant="secondary" size="sm"
                  onPressed={() => setSheet({kind: "contact", contactId: contact.contactId})} /> : null}
              </CatchStack>} />;
          })}
        </CatchSection>
        {model.hasMoreContacts ? <CatchButton label="Show more people" variant="secondary" size="sm" onPressed={model.moreContacts} /> : null}
        {model.importedRoutes.length ? <CatchSection title="From imports" count={model.importedRoutes.length} dividers="none">
          {model.importedRoutes.map((route) => <CatchIndexRow key={`${route.kind}-${route.value}`} title={route.value} titleVariant="body-small"
            subtitle={`${route.kind === "email" ? "Email" : "Phone"} listed in ${route.sourceId ?? "an import"} · not a contact yet`}
            trailing={<CatchButton label="Add" variant="secondary" size="sm" onPressed={() => setSheet({kind: "person", imported: route})} />} />)}
        </CatchSection> : null}
        <CatchSection title="More" dividers="none">
          <CatchIndexRow title="Edit host" titleVariant="body-small" subtitle="Summary, next action, research and owner" onTap={() => setSheet({kind: "edit"})} />
          <CatchIndexRow title="Organizer page" titleVariant="body-small" onTap={onOpenOrganizer} />
          {model.renderPartnerAccess?.(host.account.organizerId, host.organizerSummary.name)}
          <CatchIndexRow title="Account hold" titleVariant="body-small" subtitle={holdLabels[host.account.suppressionStatus ?? "clear"]}
            trailing={model.canEditResearch ? <CatchButton label="Change" variant="secondary" size="sm" onPressed={() => setSheet({kind: "hold"})} /> : undefined} />
          {model.canEditResearch && !host.duplicate?.mergedInto ? <CatchIndexRow title="Merge into another host" titleVariant="body-small"
            subtitle={host.duplicate?.merged.length ? `Holds ${host.duplicate.merged.map((row) => row.name).join(", ")}` : "When two records are one organizer"}
            onTap={() => setSheet({kind: "merge"})} /> : null}
          {model.canEditResearch ? <CatchIndexRow title="Fit and outreach" titleVariant="body-small" subtitle="Fit, reviewed wording and drafts to copy" onTap={onOpenFit} /> : null}
          {model.isAdminOwner ? <CatchIndexRow title="Private demo" titleVariant="body-small" subtitle="A synthetic example to show this host" onTap={onOpenDemo} /> : null}
          {model.isAdminOwner ? <CatchIndexRow title="Privacy" titleVariant="body-small" subtitle="Restrict this host's private Sales records" onTap={onOpenPrivacy} /> : null}
        </CatchSection>
      </CatchStack>} />
  );
}

/** Hosts: the accounts in Sales, searchable, and one host's page with five tabs. */
export function SalesHostsScreen({model, selectedOrganizerId, onSelect, onOpenOrganizer, onOpenFit, onOpenPrivacy, onOpenDemo, onOpenFitQueue, onAddHost}: {
  model: SalesHostsModel;
  selectedOrganizerId: string | null;
  onSelect: (organizerId: string | null) => void;
  onOpenFit: (organizerId: string) => void;
  onOpenPrivacy: (organizerId: string) => void;
  onOpenDemo: (organizerId: string) => void;
  onAddHost: () => void;
  /** The company-wide reviewed fit queue; null for a sales associate. */
  onOpenFitQueue: (() => void) | null;
  onOpenOrganizer: (organizerId: string) => void;
}) {
  if (selectedOrganizerId && model.host) {
    return <HostPage key={selectedOrganizerId} model={model} host={model.host} onBack={() => onSelect(null)}
      onOpenOrganizer={() => onOpenOrganizer(selectedOrganizerId)} onOpenFit={() => onOpenFit(selectedOrganizerId)} onOpenPrivacy={() => onOpenPrivacy(selectedOrganizerId)} onOpenDemo={() => onOpenDemo(selectedOrganizerId)} />;
  }
  if (selectedOrganizerId) {
    return <CatchPaneLayout pattern="reading" main={<>
      <CatchWorkspaceHeader title="Host" kicker="Sales · Hosts" back={{label: "Back to hosts", onPressed: () => onSelect(null)}} />
      {model.hostFailed ? <CatchEmptyState title="This host could not be loaded" message="It may not be in Sales, or the connection failed."
        actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={model.retryHost} />} /> :
        <CatchSkeleton label="Loading this host" shape="rows" />}
    </>} />;
  }
  const filtered = Boolean(model.query.trim() || model.researchStatus || model.mineOnly);
  // The server gives pages, not a total, so a longer list says which part is on screen.
  const whole = model.offset === 0 && !model.hasNextPage && !model.isSearching;
  const range = `${model.offset + 1}–${model.offset + model.rows.length}${model.hasNextPage ? ", more on the next page" : ""}`;
  const note = !model.validSearch ? "search for a word of at least 2 letters or numbers" :
    model.isSearching ? "searching…" : !whole && model.rows.length ? range : null;
  const rows: Row[] = model.rows.map((row) => {
    const research = researchLabels[row.researchStatus];
    return {key: row.organizerId,
      host: {title: row.name, ...(row.city ? {subtitle: row.city} : {})},
      research: {text: research.text, ...(research.tone ? {tone: research.tone} : {})},
      lifecycle: lifecycleText(row.lifecycle), next: row.nextAction ?? "—"};
  });
  return (
    <CatchPaneLayout pattern="wide-table" main={<>
      <CatchWorkspaceHeader title="Hosts" {...(whole && !model.isLoading && !model.isFailed ? {count: model.rows.length} : {})}
        {...(note ? {note} : {})}
        filters={{
          chips: [
            ...(model.canEditResearch ? [{label: "Mine", selected: model.mineOnly, onPressed: () => model.setMineOnly(!model.mineOnly)}] : []),
            ...researchFilters.map((status) => ({label: researchLabels[status].text, selected: model.researchStatus === status,
              onPressed: () => model.setResearchStatus(model.researchStatus === status ? null : status)})),
          ],
          search: {placeholder: "Search hosts", value: model.query, onChanged: model.setQuery},
        }}
        actions={<>
          {onOpenFitQueue ? <CatchButton label="Reviewed fit" variant="secondary" size="sm" onPressed={onOpenFitQueue} /> : null}
          <CatchButton label="Add or nominate" variant="secondary" size="sm" onPressed={onAddHost} />
          {model.hasPreviousPage ? <CatchButton label="Previous" variant="secondary" size="sm" onPressed={model.previousPage} /> : null}
          {model.hasNextPage ? <CatchButton label="More" variant="secondary" size="sm" onPressed={model.nextPage} /> : null}
        </>} />
      {rows.length ? <CatchTable columns={columns} rows={rows} label="Hosts" rowKey="key" onRowPressed={(row) => onSelect(row.key)} density="compact" /> :
        model.isFailed ? <CatchEmptyState title="Hosts could not be loaded"
          actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={model.retry} />} /> :
          model.isLoading ? <CatchSkeleton label="Loading hosts" shape="rows" /> :
            <CatchEmptyState title={filtered ? "No hosts match" : "No hosts yet"} announce="polite"
              message={filtered ? "Try another name, or clear the filters." : "Add one, or import a list."} />}
    </>} />
  );
}
