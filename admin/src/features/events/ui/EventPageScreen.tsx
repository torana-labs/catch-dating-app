import {brand} from "@catch/brand";
import type {ReactNode} from "react";
import {
  CatchStack,
  CatchIndexRow,
  CatchMetaRow,
  CatchPageTabBar,
  CatchPaneLayout,
  CatchSection,
  CatchText,
  CatchTopBar,
  CatchViewport,
  type CatchMetaEntry,
  type CatchTopBarProps,
  CatchAdminLoadBoundary,
} from "@catch/web-ui";
import {eventWhenLabel} from "../../../shared/domain/recordDates";
import {
  eventBookedLabel,
  eventOriginLabel,
  eventPriceLabel,
  eventStatusLabel,
  type ToneText,
} from "../model/eventRecordLabels";
import type {EventPageRecord} from "../controllers/useEventPageController";

/** Overview for every event; Page edits a Catch event; Takedown removes a public imported event. */
export type EventPageTab = "overview" | "page" | "takedown";

function fact(label: string, value: string, tone?: ToneText["tone"]): CatchMetaEntry {
  return tone === "success" || tone === "warning" || tone === "danger" ?
    {label, value, tone} : {label, value};
}

function organizerRow(name: string, onOpen: () => void) {
  return (
    <CatchSection dividers="none" title="Organizer">
      <CatchIndexRow
        onTap={onOpen}
        title={name}
        titleVariant="body-small"
        trailing={<CatchText as="span" tone="primary" variant="label-action">Open</CatchText>}
      />
    </CatchSection>
  );
}

function catchOverview(record: Extract<EventPageRecord, {source: "catch"}>, onOpenOrganizer: (id: string) => void) {
  const event = record.event;
  const status = eventStatusLabel(event.status === "cancelled" ? "cancelled" :
    event.bookedCount >= event.capacityLimit ? "full" : "live");
  const facts = [
    fact("Organizer", event.organizerName ?? event.organizerId),
    fact("When", eventWhenLabel(event.startTime)),
    fact("Where", event.meetingPoint),
    fact("Format", event.eventFormat.label),
    fact("Tickets", eventPriceLabel(event)),
    fact("Source", `Made in ${brand.name}`),
    fact("Status", status.text, status.tone),
    fact("In search", event.searchIndexStatus === "indexed" ? "Indexed" : "Not indexed yet",
      event.searchIndexStatus === "indexed" ? null : "warning"),
  ];
  const bookings = (
    <CatchSection title="Bookings">
      <CatchIndexRow title="Booked" titleVariant="body-small" trailing={<CatchText as="span" variant="label-action">{eventBookedLabel(event)}</CatchText>} />
      <CatchIndexRow title="Waitlist" titleVariant="body-small" trailing={<CatchText as="span" variant="label-action">{String(event.waitlistedCount)}</CatchText>} />
      <CatchIndexRow title="Checked in" titleVariant="body-small" trailing={<CatchText as="span" variant="label-action">{String(event.checkedInCount)}</CatchText>} />
    </CatchSection>
  );
  return {main: <CatchStack gap={32}><CatchMetaRow entries={facts} />{bookings}</CatchStack>,
    organizer: organizerRow(event.organizerName ?? event.organizerId, () => onOpenOrganizer(event.organizerId)),
    aside: event.cancellationReason ? (
      <CatchSection dividers="none" title="Canceled">
        <CatchText as="p" variant="body-small">{event.cancellationReason}</CatchText>
      </CatchSection>
    ) : null};
}

function importedOverview(record: Extract<EventPageRecord, {source: "imported"}>, onOpenOrganizer: (id: string) => void) {
  const event = record.event;
  const status = eventStatusLabel(event.status === "cancelled" ? "cancelled" :
    event.publicationStatus === "draft" ? "needsCheck" :
      event.publicationStatus === "public" ? "live" : "removed");
  const facts = [
    fact("Organizer", event.canonicalHostId),
    fact("When", eventWhenLabel(event.startTime)),
    fact("Where", event.meetingPoint),
    fact("Tickets", event.priceDisplayText ?? "On the source page"),
    fact("Source", eventOriginLabel({source: "imported", platform: event.platform})),
    fact("Status", status.text, status.tone),
  ];
  const checks = (
    <CatchSection title="Checks">
      <CatchIndexRow
        subtitle={event.importPolicyAcknowledged ? "The import policy was acknowledged" : "Not acknowledged yet"}
        title="Import policy"
        titleVariant="body-small"
      />
      <CatchIndexRow
        subtitle={event.ownerSafeCopyReviewed ? "Reviewed" : "Not reviewed yet"}
        title="Copy the organizer would sign off"
        titleVariant="body-small"
      />
      <CatchIndexRow
        subtitle={event.duplicateCandidateCount === 0 ? "None found" :
          `${event.duplicateCandidateCount} other listings of the same event`}
        title="Duplicates"
        titleVariant="body-small"
      />
    </CatchSection>
  );
  return {main: <CatchStack gap={32}><CatchMetaRow entries={facts} />{checks}</CatchStack>, aside: null,
    organizer: organizerRow(event.canonicalHostId, () => onOpenOrganizer(event.canonicalHostId))};
}

