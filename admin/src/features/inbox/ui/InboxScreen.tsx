import {brand} from "@catch/brand";
import {
  CatchAdminLoadBoundary,
  CatchBadge,
  CatchButton,
  CatchCheckboxInput,
  CatchDock,
  CatchEmptyState,
  CatchField,
  CatchStack,
  CatchIndexRow,
  CatchText,
  CatchMetaRow,
  CatchPaneLayout,
  CatchSection,
  CatchSheet,
  CatchTable,
  CatchWorkspaceHeader,
  type CatchMetaEntry,
  type CatchSectionStep,
  type CatchTableColumn,
} from "@catch/web-ui";
import {Fragment, useMemo, useState, type ReactNode} from "react";
import {launchMarkets} from "../../../shared/config/launchMarkets";
import {
  defaultListingCohortId,
  listingFormatLabel,
  listingFormats,
  listingFormatsFromCategories,
  maxListingFormats,
  type ListingFormat,
} from "../../../shared/config/listingFormats";
import type {
  ClaimEvidence,
  InboxItem,
  InboxItemDetail,
  InboxScope,
  InboxType,
  JourneyStep,
  ListingApprovalInput,
  ListingEventReview,
  ListingReview,
} from "../api/inboxRepository";
import {claimApprovalIssue, claimChecks} from "../model/claimEvidence";
import {
  emptyListingEventForm,
  eventCheckReasons,
  eventPlatformLabel,
  listingEventChecklistItems,
  listingEventPublishRequest,
  needsMapLocation,
  type ListingEventPublishForm,
} from "../model/listingEventPublish";
import {inboxTypeLabels, type InboxController} from "../controllers/useInboxController";
import {inboxScopeLabels, inboxTypeLabel, itemTone, queueNote, waitingLabel} from "../model/inboxLabels";
import {assigneeLabel} from "../model/leadReply";
import {replyDeadline} from "../model/replyDeadline";
import {firstReplyLabel, renderLeadSection, useLeadActions} from "./leadPanels";

interface Row {
  key: string;
  item: {title: string; subtitle?: string};
  type: {label: string; tone: "neutral"};
  state: {text: string; tone?: "success" | "warning" | "danger"};
  waiting: {text: string; tone?: "warning" | "danger"};
}

const columns: CatchTableColumn<Row>[] = [
  {key: "item", label: "Item", kind: "title"},
  {key: "type", label: "Type", kind: "badge", width: "96px"},
  {key: "state", label: "Where it is", width: "180px"},
  {key: "waiting", label: "Waiting", width: "92px", sort: "asc", align: "end"},
];

const noReport = () => undefined;
const types: InboxType[] = ["listing", "event", "claim", "enquiry", "lead", "access", "stuck", "takedown"];
const toneOf = (tone: InboxItem["state"]["tone"]) =>
  tone === "success" || tone === "warning" || tone === "danger" ? tone : undefined;

/** The inbox list: one header (title, totals, scope, type chips, search) over the oldest-first table. */
function InboxQueue({controller, selectedItemId, onSelect, uid}: {
  controller: InboxScreenModel;
  uid: string | null;
  selectedItemId: string | null;
  onSelect: (itemId: string) => void;
}) {
  const totals = controller.totals;
  const rows = useMemo<Row[]>(() => controller.items
    .map((item) => ({
      key: item.itemId,
      item: {title: item.title, ...rowSubtitle(item, uid)},
      type: {label: inboxTypeLabel[item.type], tone: "neutral"},
      state: {text: item.state.label, ...(toneOf(item.state.tone) ? {tone: toneOf(item.state.tone)} : {})},
      waiting: {text: waitingLabel(item.waitingSince), ...(itemTone(item) ? {tone: itemTone(item)} : {})},
    })), [controller.items, uid]);
  const title = controller.leadsOnly ? "Website leads" : "Inbox";
  const scopes = (Object.keys(inboxScopeLabels) as Array<keyof typeof inboxScopeLabels>).map((value) => ({
    value, label: inboxScopeLabels[value],
    ...(value !== "done" && totals ? {count: totals.scopes[value]} : {}),
  }));
  return (
    <>
      <CatchWorkspaceHeader
        title={title}
        count={totals?.scopes.waiting}
        note={queueNote(controller.oldestWaitingSince, controller.replies)}
        views={{items: scopes, value: controller.scope, label: `${title} view`,
          onChanged: (value) => controller.setScope(value as InboxScope)}}
        filters={{
          chips: [
            {label: "All", count: totals?.types.all, selected: controller.type === null, onPressed: () => controller.setType(null)},
            ...types.filter((type) => (totals?.types[type] ?? 0) > 0 || controller.type === type).map((type) => ({
              label: inboxTypeLabels[type], count: totals?.types[type], selected: controller.type === type,
              onPressed: () => controller.setType(type),
            })),
          ],
          search: {placeholder: controller.leadsOnly ? "Search leads" : "Search names, numbers or links", value: controller.search, onChanged: controller.setSearch},
        }}
        actions={<>
          {controller.hasPreviousPage ? <CatchButton label="Newer" variant="secondary" size="sm" onPressed={controller.previousPage} /> : null}
          {controller.hasNextPage ? <CatchButton label="Older" variant="secondary" size="sm" onPressed={controller.nextPage} /> : null}
        </>}
      />
      <CatchAdminLoadBoundary error={controller.listError} onRetry={controller.retryList} state={controller.listState} what={controller.leadsOnly ? "website leads" : "the inbox"}
        empty={rows.length ? null : controller.isSearched ? <CatchEmptyState title="Nothing matches" message="Try another name, number or link." /> :
          <CatchEmptyState kind={controller.scope === "waiting" && !controller.type ? "done" : "empty"} title="Nothing here"
            message={controller.scope === "waiting" && !controller.type ? "Nothing is waiting on a person." : "No item is in this view."} />}>
        <CatchTable
          columns={columns}
          rows={rows}
          label={title}
          rowKey="key"
          selectedKey={selectedItemId}
          onRowPressed={(row) => onSelect(row.key)}
          density="compact"
        />
        {controller.searchTruncated ? <CatchText as="p" tone="secondary" variant="body-small">Too many matches to show them all. Add another word.</CatchText> : null}
      </CatchAdminLoadBoundary>
    </>
  );
}

