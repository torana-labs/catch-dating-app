import {
  CatchButton, CatchDock, CatchEmptyState, CatchField, CatchIndexRow, CatchMetaRow, CatchSection, CatchStack, CatchTable, CatchText,
  CatchWorkspaceHeader, type CatchTableColumn,
} from "@catch/web-ui";
import {useState} from "react";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {SalesApproval} from "../api/salesApprovalsRepository";
import type {SalesApprovalsController} from "../controllers/useSalesApprovalsController";
import {salesLinkText} from "../model/salesLinkText";
import {salesMessageText, salesRecipientLabel, salesRecipientText} from "./salesMessageText";
import {AdminLoadingRows} from "../../../shared/ui/AdminLoadingRows";

interface Row {
  key: string;
  message: {title: string; subtitle: string};
  to: string;
  written: string;
}

const columns: CatchTableColumn<Row>[] = [
  {key: "message", label: "Message", kind: "title"},
  {key: "to", label: "To", width: "220px"},
  {key: "written", label: "Written", width: "110px", sort: "asc", align: "end"},
];

/** The messages waiting for approval, oldest first. Loading, failing and being empty each look different. */
export function SalesApprovalsWorkspace({controller, selectedDraftId, onSelect}: {
  controller: SalesApprovalsController; selectedDraftId: string | null; onSelect: (draftId: string) => void;
}) {
  const {approvals, rows, moreWaiting} = controller;
  if (approvals.isError && !approvals.data) {
    return <CatchEmptyState title="Messages could not be loaded" message="Nothing was approved or sent back."
      actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={() => void approvals.refetch()} />} />;
  }
  if (!approvals.data) return <AdminLoadingRows label="Loading messages" />;
  if (!rows.length) {
    return <CatchEmptyState kind="done" title="Nothing to approve" message="New messages wait here until someone approves them." />;
  }
  return <>
    <CatchTable columns={columns} label="Messages to approve" rowKey="key" density="compact" selectedKey={selectedDraftId}
      onRowPressed={(row) => onSelect(row.key)} rows={rows.map((card) => ({key: card.draftId,
        message: {title: card.organizerName, subtitle: card.sendText.split("\n")[0] ?? ""},
        to: salesRecipientText(card.channel, card.recipient), written: shortDateLabel(card.createdAt)}))} />
    {moreWaiting ? <CatchText as="p" variant="body-small" tone="secondary">
      These are the oldest. More open here as you decide.</CatchText> : null}
  </>;
}

/** One message: the exact words, who gets them and what they rest on, then approve, edit or send back. */
export function SalesApprovalWorkspace({card, controller, onClose, onSelect}: {
  card: SalesApproval; controller: SalesApprovalsController; onClose: () => void;
  onSelect: (draftId: string) => void;
}) {
  const [reason, setReason] = useState("");
  const [words, setWords] = useState<{subject: string; text: string} | null>(null);
  const {isSaving, next, position, waiting} = controller;
  const sources = card.evidence.flatMap(({claim, sources: found}) => found.map((source) => ({claim, ...source})));
  const to = salesRecipientLabel(card.channel, card.recipient);
  const link = salesLinkText(card.link, card.linkNotice);
  const changed = words !== null && words.text.trim() !== "" &&
    (words.text !== card.text || (card.channel === "email" && words.subject.trim() !== (card.subject ?? "")));
  const save = async () => {
    if (words && await controller.edit(card, {subject: words.subject.trim() || null, text: words.text})) setWords(null);
  };
  const move = (label: string, draftId: string | null | undefined) =>
    draftId ? {label, onPressed: () => onSelect(draftId)} : {label};
  return <>
    <CatchWorkspaceHeader title={card.organizerName} back={{label: "Back to messages", onPressed: onClose, close: true}}
      {...(position ? {position: {label: `${position.index} of ${position.of}`, previous: move("Previous message", position.previous),
        next: move("Next message", position.next)}} : {})} />
    <>
      {card.problem ? <CatchText as="p" variant="body" role="alert">{`This can't be approved now. ${card.problem}`}</CatchText> : null}
      <CatchMetaRow columns={2} entries={[
        {label: "To", value: to, wide: true},
        {label: "Kind", value: card.purpose === "follow_up" ? "Follow-up" : "First message"},
        {label: "Person", value: card.contactName ?? "Not named"},
        {label: "Host", value: `${card.organizerName} in Hosts`, href: `/sales/hosts/${encodeURIComponent(card.organizerId)}`, wide: true},
        ...(link ? [{label: "Tracked link", value: link, wide: true}] : []),
        ...(card.edited ? [{label: "Words", value: "Edited since they were drafted", wide: true}] : []),
      ]} />
      {words ? (
        <CatchSection title="Edit the message" dividers="none">
          <CatchStack gap={12}>
            {card.channel === "email" ? <CatchField recipe="input" title="Subject" maxLength={160} value={words.subject}
              onChanged={(subject) => setWords({...words, subject})} /> : null}
            <CatchField recipe="input" title="Message" maxLines={10} maxLength={2000} value={words.text}
              onChanged={(text) => setWords({...words, text})}
              helperText={card.sendText !== card.text ? "Its link is added after these words." : undefined} />
          </CatchStack>
        </CatchSection>
      ) : (
        <CatchSection title="The message" dividers="none">
          <CatchStack gap={12}>
            {card.subject ? <CatchText as="p" variant="body-small" tone="secondary">Subject: {card.subject}</CatchText> : null}
            {salesMessageText(card.sendText)}
          </CatchStack>
        </CatchSection>
      )}
      <CatchSection title="What it rests on" count={sources.length} empty={<CatchEmptyState title="No evidence is linked" />}>
        {sources.map((source, index) => <CatchIndexRow key={`${source.sourceRef}:${index}`} density="regular" title={source.claim} wrap
          body={source.excerpt && source.excerpt !== source.claim ? source.excerpt : undefined}
          meta={`${source.sourceRef} · seen ${shortDateLabel(source.observedAt)}`}
          trailing={/^https?:\/\//u.test(source.sourceRef) ?
            <CatchButton label="Open" semanticsLabel={`Open the source for ${source.claim}`} variant="secondary" size="sm" href={source.sourceRef} newTab onPressed={() => undefined} /> : undefined} />)}
      </CatchSection>
    </>
    {words ? (
      <CatchDock recipe="pane" primary={{label: "Save", isLoading: isSaving, onPressed: changed ? () => void save() : null}}
        secondary={{label: "Cancel", onPressed: () => setWords(null)}} next="It still needs approving after this" />
    ) : (
      <CatchDock recipe="pane"
        note={{label: "To send it back, say why", placeholder: "Mention their next event", value: reason, onChanged: setReason}}
        danger={{label: "Send back", isLoading: isSaving, onPressed: reason.trim() ? () => void controller.reject(card, reason.trim()) : null}}
        secondary={{label: "Edit", onPressed: isSaving ? null : () => setWords({subject: card.subject ?? "", text: card.text})}}
        primary={{label: "Approve", isLoading: isSaving, onPressed: card.problem ? null : () => void controller.approve(card)}}
        next={next ? `Then ${next.organizerName} · ${waiting - 1} left` : "This is the last one"} />
    )}
  </>;
}
