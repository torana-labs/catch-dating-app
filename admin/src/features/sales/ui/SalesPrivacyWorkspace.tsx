import {CatchButton, CatchCheckboxInput, CatchEmptyState, CatchErrorState, CatchField, CatchStack, CatchSection, CatchText, CatchFilePickerButton, CatchSkeleton} from "@catch/web-ui";
import {useEffect, useRef, useState} from "react";
import {dataMode} from "../../../shared/api/dataMode";
import type {PrivacyApi, PrivacyBlocker} from "../model/salesPrivacyTypes";
import {useSalesPrivacyController} from
  "../controllers/useSalesPrivacyController";

function blockerLabel(code: string): string {
  const known: Record<string, string> = {
    external_exports_unverified: "Files already exported. Check them by hand",
    upstream_intake_unverified: "The first records they came in with. Check them by hand",
    product_forms_untouched: "Their organizer page and forms stay as they are",
    assistant_shared_client_scope_unverified: "An assistant that can see several hosts. Check it by hand",
    assistant_budget_metadata_unverified: "The list of what assistants did. Check it by hand",
    assistant_scope_retirement_required: "An assistant that still has access to this host",
    mixed_assistant_scope: "An assistant with access to this host and others",
    assistant_receipt_unattributed: "Something an assistant did that we can't tie to one host",
    mixed_organizers: "A record about more than one host",
    unattributed_record: "A record that doesn't say which host it is about",
    scan_overflow: "We couldn't look through everything",
    inventory_overflow: "There are more records than one list can hold",
    link_opens_remaining: "Some link opens are left for another round after this one",
  };
  return known[code] ?? "Something else to check by hand";
}
function Blockers({rows}: {rows: PrivacyBlocker[]}) {
  const grouped = [...new Set(rows.map((row) => blockerLabel(row.code)))];
  return grouped.length ? <CatchStack gap={8} role="list">{grouped.map((label) =>
    <CatchText as="p" key={label} role="listitem" variant="body-small">{label}</CatchText>)}</CatchStack> : <CatchText tone="secondary" as="p" variant="body-small">Nothing is left to check by hand.</CatchText>;
}

/** An owner may mount this for a selected host or as a Settings lookup. */
export function renderSalesPrivacyWorkspace({actorUid, isAdminOwner,
  organizerId, organizerName, api}: {actorUid: string;
  isAdminOwner: boolean; organizerId: string; organizerName?: string;
  api?: PrivacyApi}) {
  if (!isAdminOwner) return null;
  if (dataMode() === "sample") return <CatchEmptyState icon="locked" title="Delete what Sales holds"
    message="This works only with real records, and only for the owner. Sample hosts can't be closed or deleted." />;
  return <OwnerPrivacyCase key={`${actorUid}:${organizerId}`} actorUid={actorUid}
    organizerId={organizerId} organizerName={organizerName ?? "this organizer"} api={api} />;
}