const dayMs = 86_400_000;

/** What it is about, after who has it: "Riya Sharma has it · WhatsApp +91 98123 45678". */
function rowSubtitle(item: InboxItem, uid: string | null): {subtitle?: string} {
  const who = assigneeLabel(item, uid);
  const subtitle = [who ? who === "You" ? "You have it" : `${who} has it` : null, item.subtitle].filter(Boolean).join(" · ");
  return subtitle ? {subtitle} : {};
}

/** A market slug as a person reads it: "delhi-ncr" is "Delhi Ncr", "mumbai" is "Mumbai". */
const cityLabel = (slug: string) => slug.split("-").map((word) => word.charAt(0).toUpperCase() + word.slice(1)).join(" ");

function facts(item: InboxItem, uid: string | null): CatchMetaEntry[] {
  const tone = itemTone(item);
  const deadline = replyDeadline(item);
  const entries: CatchMetaEntry[] = [
    {label: "Type", value: inboxTypeLabel[item.type]},
    {label: "Waiting", value: waitingLabel(item.waitingSince), ...(tone ? {tone} : {})},
    {label: "Came from", value: item.cameFrom},
    {label: "City", value: item.city ? cityLabel(item.city) : "Not set"},
    {label: "Where it is", value: item.state.label,
      ...(item.state.tone === "success" || item.state.tone === "warning" || item.state.tone === "danger" ? {tone: item.state.tone} : {})},
    {label: "Assigned to", value: assigneeLabel(item, uid) ?? "Nobody yet"},
  ];
  if (deadline) entries.push({label: deadline.overdue ? "Reply was due" : "Reply by", value: deadline.text, ...(tone ? {tone} : {})});
  if (item.firstReply) entries.push({label: "First reply", value: firstReplyLabel(item.firstReply)});
  if (item.subtitle) entries.push({label: item.type === "stuck" ? "What went wrong" : "About", value: item.subtitle, wide: true,
    ...(item.type === "stuck" ? {tone: "danger" as const} : {})});
  if (item.recommendation) {
    entries.push({label: item.recommendation.decision === "approve" ? "Recommended approval" : "Recommended rejection",
      value: item.recommendation.note || "No note", wide: true});
  }
  return entries;
}

/** Who is asking and how to reach them, added to a claim's facts. */
function claimFacts(evidence: ClaimEvidence): CatchMetaEntry[] {
  const {organizer} = evidence;
  return [
    {label: "Who", value: `${evidence.requesterName}, ${evidence.requesterRole}`},
    {label: "Email", value: evidence.businessEmail ?? "Not given"},
    {label: "Phone", value: evidence.businessPhone ?? "Not given"},
    {label: "Page", value: organizer.name ?? evidence.organizerId, href: `/organizers/${encodeURIComponent(evidence.organizerId)}`},
    ...(evidence.message ? [{label: "Their message", value: evidence.message, wide: true}] : []),
  ];
}

/** The requester's proof links and the checks a reviewer weighs. Nothing here decides the claim. */
function ClaimChecks({evidence}: {evidence: ClaimEvidence}) {
  return (
    <>
      {evidence.proofUrls.length ? (
        <CatchStack gap={8} direction="row">
          {evidence.proofUrls.map((url) => <CatchButton key={url} href={url} newTab label={url.replace(/^https?:\/\/(?:www\.)?/u, "").replace(/\/$/u, "")}
            onPressed={() => undefined} size="sm" variant="secondary" />)}
        </CatchStack>
      ) : null}
      <CatchSection title="Checks" dividers="none">
        {claimChecks(evidence).map((check) => <CatchIndexRow key={check.title} title={check.title} titleVariant="body-small" subtitle={check.detail}
          trailing={<CatchBadge recipe="status" tone={check.passed ? "success" : "warning"} label={check.passed ? "Fine" : "Check this"} />} />)}
      </CatchSection>
    </>
  );
}

/** The journey as the timeline draws it: every recorded step, then where it is now. */
function timeline(item: InboxItem, journey: readonly JourneyStep[]): CatchSectionStep[] {
  const steps: CatchSectionStep[] = journey.map((step) => ({
    title: step.title,
    ...(step.detail ? {subtitle: step.detail} : {}),
    meta: new Intl.DateTimeFormat("en-IN", {weekday: "short", day: "numeric", month: "short", hour: "numeric", minute: "2-digit"})
      .format(new Date(step.occurredAt)),
    state: "done",
    ...(step.tone === "danger" ? {tone: "danger" as const} : step.tone === "warning" ? {tone: "warning" as const} : {}),
  }));
  if (item.status !== "done") {
    steps.push({title: item.status === "snoozed" ? "Snoozed" : "Waiting for a person", subtitle: item.state.label, meta: "Now",
      state: "current", ...(item.state.tone === "danger" ? {tone: "danger" as const} : {tone: "warning" as const})});
  }
  return steps;
}