/**
 * One event's page in the reading pattern: its facts and bookings, and for an event made in
 * Catch a Page tab that edits it. Imported events link to the page they came from.
 */
export function EventPageScreen({
  loadError,
  onRetry,
  onBack,
  onOpenOrganizer,
  onTabChanged,
  editor,
  pageEditor,
  pilots,
  record,
  tab,
}: {
  loadError: string | null;
  onRetry: () => void;
  onBack: () => void;
  onOpenOrganizer: (organizerId: string) => void;
  onTabChanged: (tab: EventPageTab) => void;
  /** The Page tab of a Catch event: its form, what sits beside it, and the top bar's Save and Discard. */
  editor?: {main: ReactNode; aside: ReactNode; topBar: Pick<CatchTopBarProps, "action" | "button">} | null;
  /** The Takedown tab's review for an imported event. */
  pageEditor: ReactNode;
  /** Overview's pilot review for a Catch event. */
  pilots?: ReactNode;
  record: EventPageRecord | null;
  tab: EventPageTab;
}) {
  const sourceUrl = record?.source === "imported" ? record.event.primaryExternalUrl ?? record.event.eventUrl : null;
  const top = (
    <CatchTopBar
      action={tab === "page" && editor ? editor.topBar.action : undefined}
      button={tab === "page" && editor ? editor.topBar.button : sourceUrl ? {
        href: sourceUrl,
        label: eventOriginLabel({source: "imported",
          platform: record?.source === "imported" ? record.event.platform : null}).replace("From", "Open on"),
        newTab: true,
        variant: "secondary",
      } : undefined}
      back={{label: "Back to events", onPressed: onBack}}
      kicker="Events"
      title={record?.event.title ?? "Event"}
      variant="tool"
    />
  );
  if (!record) {
    return (
      <>
        {top}
        <CatchPaneLayout
          main={<CatchAdminLoadBoundary error={loadError} onRetry={onRetry} state={loadError ? "error" : "loading"} what="the event">{null}</CatchAdminLoadBoundary>}
          pattern="reading"
        />
      </>
    );
  }
  const editorTab = record.source === "catch" ? {value: "page", label: "Page"} :
    record.event.publicationStatus === "public" ? {value: "takedown", label: "Takedown"} : null;
  const tabs = editorTab ? (
    <CatchPageTabBar
      label="Event"
      onChanged={(value) => onTabChanged(value as EventPageTab)}
      options={[{value: "overview", label: "Overview"}, editorTab]}
      selected={tab}
      size="sm"
    />
  ) : null;
  if (tab === "page" && editor) {
    // Its own viewport keeps Save, the checks and the changes on screen down a long form.
    return (
      <CatchViewport fill="parent" register="quiet" topBar={top}>
        <CatchPaneLayout
          aside={editor.aside}
          main={<CatchStack gap={28}>{tabs}{editor.main}</CatchStack>}
          pattern="reading"
        />
      </CatchViewport>
    );
  }
  if (editorTab && tab === editorTab.value) {
    return (
      <>
        {top}
        {tabs}
        {pageEditor}
      </>
    );
  }
  const body = record.source === "catch" ? catchOverview(record, onOpenOrganizer) :
    importedOverview(record, onOpenOrganizer);
  return (
    <>
      {top}
      <CatchPaneLayout
        aside={<CatchStack gap={32}>{body.organizer}{body.aside}{pilots}</CatchStack>}
        main={<CatchStack gap={28}>{tabs}{body.main}</CatchStack>}
        pattern="reading"
      />
    </>
  );
}
