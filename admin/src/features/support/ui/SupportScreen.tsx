import {brand} from "@catch/brand";
import {
  CatchButton,
  CatchEmptyState,
  CatchField,
  CatchStack,
  CatchIndexRow,
  CatchPaneLayout,
  CatchTable,
  CatchText,
  CatchWorkspaceHeader,
  type CatchTableColumn,
} from "@catch/web-ui";
import {useState} from "react";
import type {
  SavedReply,
  SupportDetail,
  SupportSummary,
  SupportView,
} from "../api/supportInboxRepository";
import {
  supportDeliveryLabel,
  supportFromLabel,
  supportMessageAuthor,
  supportReplyHelp,
  supportWaitingLabel,
  supportWaitingTone,
} from "../model/supportLabels";
import type {SupportInboxController} from
  "../controllers/useSupportInboxController";
import {
  adMatchingStatusLabel,
  type AdMatchingOptOutController,
} from "../controllers/useAdMatchingOptOutController";

interface SupportRow {
  key: string;
  conversation: {title: string; subtitle: string};
  from: {label: string; tone: "neutral"};
  waiting: {text: string; tone?: "warning"};
}

const columns: CatchTableColumn<SupportRow>[] = [
  {key: "conversation", label: "Conversation", kind: "title"},
  {key: "from", label: "From", kind: "badge", width: "110px"},
  {key: "waiting", label: "Waiting", width: "110px", sort: "desc",
    align: "end"},
];

const channelLabel: Record<SupportSummary["channel"], string> = {
  whatsapp: "WhatsApp", instagram: "Instagram", email: "email",
};

function row(item: SupportSummary, nowMs: number): SupportRow {
  const tone = supportWaitingTone(item.waitingSinceMillis, nowMs);
  return {
    key: item.conversationId,
    conversation: {title: item.subject,
      subtitle: `${item.displayName ?? item.contactLabel} · ` +
        channelLabel[item.channel]},
    from: {label: supportFromLabel(item), tone: "neutral"},
    waiting: {text: supportWaitingLabel(item.waitingSinceMillis, nowMs) ??
      "—", ...(tone ? {tone} : {})},
  };
}

/**
 * Support (board AdminSupport): guest and organizer conversations from
 * WhatsApp, Instagram and logged email, longest waiting first, with the
 * conversation beside them. A WhatsApp reply is sent from Catch's number
 * inside the 24-hour window when sending is on; any other reply is recorded
 * here. The WhatsApp reply trial stays one link away.
 */
export function SupportScreen({
  adMatching,
  detailOpen,
  inbox,
  nowMs,
  onOpenTrial,
  onSelect,
  userUid,
}: {
  /** Records a person's request to stop ad matching. */
  adMatching: AdMatchingOptOutController;
  /** The URL names a conversation; on narrow screens it replaces the list. */
  detailOpen: boolean;
  inbox: SupportInboxController;
  nowMs: number;
  onOpenTrial: () => void;
  onSelect: (conversationId: string) => void;
  userUid: string | null;
}) {
  const counts = inbox.counts;
  const rows = inbox.items.map((item) => row(item, nowMs));
  const audiences = [
    {value: null, label: "All"}, {value: "guest" as const, label: "Guests"},
    {value: "organizer" as const, label: "Organizers"},
  ];
  return (
    <CatchPaneLayout
      detail={inbox.detail ? (
        <ConversationDetail adMatching={adMatching} detail={inbox.detail}
          inbox={inbox} nowMs={nowMs} userUid={userUid} />
      ) : inbox.detailState === "error" ? (
        <CatchEmptyState title="This conversation could not be loaded"
          actions={<CatchButton label="Try again" onPressed={inbox.retryDetail}
            size="sm" variant="secondary" />} />
      ) : undefined}
      detailOpen={detailOpen && (inbox.detail !== null || inbox.detailState === "error")}
      main={
        <>
          <CatchWorkspaceHeader
            actions={<CatchButton label="WhatsApp reply trial"
              onPressed={onOpenTrial} size="sm" variant="secondary" />}
            count={counts?.open}
            filters={{chips: audiences.map((chip) => ({label: chip.label,
              selected: inbox.audience === chip.value,
              onPressed: () => inbox.setAudience(chip.value)}))}}
            note="replies within 4 hours"
            title="Support"
            views={{
              items: [
                {value: "open", label: "Open", count: counts?.open},
                {value: "mine", label: "Mine", count: counts?.mine},
                {value: "waitingOnThem", label: "Waiting on them",
                  count: counts?.waitingOnThem},
                {value: "closed", label: "Closed"},
              ],
              value: inbox.view,
              onChanged: (value) => inbox.setView(value as SupportView),
            }}
          />
          {rows.length === 0 ? (
            <CatchText as="p" tone="secondary" variant="body-small">
              {inbox.loadState === "loading" ? "Loading conversations" :
                inbox.loadState === "error" ? "Conversations couldn't be loaded." :
                "No one is waiting."}
            </CatchText>
          ) : (
            <CatchTable
              columns={columns}
              density="compact"
              label="Support conversations"
              onRowPressed={(selected) => onSelect(selected.key)}
              rows={rows}
              selectedKey={inbox.selectedId}
            />
          )}
        </>
      }
      pattern="queue"
    />
  );
}