/**
 * One inbox item beside the queue: what it is, how it got here, and the
 * decision bar. Claims are recommended by ops and decided by the owner;
 * launch access is decided here; listings and events open a sheet to review
 * and publish; stuck intake still opens the old review. Events and stuck intake
 * can be dismissed, with a reason, and come back. A website lead is answered on
 * WhatsApp and closed with what was said; once their 24-hour window has closed, a
 * host lead or enquiry can be sent the approved follow-up template. A host enquiry is linked to its host,
 * or closed with why it is junk, a test or not a fit; it comes back the same
 * way. What each person may do for a lead (answer, link, follow up) comes from the
 * server. A booked walkthrough is confirmed or cancelled here, as on the Walkthroughs
 * page. Every type can be picked up or snoozed for a day.
 */
function InboxInspector({controller, detail, uid, onClose, canFillIn, canSettleWalkthroughs}: {
  controller: InboxScreenModel;
  detail: InboxItemDetail;
  uid: string | null;
  onClose: () => void;
  canFillIn: boolean;
  canSettleWalkthroughs: boolean;
}) {
  const {item, journey, canWork, canDecideClaim} = detail;
  const [note, setNote] = useState("");
  const lead = useLeadActions({controller, detail, canLink: canFillIn});
  const [creatingHost, setCreatingHost] = useState(false);
  const [fillingIn, setFillingIn] = useState(false);
  const noteText = note.trim();
  const busy = controller.isWorking;
  const position = controller.position;
  const pickUp = uid && item.assigneeUid !== uid ? () => void controller.updateItem({itemId: item.itemId, action: "assign",
    assigneeUid: uid, snoozedUntil: null, note: noteText || null}, "Picked up. It's in Mine.") : null;
  const snooze = () => void controller.updateItem({itemId: item.itemId, action: "snooze", assigneeUid: null,
    snoozedUntil: new Date(Date.now() + dayMs).toISOString(), note: noteText || null}, "Snoozed until tomorrow.");

  const dismiss = {label: "Dismiss", onPressed: noteText ? () => void controller.updateItem({itemId: item.itemId, action: "dismiss",
    assigneeUid: null, snoozedUntil: null, note: noteText}, "Dismissed. It stays in Done if you need it back.") : null};
  const holdIt = {label: item.assigneeUid === uid ? "Snooze a day" : "Pick it up", isLoading: busy,
    onPressed: item.assigneeUid === uid ? snooze : pickUp};

  const evidence = item.type === "claim" && controller.claimEvidence?.requestId === item.sourceId ? controller.claimEvidence : null;
  const approvalIssue = evidence ? claimApprovalIssue(evidence) : null;
  let dock = null;
  if (item.state.code === "dismissed") {
    dock = <CatchDock recipe="pane" primary={{label: "Back in the inbox", isLoading: busy, onPressed: () => void controller.updateItem({
      itemId: item.itemId, action: "reopen", assigneeUid: null, snoozedUntil: null, note: null}, "It's back in the inbox.")}} />;
  } else if (canWork) {
    const next = controller.nextItem ? `Then ${controller.nextItem.title}` :
      controller.totals ? "Then the inbox is clear" : "Then back to the inbox";
    if (item.type === "claim" && canDecideClaim) {
      dock = <CatchDock recipe="pane"
        primary={{label: "Approve claim", isLoading: busy, onPressed: evidence && !approvalIssue && noteText ? () => void controller.decideClaim({
          requestId: item.sourceId, decision: "approve", decisionReason: noteText}) : null}}
        danger={{label: "Reject", onPressed: noteText ? () => void controller.decideClaim({requestId: item.sourceId,
          decision: "reject", decisionReason: noteText}) : null}}
        secondary={{label: "Snooze a day", onPressed: snooze}}
        note={{label: "Note for the record", placeholder: "What you checked", value: note, onChanged: setNote, required: true}}
        next={approvalIssue ?? next} />;
    } else if (item.type === "claim") {
      dock = <CatchDock recipe="pane"
        primary={{label: "Recommend approval", isLoading: busy, onPressed: noteText ? () => void controller.recommendClaim({
          requestId: item.sourceId, decision: "approve", note: noteText}) : null}}
        danger={{label: "Recommend rejection", onPressed: noteText ? () => void controller.recommendClaim({
          requestId: item.sourceId, decision: "reject", note: noteText}) : null}}
        secondary={{label: "Snooze a day", onPressed: snooze}}
        note={{label: "Note for the owner", placeholder: "What you checked", value: note, onChanged: setNote, required: true}}
        next={`Only the owner approves claims · ${next.toLowerCase()}`} />;
    } else if (item.type === "access") {
      dock = <CatchDock recipe="pane"
        primary={{label: "Approve", isLoading: busy, onPressed: noteText ? () => void controller.decideAccess({
          applicationUid: item.sourceId, decision: "approve", note: noteText}) : null}}
        danger={{label: "Not yet", onPressed: noteText ? () => void controller.decideAccess({
          applicationUid: item.sourceId, decision: "deny", note: noteText}) : null}}
        secondary={{label: "Snooze a day", onPressed: snooze}}
        note={{label: "Note for the record", placeholder: "Why", value: note, onChanged: setNote, required: true}}
        next={next} />;
    } else if (item.sourceKind === "walkthroughBooking") {
      const settle = (action: "confirm" | "cancel") => () => void controller.settleWalkthrough({bookingId: item.sourceId, action,
        ...(noteText ? {note: noteText} : {})}, item.title);
      dock = canSettleWalkthroughs ? <CatchDock recipe="pane"
        primary={{label: "I confirmed it", isLoading: busy, onPressed: settle("confirm")}}
        danger={{label: "Cancel it", onPressed: noteText ? settle("cancel") : null}}
        secondary={holdIt}
        note={{label: "Note for the record", placeholder: "Why. Required to cancel.", value: note, onChanged: setNote}}
        next={`Confirm on WhatsApp first · ${next.toLowerCase()}`} /> :
        <CatchDock recipe="pane" primary={holdIt} next="Only an admin or the owner can confirm or cancel a walkthrough" />;
    } else if (item.type === "enquiry" || item.type === "lead") {
      // One main step at a time: link the host just picked, or answer them, or finish.
      const isLead = item.type === "lead";
      const close = {label: "Close", onPressed: noteText ? () => void controller.updateItem({itemId: item.itemId,
        action: "dismiss", assigneeUid: null, snoozedUntil: null, note: noteText},
      "Closed. It stays in Done if you need it back.") : null};
      const step = lead.chosen ? {label: `Link to ${lead.chosen.name}`, onPressed: lead.link} :
        lead.lead?.whatsapp && !item.firstReply ? {label: "Reply on WhatsApp", onPressed: lead.reply} :
          !isLead && lead.linkable ? {label: "Pick the host first", onPressed: null} : null;
      dock = <CatchDock recipe="pane"
        primary={{...(step ?? close), isLoading: busy}}
        {...(step ? {danger: close} : {})}
        secondary={{label: holdIt.label, onPressed: holdIt.onPressed}}
        note={isLead ? {label: "What you replied", placeholder: "Sent the guide on WhatsApp. Required to close.", value: note, onChanged: setNote} :
          {label: "Note for the record", placeholder: "Why it's not a fit. Required to close.", value: note, onChanged: setNote}}
        next={lead.chosen ? `Linking opens a deal in Sales; it doesn't approve a claim · ${next.toLowerCase()}` :
          item.firstReply ? next : `Reply on WhatsApp first · ${next.toLowerCase()}`} />;
    } else if (item.type === "takedown") {
      // A listing request takes its own fixed steps in the panel below; here it can be picked up or snoozed.
      dock = <CatchDock recipe="pane" primary={holdIt} next={`Reply by email; nothing is sent for you · ${next.toLowerCase()}`} />;
    } else if (item.type === "event") {
      const ref = item.listingEvent ?? null;
      dock = <CatchDock recipe="pane"
        primary={{label: item.state.code === "blocked" ? "See why" : "Review and publish", onPressed: ref ? () => controller.openEventReview(ref) : null}}
        danger={dismiss}
        secondary={holdIt}
        note={{label: "Note for the record", placeholder: "Why. Required to dismiss.", value: note, onChanged: setNote}}
        next={next} />;
    } else if (item.type === "stuck" && !canFillIn) {
      dock = <CatchDock recipe="pane"
        primary={holdIt}
        danger={dismiss}
        note={{label: "Note for the record", placeholder: "Why. Required to dismiss.", value: note, onChanged: setNote}}
        next="Only the owner or Sales can fill this in by hand" />;
    } else {
      dock = <CatchDock recipe="pane"
        primary={item.type === "listing" ? {label: "Review and approve", onPressed: () => controller.openListingReview(item.sourceId)} :
          {label: "Fill in by hand", onPressed: () => setFillingIn(true)}}
        {...(item.type === "stuck" ? {danger: dismiss} : {})}
        secondary={holdIt}
        note={{label: "Note for the record", placeholder: item.type === "stuck" ? "Why. Required to dismiss." : "Optional", value: note, onChanged: setNote}}
        next={next} />;
    }
  }

  return (
    <>
      <CatchWorkspaceHeader
        title={item.title}
        kicker={controller.leadsOnly ? "Website leads" : "Inbox"}
        back={{label: controller.leadsOnly ? "Back to Website leads" : "Back to Inbox", onPressed: onClose, close: true}}
        {...(position ? {position: {label: `${position.index} of ${position.of}`,
          ...(controller.previousItem ? {previous: {label: "Previous", onPressed: controller.selectPrevious}} : {}),
          ...(controller.nextItem ? {next: {label: "Next", onPressed: controller.selectNext}} : {})}} : {})}
      />
      <CatchMetaRow entries={evidence ? [...facts(item, uid).filter((entry) => entry.label !== "About"), ...claimFacts(evidence)] : facts(item, uid)} columns={2} />
      {evidence ? <ClaimChecks evidence={evidence} /> : null}
      {item.type === "claim" && controller.claimEvidenceFailed ? <CatchEmptyState title="Their evidence could not be loaded" message="Read it before deciding."
        actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={controller.retryClaimEvidence} />} /> : null}
      {canWork ? renderLeadSection({actions: lead, controller, onCreateHost: canFillIn ? () => setCreatingHost(true) : null,
        replyHere: item.sourceKind === "walkthroughBooking"}) : null}
      {item.type === "takedown" ? (
        <Fragment key={item.sourceId}>{controller.takedownPanel?.({requestId: item.sourceId, onChanged: controller.refreshItem ?? noReport}) ?? null}</Fragment>
      ) : null}
      <CatchSection title="How it got here" timeline={timeline(item, journey)} dividers="none" />
      {canWork && item.sourceKind === "salesInboundIntent" && (lead.lead?.canSendTemplate ?? true) ? (
        <CatchStack gap={12}>
          <CatchSection title="WhatsApp follow-up" dividers="none">
            <CatchIndexRow titleVariant="body-small" titleMaxLines={4}
              title={`Sends the approved follow-up template from ${brand.name}'s WhatsApp number: hi by first name, sorry we missed you, would a 15-minute walkthrough help.`}
              subtitle="Only once they haven't written for 24 hours, and at most once a week to a number. It shows in their Support thread." />
          </CatchSection>
          <CatchStack direction="row" gap={12} wrap>
            <CatchButton label={controller.isSendingFollowUp ? "Sending" : "Send follow-up"} size="sm" variant="secondary"
              onPressed={busy ? null : () => void controller.sendFollowUp(item.sourceId, ...(lead.lead && !item.firstReply ? [item.itemId] : []))} />
          </CatchStack>
        </CatchStack>
      ) : null}
      {controller.listingReviewFailed || controller.eventReviewFailed ? <CatchEmptyState title="The review could not be opened"
        actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={controller.listingReviewFailed ? controller.retryListingReview : controller.retryEventReview} />} /> : null}
      {dock}
      {controller.listingReview && controller.listingReview.review.requestId === item.sourceId ? (
        <ListingApprovalSheet key={item.sourceId} controller={controller} requestId={item.sourceId} review={controller.listingReview.review}
          canApprove={controller.listingReview.canApprove} onClose={() => controller.openListingReview(null)} />
      ) : null}
      {controller.eventReview && item.listingEvent?.eventWorkItemId === controller.eventReview.event.eventWorkItemId ? (
        <EventPublishSheet key={item.itemId} controller={controller} intakeRequestId={item.listingEvent.intakeRequestId}
          review={controller.eventReview} onClose={() => controller.openEventReview(null)} />
      ) : null}
      {fillingIn ? <FillInSheet key={item.itemId} controller={controller} item={item} title={`Fill in ${item.title}`} name={item.title}
        onSubmit={(input) => controller.fillInByHand(input, item.itemId)} onClose={() => setFillingIn(false)} /> : null}
      {creatingHost ? <FillInSheet key={item.itemId} controller={controller} item={item} title="Create host" name=""
        onSubmit={(input) => controller.createHostFromLead(input, item.sourceId)} onClose={() => setCreatingHost(false)} /> : null}
    </>
  );
}

