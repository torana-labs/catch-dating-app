import {
  CatchButton, CatchDock, CatchEmptyState, CatchField, CatchIndexRow, CatchMetaRow, CatchSection, CatchSkeleton, CatchTable, CatchText,
  CatchWorkspaceHeader, type CatchTableColumn,
} from "@catch/web-ui";
import {useState} from "react";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {SalesProposal} from "../api/salesProposalsRepository";
import {evidenceClaimLabels} from "../model/salesLabels";
import type {SalesProposalsController} from "../controllers/useSalesProposalsController";
import {salesMessageText, salesRecipientLabel, salesRecipientText} from "./salesMessageText";

interface Row {
  key: string;
  message: {title: string; subtitle: string};
  to: string;
  written: string;
}

const columns: CatchTableColumn<Row>[] = [
  {key: "message", label: "New host", kind: "title"},
  {key: "to", label: "To", width: "220px"},
  {key: "written", label: "Written", width: "110px", sort: "asc", align: "end"},
];

/** New hosts and their first messages, oldest first. Nothing waiting draws nothing. */
export function SalesProposalsWorkspace({controller, selectedId, onSelect}: {
  controller: SalesProposalsController; selectedId: string | null; onSelect: (proposalId: string) => void;
}) {
  const {moreWaiting, proposals, rows} = controller;
  if (proposals.isError && !proposals.data) {
    return <CatchEmptyState title="New hosts could not be loaded" message="Nothing was approved or sent back."
      actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={() => void proposals.refetch()} />} />;
  }
  if (proposals.isPending) return <CatchSkeleton label="Loading new hosts" shape="rows" />;
  if (!rows.length) return null;
  return <>
    <CatchTable columns={columns} label="New hosts to approve" rowKey="key" density="compact" selectedKey={selectedId}
      onRowPressed={(row) => onSelect(row.key)} rows={rows.map((card) => ({key: card.proposalId,
        message: {title: card.organizerName, subtitle: card.observation},
        to: salesRecipientText("instagram_dm", card.recipient), written: shortDateLabel(card.createdAt)}))} />
    {moreWaiting ? <CatchText as="p" variant="body-small" tone="secondary">
      These are the oldest. More open here as you decide.</CatchText> : null}
  </>;
}

const confidenceLabels = {high: "Sure", medium: "Fairly sure", low: "Unsure"} as const;

/** One new host: who gets the message, its exact words and the evidence, then one decision on all of it. */
export function SalesProposalWorkspace({card, controller, onClose, onSelect}: {
  card: SalesProposal; controller: SalesProposalsController; onClose: () => void; onSelect: (proposalId: string) => void;
}) {
  const [reason, setReason] = useState("");
  const [opening, setOpening] = useState<string | null>(null);
  const {canDecide, isSaving, next, position, waiting} = controller;
  const changed = opening !== null && opening.trim() !== "" && opening.trim() !== card.observation;
  const save = async () => {
    if (opening !== null && await controller.edit(card, opening.trim())) setOpening(null);
  };
  const move = (label: string, proposalId: string | null | undefined) =>
    proposalId ? {label, onPressed: () => onSelect(proposalId)} : {label};
  const blocked = card.problems.length > 0;
  return <>
    <CatchWorkspaceHeader title={card.organizerName} back={{label: "Back to messages", onPressed: onClose, close: true}}
      {...(position ? {position: {label: `${position.index} of ${position.of}`, previous: move("Previous host", position.previous),
        next: move("Next host", position.next)}} : {})} />
    <>
      {blocked ? <CatchSection title="This can't be approved now" dividers="none">
        {card.problems.map((problem) => <CatchText key={problem} as="p" variant="body" role="alert">{problem}</CatchText>)}
      </CatchSection> : null}
      {card.started ? <CatchText as="p" variant="body">An approval stopped partway. Approving again picks up where it left off.</CatchText> : null}
      <CatchMetaRow columns={2} entries={[
        {label: "To", value: `${salesRecipientLabel("instagram_dm", card.recipient)}${card.addsHandle ? ", saved on the host when you approve" : ""}`, wide: true},
        ...(card.replacesHandle ? [{label: "Replaces", value: `@${card.replacesHandle}, the handle saved now. Approving corrects it.`, wide: true}] : []),
        {label: "Person", value: `${card.person.name}, ${card.person.role}`},
        {label: "City", value: card.city ?? "Not set"},
        {label: "Host", value: `${card.organizerName} in Hosts`, href: `/sales/hosts/${encodeURIComponent(card.organizerId)}`, wide: true},
      ]} />
      <CatchSection title="The message" dividers="none">
        {opening === null ? salesMessageText(card.text) :
          <CatchField recipe="input" title="Opening line" maxLines={5} maxLength={500} value={opening} onChanged={setOpening}
            helperText="The rest comes from your templates." />}
      </CatchSection>
      <CatchSection title="Evidence" count={card.evidence.length} note="Approving accepts it">
        {card.evidence.map((row, index) => <CatchIndexRow key={`${row.sourceRef}:${index}`} density="regular" wrap
          title={row.excerpt ?? evidenceClaimLabels[row.claimKey]}
          body={[evidenceClaimLabels[row.claimKey], confidenceLabels[row.confidence], row.inferred ? "Inferred" : null,
            row.supports ? "Behind the opening line" : null, row.accepted ? "Already accepted" : null].filter(Boolean).join(" · ")}
          meta={`${row.sourceRef} · seen ${shortDateLabel(row.observedAt)}`}
          trailing={/^https?:\/\//u.test(row.sourceRef) ?
            <CatchButton label="Open" semanticsLabel={`Open source ${index + 1}`} variant="secondary" size="sm" href={row.sourceRef} newTab onPressed={() => undefined} /> : undefined} />)}
      </CatchSection>
    </>
    {!canDecide ? <CatchText as="p" variant="body-small" tone="secondary">Only the owner can approve a new host.</CatchText> :
      opening !== null ? (
        <CatchDock recipe="pane" primary={{label: "Save", isLoading: isSaving, onPressed: changed ? () => void save() : null}}
          secondary={{label: "Cancel", onPressed: () => setOpening(null)}} next="It still needs approving after this" />
      ) : (
        <CatchDock recipe="pane"
          note={{label: "To send it back, say why", placeholder: "Mention their next event", value: reason, onChanged: setReason}}
          danger={{label: "Send back", isLoading: isSaving, onPressed: reason.trim() ? () => void controller.reject(card, reason.trim()) : null}}
          secondary={{label: "Edit", onPressed: isSaving ? null : () => setOpening(card.observation)}}
          primary={{label: "Approve", isLoading: isSaving, onPressed: blocked ? null : () => void controller.approve(card)}}
          next={next ? `Then ${next.organizerName} · ${waiting - 1} left` : "This is the last one"} />
      )}
  </>;
}