function Fact({label, value, tone}: {label: string; value: string;
  tone?: "warning"}) {
  return (
    <CatchIndexRow title={label} titleVariant="body-small"
      trailing={<CatchText as="span" tone={tone ?? "primary"}
        variant="label-action">{value}</CatchText>} />
  );
}

const linkKinds: Record<SupportDetail["conversation"]["links"][number][
  "kind"], string> = {
  booking: "Booking", payment: "Money issue", safetyCase: "Safety case",
};

function timeLabel(ms: number): string {
  return new Date(ms).toLocaleString("en-GB", {day: "numeric",
    month: "short", hour: "numeric", minute: "2-digit",
    timeZone: "Asia/Kolkata"});
}

function ConversationDetail({
  adMatching,
  detail,
  inbox,
  nowMs,
  userUid,
}: {
  adMatching: AdMatchingOptOutController;
  detail: SupportDetail;
  inbox: SupportInboxController;
  nowMs: number;
  userUid: string | null;
}) {
  const [text, setText] = useState("");
  const [savedReply, setSavedReply] = useState<SavedReply | null>(null);
  const conversation = detail.conversation;
  const name = conversation.displayName ?? conversation.contactLabel;
  const waiting = supportWaitingLabel(conversation.waitingSinceMillis, nowMs);
  const busy = inbox.isSaving;
  const replyState = conversation.reply ?? null;
  const sending = replyState?.mode === "send";
  const canSend = sending && replyState?.canSend === true;
  const send = async (kind: "send" | "reply" | "note") => {
    const savedReplyId = savedReply?.replyId ?? null;
    const done = kind === "send" ? await inbox.sendReply(text, savedReplyId) :
      kind === "reply" ? await inbox.reply(text, savedReplyId) :
        await inbox.addNote(text);
    if (done) {
      setText("");
      setSavedReply(null);
    }
  };
  return (
    <>
      <CatchWorkspaceHeader kicker="Support" title={conversation.subject} />
      <CatchStack gap={28}>
        <CatchStack gap={12}>
          <Fact label={supportFromLabel(conversation)} value={name} />
          <Fact label="Channel" value={`${channelLabel[conversation.channel]}` +
            ` · ${conversation.contactAddress}`} />
          <Fact label="Waiting" tone={supportWaitingTone(
            conversation.waitingSinceMillis, nowMs) ? "warning" :
            undefined} value={waiting ?? "Not waiting"} />
          <Fact label="Owner" value={conversation.ownerUid === userUid &&
            userUid ? "You" : conversation.ownerUid ?? "No one yet"} />
          {conversation.links.map((link) => (
            <Fact key={link.path} label={linkKinds[link.kind]}
              value={link.label} />
          ))}
        </CatchStack>
        <CatchStack gap={12}>
          <CatchText as="h2" variant="title-row">Conversation</CatchText>
          {detail.messages.map((message) => {
            const delivery = supportDeliveryLabel(message.deliveryState);
            return (
              <CatchIndexRow
                key={message.messageId}
                subtitle={[supportMessageAuthor(message, name),
                  timeLabel(message.atMillis), delivery]
                  .filter(Boolean).join(" · ")}
                title={message.text}
                titleMaxLines={6}
                titleVariant="body-small"
              />
            );
          })}
        </CatchStack>
        <CatchStack gap={12}>
          <CatchText as="h2" variant="title-row">Reply</CatchText>
          {inbox.savedReplies.length > 0 ? (
            <CatchField<SavedReply>
              hintText="Start from a saved reply"
              itemLabelBuilder={(reply) => reply.title}
              itemValueBuilder={(reply) => reply.replyId}
              onChanged={(reply) => {
                setSavedReply(reply);
                if (reply) setText(reply.body);
              }}
              recipe="select"
              title="Saved replies"
              value={savedReply}
              values={inbox.savedReplies}
            />
          ) : inbox.savedRepliesFailed ? (
            <CatchStack align="center" direction="row" gap={12} wrap>
              <CatchText as="p" tone="secondary" variant="body-small">
                Saved replies could not be loaded.
              </CatchText>
              <CatchButton label="Try again" onPressed={inbox.retrySavedReplies}
                semanticsLabel="Try loading saved replies again" size="sm"
                variant="secondary" />
            </CatchStack>
          ) : null}
          <CatchField
            helperText={supportReplyHelp(replyState,
              channelLabel[conversation.channel], timeLabel)}
            maxLength={4000}
            maxLines={5}
            onChanged={setText}
            recipe="input"
            title={`Reply to ${name}`}
            value={text}
          />
          <CatchStack direction="row" gap={12} wrap>
            {sending ? (
              <CatchButton label="Send reply"
                onPressed={canSend && text.trim() && !busy ?
                  () => void send("send") : null} size="sm" />
            ) : (
              <CatchButton label="Record reply"
                onPressed={text.trim() && !busy ? () => void send("reply") :
                  null} size="sm" />
            )}
            <CatchButton label="Add a note"
              onPressed={text.trim() && !busy ? () => void send("note") :
                null} size="sm" variant="secondary" />
            {conversation.ownerUid !== userUid && userUid ? (
              <CatchButton label="Take it"
                onPressed={busy ? null : () => void inbox.assign(userUid)}
                size="sm" variant="secondary" />
            ) : null}
            {conversation.status !== "closed" ? (
              <CatchButton label="Close"
                onPressed={busy ? null : () => void inbox.setStatus("closed")}
                size="sm" variant="secondary" />
            ) : (
              <CatchButton label="Reopen"
                onPressed={busy ? null : () => void inbox.setStatus("open")}
                size="sm" variant="secondary" />
            )}
          </CatchStack>
        </CatchStack>
        <AdMatchingOptOutPanel
          controller={adMatching}
          initialEmail={conversation.channel === "email" ?
            conversation.contactAddress : ""}
          initialPhone={conversation.channel === "whatsapp" ?
            conversation.contactAddress : ""}
          key={conversation.conversationId}
        />
      </CatchStack>
    </>
  );
}

