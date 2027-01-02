import {CatchButton, CatchEmptyState, CatchField, CatchLinkRow, CatchFactRow, CatchSection, CatchSheet, CatchStack, CatchText, CatchPersonRow} from "@catch/web-ui";
import {useState} from "react";
import type {SalesAccountDetail, SalesDuplicateDecision} from "../model/salesTypes";
import {useSalesHostSearch} from "../controllers/useSalesHostSearch";

export interface SalesHostDuplicateModel {
  /** Decides on the version the person read; a newer one comes back as an error to reload. */
  settleDuplicate: (expectedRevision: number, otherOrganizerId: string, decision: SalesDuplicateDecision, reason: string) => Promise<boolean>;
  isSaving: boolean;
}

interface Host {organizerId: string; name: string}
const hostPath = (organizerId: string) => `/sales/hosts/${encodeURIComponent(organizerId)}`;

/** Two records of one organizer: what this host says about it on every tab, and the sheet that merges it. */
export function SalesHostDuplicateWorkspace({host, isMerging, model, onMerge, onClose}: {
  host: SalesAccountDetail; model: SalesHostDuplicateModel; isMerging: boolean; onMerge: () => void; onClose: () => void;
}) {
  return <>
    <DuplicateNotice host={host} model={model} onMerge={onMerge} />
    {isMerging ? <MergeSheet host={host} model={model} onClose={onClose} /> : null}
  </>;
}

/** A suspicion to settle, or a merge already made. Draws nothing for most hosts. */
function DuplicateNotice({host, model, onMerge}: {
  host: SalesAccountDetail; model: SalesHostDuplicateModel; onMerge: () => void;
}) {
  const {account, duplicate, organizerSummary: {name}} = host;
  const into = duplicate?.mergedInto;
  const other = duplicate?.mayRepeat;
  if (into) {
    return <CatchSection title="Merged">
      <CatchPersonRow name={into.name} square support={`${name} is archived. This is the host that was kept.`}
        action={{label: "Open", href: hostPath(into.organizerId), semanticLabel: `Open ${into.name}`}}
        secondAction={{label: "Undo the merge", onPressed: model.isSaving ? null :
          () => void model.settleDuplicate(account.revision, into.organizerId, "undo", "Merge undone.")}} />
    </CatchSection>;
  }
  if (!other) return null;
  return <CatchSection title="Same organizer?" dividers="none">
    <CatchPersonRow name={other.name} square support={`${name} may be a second record of this host.`}
      action={{label: "Open", href: hostPath(other.organizerId), newTab: true, semanticLabel: `Open ${other.name}`}} />
    <CatchStack gap={8} direction="row">
      <CatchButton label="Merge" size="sm" variant="secondary" onPressed={model.isSaving ? null : onMerge} />
      <CatchButton label="Not the same" variant="secondary" size="sm" onPressed={model.isSaving ? null :
        () => void model.settleDuplicate(account.revision, other.organizerId, "different", "Compared, and they are different organizers.")} />
    </CatchStack>
  </CatchSection>;
}

/** Merges this host into another one: pick it, say why, and this one is archived. */
function MergeSheet({host, model, onClose}: {
  host: SalesAccountDetail; model: SalesHostDuplicateModel; onClose: () => void;
}) {
  const {account, organizerSummary: {name}} = host;
  const [opened] = useState(account.revision);
  const [kept, setKept] = useState<Host | null>(host.duplicate?.mayRepeat ?? null);
  const [text, setText] = useState("");
  const [reason, setReason] = useState("");
  const search = useSalesHostSearch(text, account.organizerId);
  const merge = async () => {
    if (kept && await model.settleDuplicate(opened, kept.organizerId, "merge", reason.trim())) onClose();
  };
  return (
    <CatchSheet open onClose={onClose} title="Merge into another host" subtitle={name}
      footer={<CatchButton fullWidth label={kept ? `Merge into ${kept.name}` : "Merge"}
        onPressed={kept && reason.trim() && !model.isSaving ? () => void merge() : null} />}>
      <CatchStack gap={16}>
        <CatchText as="p" variant="body-small" tone="secondary">
          {name} is archived and the other host is kept. Messages sent to either count for both, so nobody is written to twice.
          Nothing is deleted. You can undo it, but a hold copied to the other host stays.
        </CatchText>
        {kept ? <CatchFactRow label={kept.name} support="The host to keep" action={{label: "Change", onPressed: () => setKept(null), semanticLabel: "Choose another host"}} /> : <>
          <CatchField recipe="input" title="Host to keep" inputHint="Name or city" value={text} onChanged={setText} />
          {search.isFailed ? <CatchText as="p" variant="body-small" role="alert">Hosts could not be searched. Try again.</CatchText> :
            search.enabled && !search.isLoading && !search.hosts.length ? <CatchEmptyState title="No other host matches" /> :
              search.hosts.map((row) => <CatchLinkRow key={row.organizerId} title={row.name} support={row.city ?? undefined} onTap={() => setKept({organizerId: row.organizerId, name: row.name})} />)}
        </>}
        <CatchField recipe="input" title="Why they are the same" maxLines={2} maxLength={500} value={reason} onChanged={setReason} />
      </CatchStack>
    </CatchSheet>
  );
}
