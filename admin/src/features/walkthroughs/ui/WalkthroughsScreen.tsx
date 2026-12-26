import {webUrl} from "@catch/brand";
import {
  CatchButton, CatchDock, CatchEmptyState, CatchMetaRow, CatchPaneLayout, CatchSection, CatchStack, CatchTable, CatchText,
  CatchWorkspaceHeader, type CatchMetaEntry, type CatchTableColumn,
} from "@catch/web-ui";
import {useState} from "react";
import {walkthroughConfirmationText, type WalkthroughBooking} from "../../../shared/api/walkthroughsApi";
import type {WalkthroughsController, WalkthroughsView} from "../controllers/useWalkthroughsController";
import {walkthroughState} from "../model/walkthroughHours";
import {renderWalkthroughHoursSheet} from "./WalkthroughHoursSheet";

interface Row {
  key: string;
  who: {title: string; subtitle: string};
  state: {text: string; tone?: "warning" | "success"};
}

// The time leads the second line, not a column of its own: a phone row keeps only the first and last columns.
const columns: CatchTableColumn<Row>[] = [
  {key: "who", label: "Host and time", kind: "title"},
  {key: "state", label: "Where it is", width: "104px"},
];

const views: Array<{value: WalkthroughsView; label: string}> = [{value: "upcoming", label: "Coming up"}, {value: "past", label: "Past"}];

const title = (booking: WalkthroughBooking) => booking.name ?? booking.details.organisation ?? booking.phone;

const dateTime = (value: string) => new Intl.DateTimeFormat("en-IN", {weekday: "short", day: "numeric", month: "short",
  hour: "numeric", minute: "2-digit", timeZone: "Asia/Kolkata"}).format(new Date(value));

/** Walkthroughs hosts booked on the website: who, when, and whether staff confirmed the time with them. */
export function WalkthroughsScreen({controller, selectedId, onSelect}: {
  controller: WalkthroughsController; selectedId: string | null; onSelect: (bookingId: string | null) => void;
}) {
  const {list, bookings, hours, selected, view} = controller;
  const [editing, setEditing] = useState(false);
  const body = list.isError && !list.data ? (
    <CatchEmptyState title="Walkthroughs could not be loaded" message="Nothing was changed."
      actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={() => void list.refetch()} />} />
  ) : !list.data ? <CatchEmptyState title="Loading walkthroughs…" announce="polite" /> :
    !bookings.length ? <CatchEmptyState title={view === "upcoming" ? "No walkthroughs booked" : "No walkthroughs in the last 60 days"}
      message={view === "upcoming" ? "When a host picks a time on the website, it shows here and in the Inbox." : undefined} /> : (
      <CatchTable columns={columns} label="Walkthroughs" rowKey="key" density="compact" selectedKey={selectedId}
        onRowPressed={(row) => onSelect(row.key)} rows={bookings.map((booking): Row => {
          const state = walkthroughState(booking);
          const about = booking.name ? booking.details.organisation : booking.details.whatYouRun;
          return {key: booking.bookingId, who: {title: title(booking), subtitle: [booking.slot.label, about].filter(Boolean).join(" · ")},
            state: {text: state.label, ...(state.tone === "neutral" ? {} : {tone: state.tone})}};
        })} />
    );
  const note = !hours ? null : !hours.enabled ? "booking is off" :
    `${controller.openSlotCount} open ${controller.openSlotCount === 1 ? "time" : "times"} on the website`;
  return <>
    <CatchPaneLayout pattern="queue" detailOpen={selectedId !== null}
      main={<>
        <CatchWorkspaceHeader title="Walkthroughs" count={list.data ? bookings.length : undefined} note={note}
          filters={{chips: views.map(({value, label}) => ({label, selected: view === value, onPressed: () => controller.setView(value)}))}}
          actions={<CatchButton label="Change hours" variant="secondary" size="sm" onPressed={hours ? () => setEditing(true) : null} />} />
        {list.data?.truncated ? <CatchText as="p" tone="secondary" variant="body-small">Showing the first 500 bookings.</CatchText> : null}
        {body}
      </>}
      detail={selected ? <WalkthroughDetail key={selected.bookingId} booking={selected} controller={controller} onClose={() => onSelect(null)} /> :
        selectedId && list.data ? <>
          <CatchWorkspaceHeader title="Walkthrough" back={{label: "Back to walkthroughs", onPressed: () => onSelect(null), close: true}} />
          <CatchEmptyState title="This walkthrough isn't in this list" message="Look under Coming up and Past. Past goes back 60 days." />
        </> : <CatchEmptyState title="Pick a walkthrough" message="Who booked it and how to reach them opens here." />} />
    {editing && hours ? renderWalkthroughHoursSheet({hours, isSaving: controller.isSaving, onClose: () => setEditing(false),
      onSave: controller.saveHours, revision: controller.revision}) : null}
  </>;
}