type Checklist = ListingApprovalInput["checklist"];

const organizerTypes = [
  {value: "community", label: "Community"}, {value: "club", label: "Club"}, {value: "eventProducer", label: "Event producer"},
  {value: "venue", label: "Venue"}, {value: "brand", label: "Brand"}, {value: "individual", label: "Individual"},
];
const checklistItems: Array<[keyof Checklist, string]> = [
  ["identityReviewed", `This is one real organizer, not one ${brand.name} already lists`],
  ["surfaceInventoryReviewed", "Every link belongs to this organizer"],
  ["ownerSafeCopyReviewed", "The description is fit to show the organizer"],
  ["marketScopeReviewed", "They run events in the chosen market"],
  ["mediaRightsReviewed", "No image or copy is used without the right to"],
  ["crawlDisabledReviewed", "Crawling stays off for this page"],
  ["claimTargetReviewed", "Claim target is present and owner-safe"],
  ["takedownPathReviewed", "Takedown path is available"],
  ["impersonationReviewed", "Identity does not impersonate another organizer"],
];
// What a reviewer also confirms for a listing Catch sourced itself (a nomination or discovery).
const programmaticChecklistItems: Array<[keyof Checklist, string]> = [
  ["cityEvidenceReviewed", "The city comes from their events or their own pages, not from the nomination"],
  ["formatsReviewed", "The formats match what they run"],
  ["datingFramingReviewed", "Nothing frames them as dating or singles"],
  ["personalDataReviewed", "No personal data: no founder names or personal phone numbers"],
];

