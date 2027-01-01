import {CatchButton, CatchEmptyState, CatchField, CatchIndexRow, CatchSection, CatchStack} from "@catch/web-ui";
import {useState} from "react";
import type {InboxItemDetail} from "../api/inboxRepository";
import type {InboxController} from "../controllers/useInboxController";
import {followUpDay, followUpMoment, whatsappUrl, workingTimeLabel} from "../model/leadReply";

type LeadController = Pick<InboxController, "updateItem" | "linkEnquiry" | "isWorking" | "hostQuery" | "setHostQuery" | "hostMatches" |
  "hostSearchFailed" | "retryHostSearch">;

/** What someone can do for a person who wrote to us: answer, link their host, and come back to it. */
export function useLeadActions({controller, detail, canLink}: {
  controller: LeadController;
  detail: InboxItemDetail;
  /** Whether to offer the host search when the server is too old to say. */
  canLink: boolean;
}) {
  const {item, lead = null} = detail;
  const [message, setMessage] = useState(lead?.whatsapp?.message ?? "");
  const [day, setDay] = useState("");
  const [hostId, setHostId] = useState<string | null>(null);
  const update = (action: "reply" | "undoReply" | "followUp", notice: string, followUpAt?: string | null) =>
    void controller.updateItem({itemId: item.itemId, action, assigneeUid: null, snoozedUntil: null, note: null,
      ...(followUpAt !== undefined ? {followUpAt} : {})}, notice);
  const linkable = detail.canWork && item.sourceKind === "salesInboundIntent" &&
    (lead ? lead.canLink : canLink && item.type === "enquiry");
  const chosen = linkable ? controller.hostMatches.find((match) => match.organizerId === hostId) ?? null : null;
  const whatsapp = lead?.whatsapp ?? null;
  const moment = followUpMoment(day);
  return {
    item, lead, message, setMessage, day, setDay, hostId, setHostId, linkable, chosen,
    /** Opens WhatsApp with the message typed in, and stops the reply clock. */
    reply: whatsapp && message.trim() ? () => {
      window.open(whatsappUrl(whatsapp.phone, message.trim()), "_blank", "noopener,noreferrer");
      if (!item.firstReply) update("reply", "WhatsApp is open with your message. Press send there.");
    } : null,
    undoReply: () => update("undoReply", "Marked as not sent. The reply is due again."),
    link: chosen ? () => void controller.linkEnquiry({intentId: item.sourceId, organizerId: chosen.organizerId,
      ...(lead && lead.intentRevision !== null ? {expectedRevision: lead.intentRevision} : {}),
      ...(item.followUpAt ? {followUpAt: item.followUpAt} : {})}, chosen.name) : null,
    setFollowUp: moment ? () => update("followUp", `Follow up ${followUpDay(moment)}. It's in Sales Today.`, moment) : null,
    clearFollowUp: () => update("followUp", "Follow-up cleared.", null),
  };
}

export type LeadActions = ReturnType<typeof useLeadActions>;

/**
 * Answering a lead, in the order it happens: the ready message, the host it
 * is about, and the day to come back to it. The reply button sits in the
 * decision bar for a lead; a walkthrough keeps its own bar, so it is here.
 */
export function renderLeadSection({actions, controller, onCreateHost, replyHere}: {
  actions: LeadActions;
  controller: LeadController;
  /** Starts a listing for a host we don't list yet; null for someone who can't. */
  onCreateHost: (() => void) | null;
  replyHere: boolean;
}) {
  const {item, lead} = actions;
  const busy = controller.isWorking;
  const canCreate = onCreateHost && item.sourceKind === "salesInboundIntent" && (lead ? lead.canFollowUp : actions.linkable);
  return (
    <>
      {lead?.whatsapp ? (
        <CatchSection title="Reply on WhatsApp" dividers="none">
          <CatchStack gap={12}>
            <CatchField recipe="input" title="Your message" maxLines={4} maxLength={1000} value={actions.message} onChanged={actions.setMessage}
              helperText={`Opens WhatsApp to ${lead.whatsapp.phone} with this typed in. You press send there.`} />
            {replyHere || item.firstReply ? (
              <CatchStack direction="row" gap={12} wrap>
                <CatchButton label={item.firstReply ? "Write again on WhatsApp" : "Reply on WhatsApp"} size="sm" variant="secondary"
                  onPressed={busy ? null : actions.reply ?? null} />
                {item.firstReply ? <CatchButton label="It wasn't sent" size="sm" variant="secondary" onPressed={busy ? null : actions.undoReply} /> : null}
              </CatchStack>
            ) : null}
          </CatchStack>
        </CatchSection>
      ) : null}
      {actions.linkable || canCreate ? (
        <CatchSection title={actions.linkable ? "Which host is it?" : "Are they listed yet?"} dividers="none">
          {actions.linkable ? <>
            <CatchField recipe="input" title="Search organizers" value={controller.hostQuery} onChanged={controller.setHostQuery}
              inputHint="Quayside Supper Club" />
            {controller.hostMatches.map((match) => <CatchIndexRow key={match.organizerId} title={match.name}
              subtitle={match.city ?? undefined} selected={match.organizerId === actions.hostId} onTap={() => actions.setHostId(match.organizerId)} />)}
            {controller.hostSearchFailed ? <CatchEmptyState title="Organizers could not be searched"
              actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={controller.retryHostSearch} />} /> : null}
          </> : null}
          {canCreate ? <CatchIndexRow titleVariant="body-small" title="Not listed yet?"
            subtitle="Start their listing. Once it's approved, this lead links to it."
            action={{label: "Create host", onPressed: onCreateHost}} /> : null}
        </CatchSection>
      ) : null}
      {lead?.canFollowUp ? (
        <CatchSection title="Follow up" dividers="none">
          {item.followUpAt ? <CatchIndexRow titleVariant="body-small" title={followUpDay(item.followUpAt)} subtitle="It's in Sales Today."
            action={{label: "Clear", onPressed: actions.clearFollowUp}} /> : null}
          <CatchStack gap={12}>
            <CatchField recipe="input" title="Follow up on" keyboardType="date" value={actions.day} onChanged={actions.setDay} />
            <CatchStack direction="row" gap={12} wrap>
              <CatchButton label={item.followUpAt ? "Change the day" : "Set follow-up"} size="sm" variant="secondary"
                onPressed={busy ? null : actions.setFollowUp} />
            </CatchStack>
          </CatchStack>
        </CatchSection>
      ) : null}
    </>
  );
}

/** "2 hr 10 min, by Riya Sharma". */
export function firstReplyLabel(reply: NonNullable<InboxItemDetail["item"]["firstReply"]>): string {
  return `After ${workingTimeLabel(reply.workingMinutes)} of working time${reply.byName ? `, by ${reply.byName}` : ""}`;
}
