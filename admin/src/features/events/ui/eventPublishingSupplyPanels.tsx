import {
  CatchBadge,
  CatchButton,
  CatchCheckboxInput,
  CatchField,
  CatchMetaRow,
  CatchNotice,
  CatchSection,
  CatchStack,
} from "@catch/web-ui";
import {useState} from "react";
import {formatMinorAmount} from "../../../shared/config/money";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import type {AdminExternalEventListRow} from "../../../shared/types/adminTypes";
import {type ExternalEventTakedownRequest} from "../controllers/useEventPublishingController";
import {externalEventNeedsReview, formatEventLabel} from "../controllers/eventPublishingHelpers";

function ExternalEventSupplyDetail({event}: {event: AdminExternalEventListRow}) {
  const needsReview = externalEventNeedsReview(event);
  const links = [
    {href: event.eventUrl, label: "Event page", name: `Open external event page for ${event.title}`},
    {href: event.sourceUrl, label: "Source page", name: `Open source page for ${event.title}`},
    {href: event.primaryExternalUrl, label: "Primary outbound", name: `Open primary outbound link for ${event.title}`},
  ].filter((link, index, all) => link.href && all.findIndex((other) => other.href === link.href) === index);
  return (
    <>
      <CatchSection dividers="none" note={event.publicationStatus} title="Event record">
        <CatchStack gap={16}>
          <CatchStack direction="row" gap={8} wrap>
            <CatchBadge
              label={needsReview ? "review open" : "reviewed"}
              recipe="status"
              tone={needsReview ? "neutral" : "success"}
            />
            <CatchBadge label={`import policy ${event.importPolicyAcknowledged ? "ok" : "open"}`} />
            <CatchBadge label={`owner-safe copy ${event.ownerSafeCopyReviewed ? "ok" : "open"}`} />
            <CatchBadge label={`${event.duplicateCandidateCount} duplicate candidates`} />
            <CatchBadge label={event.availability} />
          </CatchStack>
          <CatchMetaRow
            entries={facts([
              ["Event", event.title],
              ["Record", event.targetPath],
              ["Canonical organizer", event.canonicalHostId],
              ["City", event.citySlug],
              ["Starts", formatDateTime(event.startTime)],
              ["Ends", formatDateTime(event.endTime)],
              ["Venue", event.meetingPoint],
              ["Activity", formatEventLabel(event.activityKind)],
              ["Format", formatEventLabel(event.interactionModel)],
              ["Price", event.priceDisplayText ?? formatExternalMoney(event)],
            ])}
          />
          <CatchStack direction="row" gap={8} wrap>
            {links.map((link) => (
              <CatchButton
                href={link.href ?? undefined}
                key={link.label}
                label={link.label}
                newTab
                semanticsLabel={link.name}
                size="sm"
                trailingIcon="openExternal"
                variant="secondary"
              />
            ))}
          </CatchStack>
        </CatchStack>
      </CatchSection>
      <CatchSection dividers="none" title="Source record">
        <CatchMetaRow
          entries={facts([
            ["Platform", event.platform],
            ["Source key", event.sourceEventKey],
            ["Candidate", event.candidateId],
            ["Normalized key", event.normalizedEventKey],
            ["Primary candidate", event.primaryCandidateId],
            ["Review batch", event.reviewBatchId],
            ["Reviewer", event.reviewer],
            ["Decided", event.decidedAt],
          ])}
        />
      </CatchSection>
    </>
  );
}

function ExternalEventTakedownPanel({
  event,
  isSubmitting,
  onTakedown,
}: {
  event: AdminExternalEventListRow | null;
  isSubmitting: boolean;
  onTakedown: (request: ExternalEventTakedownRequest) => Promise<boolean>;
}) {
  const operationPending = useAdminOperationPending();
  const [reviewNote, setReviewNote] = useState("");
  const [checklist, setChecklist] = useState({
    sourceStatusReviewed: false,
    takedownAuthorityReviewed: false,
    downstreamVisibilityReviewed: false,
  });
  if (!event || event.publicationStatus !== "public") return null;
  const locked = isSubmitting || operationPending;
  const ready = Boolean(reviewNote.trim()) && Object.values(checklist).every(Boolean);
  const check = (key: keyof typeof checklist) => locked ? null : (checked: boolean) =>
    setChecklist((current) => ({...current, [key]: checked}));

  return (
    <CatchSection dividers="none" title="Takedown">
      <CatchStack gap={16}>
        <CatchNotice
          body="This keeps the event and immutable receipts for audit, but marks the public projection removed and cancelled."
          recipe="inline"
          title="Remove from external discovery"
          tone="warning"
        />
        <CatchField
          inputHint="State what changed at the official source and why removal is authorized."
          inputMode={locked ? "inactive" : "editable"}
          maxLines={4}
          onChanged={setReviewNote}
          recipe="input"
          title="Takedown review note"
          value={reviewNote}
        />
        <CatchCheckboxInput
          label="Official source status reviewed"
          onChanged={check("sourceStatusReviewed")}
          value={checklist.sourceStatusReviewed}
        />
        <CatchCheckboxInput
          label="Takedown authority reviewed"
          onChanged={check("takedownAuthorityReviewed")}
          value={checklist.takedownAuthorityReviewed}
        />
        <CatchCheckboxInput
          label="Downstream app and web visibility reviewed"
          onChanged={check("downstreamVisibilityReviewed")}
          value={checklist.downstreamVisibilityReviewed}
        />
        <CatchStack direction="row">
          <CatchButton
            label="Remove external event"
            onPressed={locked || !ready ? null : () => void onTakedown({eventId: event.eventId, reviewNote, checklist})}
            size="sm"
            status={isSubmitting ? "loading" : "idle"}
            variant="danger"
          />
        </CatchStack>
      </CatchStack>
    </CatchSection>
  );
}

/** Label and value pairs as a record's facts; an empty value reads "none". */
function facts(entries: ReadonlyArray<readonly [string, string | null | undefined]>) {
  return entries.map(([label, value]) => ({label, value: value || "none"}));
}

function formatDateTime(value: string | null | undefined): string {
  if (!value) return "none";
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return new Intl.DateTimeFormat("en-IN", {
    dateStyle: "medium",
    timeStyle: "short",
  }).format(date);
}

function formatExternalMoney(row: {
  currency: string;
  parsedPriceInPaise: number | null;
}): string {
  if (row.parsedPriceInPaise === null) return "none";
  return formatMinorAmount(row.parsedPriceInPaise, row.currency);
}

export const eventPublishingSupplyPanels = {
  ExternalEventSupplyDetail,
  ExternalEventTakedownPanel,
};