/** One checkbox per format a listing Catch sources may carry; nightlife is never offered. */
function formatChoices(label: string, formats: ReadonlySet<ListingFormat>, onChanged: (next: ReadonlySet<ListingFormat>) => void) {
  return <>
    <CatchText as="span" variant="label-action" tone="secondary">{label}</CatchText>
    <CatchStack gap={8} direction="row" wrap>
      {listingFormats.map((format) => <CatchCheckboxInput key={format} label={listingFormatLabel(format)} value={formats.has(format)}
        onChanged={(on) => {
          const next = new Set(formats);
          if (on) next.add(format); else next.delete(format);
          onChanged(next);
        }} />)}
    </CatchStack>
  </>;
}
const cohortPattern = /^[a-z0-9](?:[a-z0-9-]{1,62}[a-z0-9])$/u;
const possibleDuplicateGap = "possible_duplicate_organizer";
const bandLabels: Record<string, string> = {
  match: "Likely the same", probable: "Probably the same", review: "Possibly the same", low: "Weak overlap",
};

/** The duplicate check's "likely" and "probably the same" organizers, which block approval until each is confirmed different. */
const strongBands = new Set(["match", "probable"]);
function strongDuplicates(review: ListingReview) {
  return (review.duplicateCheck?.candidates ?? []).filter((candidate) => strongBands.has(candidate.band));
}

/**
 * How the listing compares with the organizers Catch already lists. A likely or probable match blocks approval until the
 * reviewer confirms it is a different organizer and says why (owner decision D3, 18 Dec 2026); weaker overlap is advisory.
 */