function OwnerPrivacyCase({actorUid, organizerId, organizerName, api}: {
  actorUid: string; organizerId: string; organizerName: string;
  api?: PrivacyApi;
}) {
  const c = useSalesPrivacyController({actorUid, organizerId, api});
  const [reason, setReason] = useState("");
  const [confirm, setConfirm] = useState("");
  const [policyReference, setPolicyReference] = useState("");
  const [policyHash, setPolicyHash] = useState("");
  const [policyFile, setPolicyFile] = useState("");
  const [policyUnreadable, setPolicyUnreadable] = useState(false);
  const [hashingBusy, setHashingBusy] = useState(false);
  const [financeReason, setFinanceReason] = useState("");
  const [auditReason, setAuditReason] = useState("");
  const [reviewedPlanKey, setReviewedPlanKey] = useState<string | null>(null);
  const [policyEditRevision, setPolicyEditRevision] = useState<number | null>(null);
  const fileSelectionEpoch = useRef(0);
  const referenceAutoFilled = useRef(true);
  const lastConfirmedPolicySaveId = useRef<string | null>(null);
  const ownerCase = c.caseQuery.data;
  const plan = ownerCase?.plan;
  const planKey = plan ? `${plan.planId}:${plan.cursor}` : "";
  const canEdit = !c.busy && !c.pending;
  function resetPolicyDraft(revision: number | null) {
    fileSelectionEpoch.current += 1;
    referenceAutoFilled.current = true;
    setHashingBusy(false);
    setPolicyReference(""); setPolicyHash(""); setPolicyFile("");
    setFinanceReason(""); setAuditReason("");
    setPolicyEditRevision(revision);
  }
  useEffect(() => () => {fileSelectionEpoch.current += 1;}, []);
  useEffect(() => {
    if (!c.confirmedPolicySaveId ||
        c.confirmedPolicySaveId === lastConfirmedPolicySaveId.current) return;
    lastConfirmedPolicySaveId.current = c.confirmedPolicySaveId;
    resetPolicyDraft(null);
  }, [c.confirmedPolicySaveId]);
  function touchPolicy() {
    if (policyEditRevision === null) {
      setPolicyEditRevision(ownerCase?.policy?.revision ?? 0);
    }
  }
  async function readPolicyFile(file: File | undefined) {
    if (!file) return;
    touchPolicy();
    const epoch = ++fileSelectionEpoch.current;
    setPolicyHash(""); setPolicyFile(""); setPolicyUnreadable(false); setHashingBusy(true);
    try {
      const bytes = await file.arrayBuffer();
      if (epoch !== fileSelectionEpoch.current) return;
      const digest = await crypto.subtle.digest("SHA-256", bytes);
      if (epoch !== fileSelectionEpoch.current) return;
      setPolicyHash([...new Uint8Array(digest)].map((n) =>
        n.toString(16).padStart(2, "0")).join(""));
      setPolicyFile(file.name);
      if (referenceAutoFilled.current) setPolicyReference(file.name);
    } catch {
      if (epoch === fileSelectionEpoch.current) {
        setPolicyUnreadable(true);
      }
    } finally {
      if (epoch === fileSelectionEpoch.current) setHashingBusy(false);
    }
  }
  async function discardAndReviewCurrentPolicy() {
    if (!canEdit) return;
    const current = await c.reviewCurrentPolicy();
    if (current) resetPolicyDraft(current.revision);
  }
  function submitPolicy() {
    if (!policyHash || hashingBusy) return;
    void c.reviewPolicy({expectedRevision: policyEditRevision ??
      ownerCase?.policy?.revision ?? 0,
      sourceReference: policyReference.trim(), sourceHash: policyHash,
      financeReason: financeReason.trim(), auditReason: auditReason.trim()});
  }
  return <CatchSection title={`Delete what Sales holds on ${organizerName}`} dividers="none">
    <CatchStack gap={28}>
      <CatchText tone="secondary" as="p" variant="body-small">First close this host in Sales, then delete the private records in small steps. Their organizer page, forms, payment records, the log of who did what, exported files and copies elsewhere are not deleted here.</CatchText>
      {c.caseQuery.isPending ? <CatchSkeleton label="Loading where this stands" shape="rows" /> : null}
      {c.caseQuery.isError ? <CatchErrorState mode="inline" title="Where this stands could not be loaded"
        onRetry={() => void c.caseQuery.refetch()} /> : null}
      {c.error ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">{c.error}</CatchText> : null}
      {c.notice ? <CatchText tone="secondary" as="p" variant="body-small" role="status">{c.notice}</CatchText> : null}
      {c.pending ? <CatchStack gap={8}>
        <CatchText as="p" variant="body-small" role="alert">We couldn't confirm that it worked.</CatchText>
        <CatchButton label="Send it again" variant="secondary" onPressed={c.busy ? null : () => void c.retryPending()} />
      </CatchStack> : null}
      {ownerCase && !ownerCase.restricted ? <CatchSection title="1. Close this host in Sales" dividers="none">
        <CatchStack gap={12}>
          <CatchText tone="secondary" as="p" variant="body-small">Nobody can read or change their private Sales records after this, and it can't be undone. Their public page and who owns it stay as they are.</CatchText>
          <CatchField recipe="input" title="Why" maxLines={3} value={reason} onChanged={setReason} required maxLength={500}
            inputMode={!canEdit ? "inactive" : "editable"} />
          <CatchField recipe="input" title={`Type “${organizerName}” to confirm`} value={confirm} onChanged={setConfirm} required
            inputMode={!canEdit ? "inactive" : "editable"} />
          <CatchButton label="Close this host in Sales"
            onPressed={!canEdit || confirm !== organizerName || !reason.trim() ? null : () => void c.restrict(reason.trim())} />
        </CatchStack>
      </CatchSection> : null}
      {ownerCase?.restricted ? <CatchText tone="secondary" as="p" variant="body-small" role="status">This host is closed in Sales. {ownerCase.restriction?.status ===
          "internal_processed_with_unresolved" ?
          "The records are deleted; some things are left to check by hand" :
          ownerCase.restriction?.status === "processing" ?
            "We are still deleting their records" : "Nothing is deleted yet"}.</CatchText> : null}
      {ownerCase?.restricted ? <>
        <CatchSection title="2. Say what we must keep" dividers="none">
          <CatchStack gap={12}>
            {ownerCase.policy ? <CatchText tone="secondary" as="p" variant="body-small">The rules we follow: {ownerCase.policy.sourceReference}
              . Payment records and the log of who did what are kept.</CatchText> : <CatchText tone="secondary" as="p" variant="body-small">The owner hasn't said yet what we must keep. Nothing can be deleted until then.</CatchText>}
            {c.policyConflict ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">Someone changed this while you were writing. Your words are still here, but they can't be saved. Load the latest to start again.</CatchText> : null}
            {(policyEditRevision !== null || c.policyConflict) ? <CatchButton label="Throw away what I wrote and load the latest" variant="secondary"
              onPressed={!canEdit || c.caseQuery.isFetching ? null : () => void discardAndReviewCurrentPolicy()} /> : null}
            <CatchField recipe="input" title="Name of the document with the rules" value={policyReference}
              onChanged={(value) => {
                touchPolicy(); referenceAutoFilled.current = !value.trim();
                setPolicyReference(value);
              }}
              required maxLength={240} inputMode={!canEdit ? "inactive" : "editable"} />
            <CatchFilePickerButton label="Choose the document" size="sm"
              onChanged={canEdit ? (file) => void readPolicyFile(file ?? undefined) : null} />
            <CatchText tone="secondary" as="p" variant="body-small">{hashingBusy ? "Reading the document…" :
              policyUnreadable ? "This document could not be read. Choose it again." :
              policyFile ? `${policyFile}. It stays on your computer; we keep only a fingerprint of it.` :
              "It stays on your computer. We keep only a fingerprint, to know which version you used."}</CatchText>
            <CatchField recipe="input" title="Why we keep the payment records" maxLines={2} value={financeReason}
              onChanged={(value) => {touchPolicy(); setFinanceReason(value);}}
              required maxLength={500} inputMode={!canEdit ? "inactive" : "editable"} />
            <CatchField recipe="input" title="Why we keep the log of who did what" maxLines={2} value={auditReason}
              onChanged={(value) => {touchPolicy(); setAuditReason(value);}}
              required maxLength={500} inputMode={!canEdit ? "inactive" : "editable"} />
            <CatchButton label="Save what we keep" variant="secondary"
              onPressed={!canEdit || hashingBusy || c.policyConflict || !policyHash || !policyReference.trim() || !financeReason.trim() ||
                !auditReason.trim() ? null : submitPolicy} />
          </CatchStack>
        </CatchSection>
        <CatchSection title="3. Look at what would be deleted" dividers="none">
          <CatchStack gap={12}>
            <CatchButton label={c.previewBusy ? "Looking…" : "Show what would be deleted"} variant="secondary"
              onPressed={!canEdit || !ownerCase.policy || c.previewBusy ? null : () => void c.loadPreview()} />
            {c.preview ? <>
              <CatchText tone="secondary" as="p" variant="body-small" role="status">We found {c.preview.counts.deletable}
                {" "}private records to delete,
                {" "}{c.preview.counts.retained} to keep and {c.preview.counts.unresolved} things to check by hand.</CatchText>
              <Blockers rows={c.preview.blockers} />
              {c.preview.overflow ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">There are more records than one list can hold, so nothing can be deleted from here. Ask an engineer.</CatchText> :
                plan?.inventoryHash === c.preview.inventoryHash &&
                plan.policyHash === c.preview.policyHash ?
                  <CatchText tone="secondary" as="p" variant="body-small" role="status">You already approved this list. Carry on below, where it stopped.</CatchText> :
                <CatchButton label={plan ? "Use this list instead of the old one" : "Use this list"} variant="secondary"
                  onPressed={!canEdit || c.preview.counts.deletable + c.preview.counts.retained === 0 ? null : () => {
                    setReviewedPlanKey(null); void c.reviewPlan();
                  }} />}
            </> : null}
          </CatchStack>
        </CatchSection>
        {plan ? <CatchSection title="4. Delete them, a few at a time" dividers="none">
          <CatchStack gap={12}>
            <CatchText tone="secondary" as="p" variant="body-small">{plan.cursor} of {plan.itemCount} private records done.
              {" "}{plan.retainedCount} are kept, and {plan.unresolvedCount} things are left to check by hand.</CatchText>
            <Blockers rows={plan.blockers} />
            {plan.cursor < plan.itemCount ? <>
              <CatchCheckboxInput value={reviewedPlanKey === planKey}
                onChanged={canEdit ? (checked) => setReviewedPlanKey(checked ? planKey : null) : null}
                label="I checked this list. I know that some records are kept, and that copies may exist elsewhere." />
              <CatchButton label="Go on with the next records, 20 at most"
                onPressed={!canEdit || reviewedPlanKey !== planKey ? null : () => {setReviewedPlanKey(null); void c.applyBatch();}} />
            </> : <CatchText tone="secondary" as="p" variant="body-small" role="status">The private records on this list are deleted. Payment records, the log, assistants and copies elsewhere still need checking by hand.</CatchText>}
          </CatchStack>
        </CatchSection> : null}
      </> : null}
    </CatchStack>
  </CatchSection>;
}