function facts(booking: WalkthroughBooking): CatchMetaEntry[] {
  const {details, staffConfirmation, cancellation} = booking;
  const state = walkthroughState(booking);
  return [
    {label: "When", value: booking.slot.label},
    {label: "Where it is", value: state.label, ...(state.tone === "neutral" ? {} : {tone: state.tone})},
    {label: "WhatsApp", value: booking.phone},
    {label: "Organization", value: details.organisation ?? "Not given"},
    {label: "Booked", value: dateTime(booking.createdAt)},
    {label: "Moved", value: booking.rescheduleCount === 0 ? "Never" : booking.rescheduleCount === 1 ? "Once" : `${booking.rescheduleCount} times`},
    ...(details.whatYouRun ? [{label: "What they run", value: details.whatYouRun, wide: true}] : []),
    ...(booking.confirmed && staffConfirmation ? [{label: "Confirmed", value: [dateTime(staffConfirmation.at), staffConfirmation.note]
      .filter(Boolean).join(" · "), wide: true}] : []),
    ...(cancellation ? [{label: cancellation.by === "staff" ? "Cancelled by staff" : "Cancelled by the host",
      value: [dateTime(cancellation.at), cancellation.reason].filter(Boolean).join(" · "), wide: true}] : []),
  ];
}

function WalkthroughDetail({booking, controller, onClose}: {
  booking: WalkthroughBooking; controller: WalkthroughsController; onClose: () => void;
}) {
  const [note, setNote] = useState("");
  const [copied, setCopied] = useState(false);
  const message = walkthroughConfirmationText(booking, webUrl);
  const written = note.trim();
  const cancel = {label: "Cancel it", isLoading: controller.isSaving, onPressed: written ? () => controller.cancel(booking, written) : null};
  return <>
    <CatchWorkspaceHeader title={title(booking)} kicker="Walkthroughs" back={{label: "Back to walkthroughs", onPressed: onClose, close: true}} />
    <CatchMetaRow columns={2} entries={facts(booking)} />
    {booking.status === "booked" ? <>
      <CatchSection title="Message to send on WhatsApp" dividers="none">
        <CatchStack gap={12}>
          <CatchText as="p" variant="body">{message}</CatchText>
          <CatchStack direction="row">
            <CatchButton label={copied ? "Copied" : "Copy message"} variant="secondary" size="sm"
              onPressed={() => void navigator.clipboard.writeText(message).then(() => setCopied(true), () => setCopied(false))} />
          </CatchStack>
        </CatchStack>
      </CatchSection>
      <CatchDock recipe="pane"
        note={{label: "Note for the record", placeholder: "Why. Required to cancel.", value: note, onChanged: setNote}}
        {...(booking.confirmed ? {primary: cancel} : {
          primary: {label: "I confirmed it", isLoading: controller.isSaving, onPressed: () => controller.confirm(booking, written)},
          danger: cancel})}
        next={booking.confirmed ? "Cancelling frees the time; nobody is told" : "Send the message first; nothing is sent for you"} />
    </> : null}
  </>;
}