function DuplicateCheck({review}: {review: ListingReview}) {
  const check = review.duplicateCheck;
  if (!check) {
    return <CatchIndexRow title="Not compared with listed organizers" subtitle="Search Organizers before approving." titleVariant="body-small" />;
  }
  const scope = `${check.organizersCompared} published organizer${check.organizersCompared === 1 ? "" : "s"}` +
    (check.citySlug ? ` in ${check.citySlug}` : " across every city");
  const truncated = check.truncated ? " Only the first ones were compared, so search Organizers too." : "";
  if (!review.listing.gaps.includes(possibleDuplicateGap) || check.candidates.length === 0) {
    return <CatchIndexRow title="No likely duplicate" subtitle={`Compared with ${scope}: none looks like the same organizer.${truncated}`} titleVariant="body-small" />;
  }
  return (
    <CatchSection title="Possible duplicate organizer" note={`Compared with ${scope}`} dividers="none">
      <CatchIndexRow title={`${brand.name} may already list this organizer`} titleVariant="body-small"
        subtitle={`Open each match. If one is this organizer, close this listing and update that one instead.${truncated}`}
        trailing={<CatchBadge recipe="status" tone="warning" label="Check" />} />
      {check.candidates.map((candidate) => <CatchIndexRow key={candidate.organizerId} titleVariant="body-small"
        title={candidate.name ?? candidate.organizerId}
        href={`/organizers/${encodeURIComponent(candidate.organizerId)}`}
        subtitle={`${bandLabels[candidate.band] ?? candidate.band} · score ${candidate.score.toFixed(2)} · ${candidate.rationale}`} />)}
    </CatchSection>
  );
}

/**
 * Approving publishes the page unclaimed and noindex, hidden in the app, and opens its Sales work. A listing Catch sourced
 * (a nomination or discovery) is a programmatic listing: the reviewer picks its formats, confirms the programmatic checks,
 * and tags it with a cohort, which opens no Sales work unless asked.
 */
function ListingApprovalSheet({controller, requestId, review, canApprove, onClose}: {
  controller: InboxScreenModel;
  requestId: string;
  review: ListingReview;
  canApprove: boolean;
  onClose: () => void;
}) {
  const [name, setName] = useState(review.listing.name ?? "");
  const [publicSlug, setPublicSlug] = useState(review.suggestedSlug);
  const [marketId, setMarketId] = useState(review.market.open && review.market.marketId ? review.market.marketId : "");
  const [organizerType, setOrganizerType] = useState("community");
  const programmatic = review.kind === "nomination" || review.kind === "discovery";
  const items = programmatic ? [...checklistItems, ...programmaticChecklistItems] : checklistItems;
  const [checklist, setChecklist] = useState<Checklist>(
    () => Object.fromEntries(items.map(([key]) => [key, false])) as never);
  const [formats, setFormats] = useState<ReadonlySet<ListingFormat>>(() => new Set(listingFormatsFromCategories(review.listing.categories)));
  const [cohortId, setCohortId] = useState(programmatic ? defaultListingCohortId : "");
  const [openSales, setOpenSales] = useState(false);
  const [note, setNote] = useState("");
  const duplicates = strongDuplicates(review);
  const [distinct, setDistinct] = useState<ReadonlySet<string>>(() => new Set());
  const [distinctReason, setDistinctReason] = useState("");
  const duplicatesResolved = duplicates.every((candidate) => distinct.has(candidate.organizerId)) &&
    (duplicates.length === 0 || distinctReason.trim().length >= 10);
  const cohort = cohortId.trim();
  const formatsReady = programmatic ? formats.size >= 1 && formats.size <= maxListingFormats : formats.size <= maxListingFormats;
  const ready = Boolean(name.trim() && /^[a-z0-9](?:[a-z0-9-]{1,62}[a-z0-9])$/u.test(publicSlug) && marketId &&
    note.trim().length >= 10 && items.every(([key]) => checklist[key]) && formatsReady && (!cohort || cohortPattern.test(cohort)) &&
    duplicatesResolved);
  const chosenFormats = listingFormats.filter((format) => formats.has(format));
  const markets = [{value: "", label: "Choose a launch market"},
    ...launchMarkets.map((market) => ({value: market.id as string, label: market.label as string}))];
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title={`Review ${review.listing.name ?? "listing"}`} subtitle="Inbox"
      footer={canApprove ? <CatchButton label={controller.isApproving ? "Publishing" : "Approve and publish unclaimed"}
        onPressed={ready && !controller.isApproving ? () => void controller.approveListing({
          listingWorkItemId: review.listingWorkItemId, contentHash: review.listing.contentHash, name: name.trim(), publicSlug, marketId,
          organizerType: organizerType as ListingApprovalInput["organizerType"], checklist, note: note.trim(),
          ...(chosenFormats.length ? {formats: chosenFormats} : {}),
          ...(programmatic && cohort ? {cohortId: cohort, salesRecords: openSales} : {}),
          ...(duplicates.length ? {distinctFrom: {organizerIds: duplicates.map((candidate) => candidate.organizerId),
            reason: distinctReason.trim()}} : {})}, requestId) : null} /> : undefined}>
      <CatchStack gap={28}>
        <CatchSection title={`What ${brand.name} found`} dividers="none">
          <CatchMetaRow columns={2} entries={[
            ...(review.listing.description ? [{label: "About", value: review.listing.description, wide: true}] : []),
            {label: "Upcoming events", value: String(review.listing.eventCount)},
            {label: "Pages read", value: `${review.listing.fetchedPageCount} of ${review.listing.pageCount}`},
            ...(review.listing.gaps.length ? [{label: "To check", value: `${review.listing.gaps.join(", ")}.${review.listing.researchNeeded ? " Research is still needed." : ""}`,
              tone: "warning" as const, wide: true}] : []),
            ...(!review.market.open ? [{label: "Market", value: `Nominated for ${review.market.label ?? review.market.slug}, which ${brand.name} has not opened. Choose an open market or wait.`,
              tone: "warning" as const, wide: true}] : []),
          ]} />
          {review.listing.links.map((link) => <CatchIndexRow key={link.url} title={link.platform} titleVariant="body-small" subtitle={link.url} href={link.url} />)}
        </CatchSection>
        <DuplicateCheck review={review} />
        {canApprove ? (
          <CatchStack gap={12}>
            <CatchField recipe="input" title="Organizer name" maxLength={120} value={name} onChanged={setName} />
            <CatchField recipe="input" title="Public page slug" maxLength={64} value={publicSlug}
              onChanged={(value) => setPublicSlug(value.trim().toLowerCase())} />
            <CatchField recipe="select" title="Launch market" value={marketId} values={markets.map((entry) => entry.value)}
              itemLabelBuilder={(value) => markets.find((entry) => entry.value === value)?.label ?? value}
              onChanged={(value) => setMarketId(value ?? "")} />
            <CatchField recipe="select" title="Organizer type" value={organizerType} values={organizerTypes.map((entry) => entry.value)}
              itemLabelBuilder={(value) => organizerTypes.find((entry) => entry.value === value)?.label ?? value}
              onChanged={(value) => setOrganizerType(value ?? "community")} />
            {formatChoices(programmatic ? `Formats (at least one, at most ${maxListingFormats})` : `Formats (at most ${maxListingFormats})`,
              formats, setFormats)}
            {programmatic ? <>
              <CatchField recipe="input" title="Listing cohort" maxLength={64} value={cohortId}
                onChanged={(value) => setCohortId(value.trim().toLowerCase())}
                helperText={cohort && !cohortPattern.test(cohort) ? "Lowercase letters, numbers and hyphens, like pilot-indore-1." :
                  "Tags the organizer for cohort reports and withdrawal. Leave empty for none."} />
              {cohort ? <CatchCheckboxInput label="Open Sales work for it now" value={openSales} onChanged={setOpenSales} /> : null}
            </> : null}
            {duplicates.map((candidate) => <CatchCheckboxInput key={candidate.organizerId}
              label={`${candidate.name ?? candidate.organizerId} is a different organizer`} value={distinct.has(candidate.organizerId)}
              onChanged={(on) => setDistinct((current) => {
                const next = new Set(current);
                if (on) next.add(candidate.organizerId); else next.delete(candidate.organizerId);
                return next;
              })} />)}
            {duplicates.length ? <CatchField recipe="input" title="Why they are different" maxLines={2} maxLength={500}
              value={distinctReason} onChanged={setDistinctReason} helperText="Kept with the approval, in at least ten characters." /> : null}
            {items.map(([key, label]) => <CatchCheckboxInput key={key} label={label} value={checklist[key] === true}
              onChanged={(value) => setChecklist((current) => ({...current, [key]: value}))} />)}
            <CatchField recipe="input" title="Review note" maxLines={3} maxLength={500} value={note} onChanged={setNote}
              helperText="What you checked, in at least ten characters." />
          </CatchStack>
        ) : <CatchEmptyState title="Approving needs an ops or owner role" />}
      </CatchStack>
    </CatchSheet>
  );
}