/**
 * Ad matching, in a support conversation: when someone asks Catch to stop
 * sending their data to advertising partners, record it here. Starts from
 * the conversation's own number or email; the operator can add the other.
 */
function AdMatchingOptOutPanel({
  controller,
  initialEmail,
  initialPhone,
}: {
  controller: AdMatchingOptOutController;
  initialEmail: string;
  initialPhone: string;
}) {
  const [phone, setPhone] = useState(initialPhone);
  const [email, setEmail] = useState(initialEmail);
  const [note, setNote] = useState("");
  const busy = controller.isSaving;
  const ready = (phone.trim() || email.trim()) && !busy;
  const contact = {phone, email, note};
  const status = adMatchingStatusLabel(controller.result);
  return (
    <CatchStack gap={12}>
      <CatchText as="h2" variant="title-row">Ad matching</CatchText>
      <CatchText as="p" tone="secondary" variant="body-small">
        If they ask {brand.name} to stop sharing their details with advertising
        partners, record it here. {brand.name} stops sending their details at once
        and removes them from any shared list within seven days.
      </CatchText>
      <CatchField
        maxLength={32}
        onChanged={(value) => {
          setPhone(value);
          controller.clear();
        }}
        recipe="input"
        title="Phone number"
        value={phone}
      />
      <CatchField
        maxLength={254}
        onChanged={(value) => {
          setEmail(value);
          controller.clear();
        }}
        recipe="input"
        title="Email"
        value={email}
      />
      <CatchField
        helperText="Where the request came from. Leave the number and email out."
        maxLength={200}
        onChanged={setNote}
        recipe="input"
        title="Note"
        value={note}
      />
      {status ? (
        <CatchText as="p" tone="primary" variant="label-action">
          {status}
        </CatchText>
      ) : null}
      <CatchStack direction="row" gap={12} wrap>
        <CatchButton label="Stop ad matching"
          onPressed={ready ? () => void controller.record(contact) : null}
          size="sm" />
        <CatchButton label="Check"
          onPressed={ready ? () => void controller.check(contact) : null}
          size="sm" variant="secondary" />
        <CatchButton label="Resume ad matching"
          onPressed={ready ? () => void controller.remove(contact) : null}
          size="sm" variant="secondary" />
      </CatchStack>
    </CatchStack>
  );
}
