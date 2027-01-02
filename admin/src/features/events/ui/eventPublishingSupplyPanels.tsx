import {dateTime, readerTimeZone} from "@catch/web-data/dates";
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
import {externalEventNeedsReview, formatEventLabel} from "../model/eventPublishingHelpers";

const publicationLabels: Record<AdminExternalEventListRow["publicationStatus"], string> = {
  draft: "Only we see it", public: "Public", archived: "Put away", removed: "Taken down",
};

function ExternalEventSupplyDetail({event}: {event: AdminExternalEventListRow}) {
  const needsReview = externalEventNeedsReview(event);
  const links = [
    {href: event.eventUrl, label: "Event page", name: `Open the event page for ${event.title}`},
    {href: event.sourceUrl, label: "Where we found it", name: `Open where we found ${event.title}`},
    {href: event.primaryExternalUrl, label: "Where guests book", name: `Open where guests book ${event.title}`},
  ].filter((link, index, all) => link.href && all.findIndex((other) => other.href === link.href) === index);
  return (
    <>
      <CatchSection dividers="none" note={publicationLabels[event.publicationStatus]} title="The event">
        <CatchStack gap={16}>
          <CatchStack direction="row" gap={8} wrap>
            <CatchBadge
              label={needsReview ? "To check" : "Checked"}
              tone={needsReview ? "neutral" : "success"}
            />
            <CatchBadge label={event.importPolicyAcknowledged ? "Import rules agreed" : "Import rules not agreed yet"} />
            <CatchBadge label={event.ownerSafeCopyReviewed ? "Words checked" : "Words not checked yet"} />
            {event.duplicateCandidateCount > 0 ? <CatchBadge label={`${event.duplicateCandidateCount} may be the same event`} /> : null}
            <CatchBadge label="Booked on the organizer's site" />
          </CatchStack>
          <CatchMetaRow
            entries={facts([
              ["Event", event.title],
              
              ["Organizer ID", event.canonicalHostId],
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
      <CatchSection dividers="none" title="For engineers">
        <CatchMetaRow
          entries={facts([
            ["Platform", event.platform],
            ["Key at the source", event.sourceEventKey],
            ["Candidate", event.candidateId],
            ["Our key", event.normalizedEventKey],
            ["Main candidate", event.primaryCandidateId],
            ["Batch", event.reviewBatchId],
            ["Checked by", event.reviewer],
            ["Checked", formatDateTime(event.decidedAt)],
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
    <CatchSection dividers="none" title="Take it down">
      <CatchStack gap={16}>
        <CatchNotice
          body="The event comes off our website and app and shows as canceled there. We keep the record. You can't put it back, and nobody who saved it is told."
          recipe="inline"
          title="Guests won't find it with us any more"
          tone="warning"
        />
        <CatchField
          inputHint="What changed on the organizer's own page, and who asked for this."
          inputMode={locked ? "inactive" : "editable"}
          maxLines={4}
          onChanged={setReviewNote}
          recipe="input"
          title="Why"
          value={reviewNote}
        />
        <CatchCheckboxInput
          label="I looked at the organizer's own page today"
          onChanged={check("sourceStatusReviewed")}
          value={checklist.sourceStatusReviewed}
        />
        <CatchCheckboxInput
          label="The person who asked may ask for this, or the page shows it is off"
          onChanged={check("takedownAuthorityReviewed")}
          value={checklist.takedownAuthorityReviewed}
        />
        <CatchCheckboxInput
          label="I know where it shows now: website, app or both"
          onChanged={check("downstreamVisibilityReviewed")}
          value={checklist.downstreamVisibilityReviewed}
        />
        <CatchStack direction="row">
          <CatchButton
            label="Take the event down"
            onPressed={locked || !ready ? null : () => void onTakedown({eventId: event.eventId, reviewNote, checklist})}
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
  return dateTime(date, readerTimeZone);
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