/** Asks for a listing from what a person typed: a stuck nomination again, or a lead's host. It comes back for the usual review. */
function FillInSheet({controller, item, title, name: startName, onSubmit, onClose}: {
  controller: InboxScreenModel;
  item: InboxItem;
  title: string;
  name: string;
  onSubmit: (input: Parameters<InboxController["fillInByHand"]>[0]) => Promise<boolean>;
  onClose: () => void;
}) {
  const [name, setName] = useState(startName);
  const [city, setCity] = useState(item.city ? cityLabel(item.city) : "");
  const [links, setLinks] = useState("");
  const [notes, setNotes] = useState("");
  const [formats, setFormats] = useState<ReadonlySet<ListingFormat>>(new Set());
  const urls = [...new Set(links.split("\n").map((line) => line.trim()).filter(Boolean))];
  const badLink = urls.find((url) => !/^https?:\/\/\S+$/u.test(url));
  const ready = Boolean(name.trim() && city.trim() && !badLink && urls.length <= 10 && formats.size >= 1 && formats.size <= maxListingFormats);
  const submit = async () => {
    const done = await onSubmit({name: name.trim(), market: city.trim(), urls, notes: notes.trim() || null, categories: [],
      formats: listingFormats.filter((format) => formats.has(format))});
    if (done) onClose();
  };
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title={title} subtitle={controller.leadsOnly ? "Website leads" : "Inbox"}
      footer={<CatchButton label={controller.isFillingIn ? "Saving" : "Build a new listing"}
        onPressed={ready && !controller.isFillingIn ? () => void submit() : null} />}>
      <CatchStack gap={12}>
        <CatchField recipe="input" title="Organizer name" maxLength={160} value={name} onChanged={setName} />
        <CatchField recipe="input" title="City" maxLength={80} value={city} onChanged={setCity} />
        {formatChoices(`What do they run? (at least one, at most ${maxListingFormats})`, formats, setFormats)}
        <CatchField recipe="input" title="Links, one per line" maxLines={4} value={links} onChanged={setLinks}
          helperText={badLink ? `Links start with https://. Check "${badLink}".` : `Optional. Leave out any page ${brand.name} could not read.`} />
        <CatchField recipe="input" title="What should the reviewer know?" maxLines={3} maxLength={2000} value={notes} onChanged={setNotes} />
      </CatchStack>
    </CatchSheet>
  );
}

const eventWhen = (iso: string) => new Date(iso).toLocaleString("en-IN",
  {dateStyle: "medium", timeStyle: "short", timeZone: "Asia/Kolkata"});

