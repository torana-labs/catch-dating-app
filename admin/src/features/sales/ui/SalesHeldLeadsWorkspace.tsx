import {brand} from "@catch/brand";
import {
  CatchButton, CatchEmptyState, CatchField, CatchIndexRow, CatchMetaRow, CatchNotice, CatchSection, CatchSheet, CatchStack,
  CatchText,
} from "@catch/web-ui";
import {useState} from "react";
import type {SalesHeldLead, SalesImportPreview} from "../model/salesTypes";
import {salesErrorMessage, selectChoices} from "../model/salesLabels";
import {salesImportName, salesImportRowProblem, salesListState} from "../model/salesImports";
import {heldLeadDetails, heldLeadTitle, type HeldLeadController, type HeldLeadField} from
  "../controllers/useSalesHeldLeadsController";
import type {SalesSettingsController} from "../controllers/useSalesSettingsController";

const fieldTitles: Record<HeldLeadField, string> = {instagram: "Instagram", website: "Website", email: "Email",
  phone: "Phone or WhatsApp", city: "City"};
const reasonLimit = 2000;

const missing: Record<string, string> = {
  new_organizer_needs_identity: "No contact details",
  new_organizer_needs_city: "No city we know",
  identity_unresolved: "Matches no host",
  identity_ambiguous: "Could be a host we have",
};

function outcomeText(outcome: SalesImportPreview["rows"][number]): string {
  if (outcome.reason === "new_organizer") return "Adds a new private host: no public page, hidden in the app and unclaimed.";
  if (outcome.disposition === "matched") return "Matches a host already in Sales and adds this row to it.";
  if (outcome.disposition === "created") return `Matches a host already in ${brand.name} and adds it to Sales.`;
  if (outcome.reason === "identity_ambiguous") {
    return `This could be a host already in ${brand.name}. Choose it, or add details that tell them apart.`;
  }
  const problem = salesImportRowProblem(outcome.reason);
  return `${problem.charAt(0).toUpperCase()}${problem.slice(1)}.`;
}

/** Imported rows with no host yet. They wait here, out of outreach, until a person completes or dismisses them. */
export function SalesHeldLeadsWorkspace({controller, onOpen}: {
  controller: Pick<SalesSettingsController, "heldLeads" | "leads">; onOpen: (lead: SalesHeldLead) => void;
}) {
  const {heldLeads, leads} = controller;
  const state = salesListState(heldLeads, leads.length);
  return (
    <CatchSection title="Leads to check" container="tile" {...(state === "rows" && !heldLeads.hasNextPage ? {count: leads.length} : {})}>
      {state === "error" || heldLeads.isRefetchError ? <CatchEmptyState
        title={state === "error" ? "Leads could not be loaded" : "This list could not be refreshed"}
        actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={() => void heldLeads.refetch()} />} /> : null}
      {state === "loading" ? <CatchText as="p" variant="body-small" tone="secondary" role="status">Loading leads…</CatchText> : null}
      {state === "empty" ? <CatchEmptyState title="No leads are waiting"
        message="Imported rows that can't be tied to a host wait here." /> : null}
      {leads.map((lead) => <CatchIndexRow key={`${lead.importId}:${lead.rowId}`} title={heldLeadTitle(lead)} titleVariant="body-small"
        subtitle={[missing[lead.reason] ?? salesImportRowProblem(lead.reason), heldLeadDetails(lead).city,
          salesImportName(lead.sourceId)].filter(Boolean).join(" · ")}
        onTap={() => onOpen(lead)} />)}
      {heldLeads.hasNextPage ? <CatchButton recipe="text" label="Show older leads"
        onPressed={heldLeads.isFetchingNextPage ? null : () => void heldLeads.fetchNextPage()} /> : null}
    </CatchSection>
  );
}

/** Completes or dismisses one lead. The server checks it as it checks an import row; a name alone never matches. */
export function SalesHeldLeadWorkspace({controller: c, isSaving: saving, lead, onClose}: {
  controller: HeldLeadController; isSaving: boolean; lead: SalesHeldLead; onClose: () => void;
}) {
  const [dismissing, setDismissing] = useState(false);
  const inputMode = saving ? "inactive" : "editable";
  const closeOnSave = (saved: boolean) => { if (saved) onClose(); };
  const reason = c.reason.trim();
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title={heldLeadTitle(lead)} subtitle="Leads to check"
      footer={dismissing ? <CatchButton fullWidth label="Dismiss this lead"
        onPressed={reason && reason.length <= reasonLimit && !saving ? () => void c.dismiss().then(closeOnSave) : null} /> :
        c.canAdd ? <CatchButton fullWidth label={c.outcome?.reason === "new_organizer" ? "Add this host" : "Add to the matching host"}
          onPressed={saving ? null : () => void c.add().then(closeOnSave)} /> :
          <CatchButton fullWidth label="Check these details"
            onPressed={c.canCheck && !saving && !c.preview.isFetching ? c.check : null} />}>
      <CatchStack gap={16}>
        {lead.cells.length ? <CatchSection title={`From ${salesImportName(lead.sourceId)}`}>
          <CatchMetaRow columns={2} entries={lead.cells.map((cell, index) =>
            ({label: cell.column || `Column ${index + 1}`, value: cell.value, wide: cell.value.length > 40}))} />
        </CatchSection> : null}
        {dismissing ? <>
          <CatchField recipe="input" title="Why dismiss it?" maxLines={2} value={c.reason} onChanged={c.setReason} inputMode={inputMode}
            helperText="The lead leaves this list. The import keeps its record of the row, and this reason." />
          {reason.length > reasonLimit ? <CatchText as="p" variant="body-small" tone="secondary" role="alert">
            Keep the reason under {reasonLimit} characters.</CatchText> : null}
          <CatchButton recipe="text" label="Keep this lead" onPressed={saving ? null : () => setDismissing(false)} />
        </> : <>
          <CatchText as="p" variant="body-small" tone="secondary">
            Add a city and an Instagram, site, email or phone. A name alone never matches a host.
          </CatchText>
          <CatchField recipe="input" title="Name" value={c.details.name} inputMode={inputMode}
            onChanged={(value) => c.setDetail("name", value)} />
          {(Object.keys(fieldTitles) as HeldLeadField[]).map((key) => <CatchField key={key} recipe="input" title={fieldTitles[key]}
            value={c.details[key]} inputMode={inputMode} onChanged={(value) => c.setDetail(key, value)} />)}
          {c.preview.isFetching ? <CatchText as="p" variant="body-small" tone="secondary" role="status">Checking…</CatchText> : null}
          {c.preview.isError ? <CatchNotice recipe="inline" tone="danger" title="These details could not be checked"
            body={salesErrorMessage(c.preview.error, "Nothing was added. Change a detail to check them again.")} /> : null}
          {c.candidates.length ? <CatchField recipe="select" title="Is it one of these hosts?" value={c.picked} inputMode={inputMode}
            onChanged={(value) => c.pickHost(value ?? "")} {...selectChoices([{value: "", label: "None of these"},
              ...c.candidates.map((host) => ({value: host.organizerId, label: [host.name, host.city].filter(Boolean).join(", ")}))])} /> : null}
          {c.outcome && !c.preview.isFetching ? <CatchNotice recipe="inline" tone={c.canAdd ? "success" : "warning"}
            body={outcomeText(c.outcome)} /> : null}
          <CatchButton recipe="text" label="Dismiss this lead" onPressed={saving ? null : () => setDismissing(true)} />
        </>}
      </CatchStack>
    </CatchSheet>
  );
}