/** Publishing puts one imported event on the organizer's page, read-only: guests still book on the source page. */
function EventPublishSheet({controller, intakeRequestId, review, onClose}: {
  controller: InboxScreenModel;
  intakeRequestId: string;
  review: ListingEventReview;
  onClose: () => void;
}) {
  const {event, organizer} = review;
  const title = event.title ?? "This event";
  const [form, setForm] = useState<ListingEventPublishForm>(emptyListingEventForm);
  const change = (patch: Partial<ListingEventPublishForm>) => setForm((current) => ({...current, ...patch}));
  const blocked = event.state === "blocked";
  const reasons = eventCheckReasons(event);
  const request = blocked ? null : listingEventPublishRequest(event, intakeRequestId, form);
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title={title} subtitle={organizer.name ?? "Inbox"}
      footer={blocked ? undefined : <CatchButton label={controller.isPublishingEvent ? "Publishing" : "Publish on the organizer's page"}
        onPressed={request && !controller.isPublishingEvent ? () => void controller.publishEvent(request, title) : null} />}>
      <CatchStack gap={28}>
        <CatchSection title={`What ${brand.name} found`} dividers="none">
          <CatchMetaRow columns={2} entries={[
            {label: "When", value: eventWhen(event.startAt)},
            {label: "Ends", value: event.endAt ? eventWhen(event.endAt) : "Not stated"},
            {label: "Where", value: [event.venue, event.address].filter(Boolean).join(", ") || "Not stated"},
            {label: "Price", value: event.priceLabel ?? "Not stated"},
          ]} />
          <CatchIndexRow title={`Open on ${eventPlatformLabel(event.platform)}`} titleVariant="body-small" subtitle={event.sourceUrl} href={event.sourceUrl} />
          <CatchIndexRow title={`Open ${organizer.name ?? "the organizer"}`} titleVariant="body-small"
            href={`/organizers/${encodeURIComponent(organizer.organizerId)}`} />
        </CatchSection>
        {reasons.length ? (
          <CatchSection title={blocked ? "Why it cannot publish" : "Left for you to check"} dividers="none">
            {reasons.map((reason) => <CatchIndexRow key={reason} title={reason} titleVariant="body-small" />)}
          </CatchSection>
        ) : null}
        {blocked ? null : (
          <CatchStack gap={12}>
            {needsMapLocation(event) ? (
              <CatchStack gap={12}>
                <CatchCheckboxInput label="It has no fixed place, like an online event" value={form.noFixedPlace}
                  onChanged={(noFixedPlace) => change({noFixedPlace})} />
                {form.noFixedPlace ? null : (
                  <CatchField recipe="input" title="Map location" maxLength={60} value={form.mapLocation}
                    onChanged={(mapLocation) => change({mapLocation})}
                    helperText="Latitude, longitude as Google Maps copies a dropped pin, for example 19.0596, 72.8227." />
                )}
                {form.noFixedPlace || event.venue || event.address ? null : (
                  <CatchField recipe="input" title="Venue" maxLength={240} value={form.venueName}
                    onChanged={(venueName) => change({venueName})} helperText="The place name guests will look for." />
                )}
              </CatchStack>
            ) : null}
            {listingEventChecklistItems.map(([key, label]) => <CatchCheckboxInput key={key} label={label} value={form.checklist[key]}
              onChanged={(value) => change({checklist: {...form.checklist, [key]: value}})} />)}
            <CatchField recipe="input" title="Review note" maxLines={3} maxLength={500} value={form.note}
              onChanged={(value) => change({note: value})}
              helperText={reasons.length ? "What you checked, in at least ten characters. It covers each check above." :
                "What you checked, in at least ten characters."} />
          </CatchStack>
        )}
      </CatchStack>
    </CatchSheet>
  );
}

/** What the inbox screen draws from: the controller, with the open item as plain data. */
export type InboxScreenModel = Omit<InboxController, "detail" | "page" | "refresh" | "city" | "setCity" | "refreshItem"> &
  Partial<Pick<InboxController, "refreshItem">> & {
  /** Draws a listing request's own panel (the app shell passes the takedowns feature's). */
  takedownPanel?: (input: {requestId: string; onChanged: () => void}) => ReactNode;
  detail: InboxItemDetail | null;
  detailError: boolean;
  /** The server's own reason, when it gave one. */
  detailErrorText: string | null;
};

/**
 * The Intake inbox: everything waiting on a person, oldest first, with the
 * selected item open beside it (the queue pattern). On a narrow screen the
 * item replaces the list and Back returns to it.
 */
export function InboxScreen({model, selectedItemId, onSelect, uid, canFillIn, canSettleWalkthroughs}: {
  model: InboxScreenModel;
  selectedItemId: string | null;
  onSelect: (itemId: string | null) => void;
  uid: string | null;
  /** Filling in starts a new nomination, which the owner and Sales can do and ops cannot. */
  canFillIn: boolean;
  /** Confirming or cancelling a walkthrough, which support cannot do. */
  canSettleWalkthroughs: boolean;
}) {
  const detail = model.detail;
  return (
    <CatchPaneLayout
      pattern="queue"
      detailOpen={selectedItemId !== null}
      main={<InboxQueue controller={model} uid={uid} selectedItemId={selectedItemId} onSelect={onSelect} />}
      detail={selectedItemId === null ? <CatchEmptyState title="Pick an item" message="What it is, how it got here and the decision open here." /> :
        detail && detail.item.itemId === selectedItemId ?
        <InboxInspector key={detail.item.itemId} controller={model} detail={detail} uid={uid} onClose={() => onSelect(null)} canFillIn={canFillIn}
          canSettleWalkthroughs={canSettleWalkthroughs} /> :
        <CatchAdminLoadBoundary error={model.detailErrorText} onRetry={model.retryDetail} state={model.detailError ? "error" : "loading"}
          rows={4} what="this item">{null}</CatchAdminLoadBoundary>}
    />
  );
}
