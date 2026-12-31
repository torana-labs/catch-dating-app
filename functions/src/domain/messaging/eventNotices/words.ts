import {BRAND} from "../../../platform/generated/brand";
import type {EventDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {destinationPath, eventDestination} from
  "../../../platform/links/destinations";
import {eventTitleLabel} from "../../../platform/profiles/eventLabels";
import {eventActivityNotificationCopy} from
  "../../../platform/push/notifications";
import {leadFirstName, type CatchTemplateName} from
  "../catchMessaging/catchTemplates";
import {DEFAULT_SCOPE_TIMEZONE} from "../moments/momentPlanning";
import type {RenderedMessage} from "../transactional/registry";
import {appNotices, type NoticeKind} from "./people";

// The words of every notice about an event. The headline and the first
// sentence are the app notification's own (contracts/app), so a guest reads
// the same news whichever way it comes.

const TEMPLATES: Readonly<Record<NoticeKind, CatchTemplateName>> = {
  booked: "event_booking_confirmed",
  changed: "event_details_changed",
  cancelled: "event_cancelled",
  reminder: "event_starts_soon",
};

/** An event's start as its own clock and zone show it. */
export function eventTimeLabel(event: EventDocument): string {
  const part = (options: Intl.DateTimeFormatOptions) =>
    new Intl.DateTimeFormat("en-US", options)
      .format(event.startTime.toMillis()).replace(/\s/gu, " ");
  const format = (timeZone: string) => [
    part({timeZone, weekday: "short", month: "long", day: "numeric"}),
    part({timeZone, hour: "numeric", minute: "2-digit",
      timeZoneName: "short"})].join(", ");
  try {
    return format(event.eventTimezone || DEFAULT_SCOPE_TIMEZONE);
  } catch {
    return format(DEFAULT_SCOPE_TIMEZONE);
  }
}

const placeLabel = (event: EventDocument): string =>
  event.meetingLocation?.name?.trim() || event.meetingPoint?.trim() ||
    "Venue to be confirmed";

/** WhatsApp refuses a variable with a line break or a run of spaces. */
const oneLine = (value: string): string =>
  value.replace(/\s+/gu, " ").trim();

/**
 * One notice, as an email and as our approved WhatsApp template.
 * @param {object} input The news, the event as it is now, and the guest.
 * @return {RenderedMessage} The content for each lane.
 */
export function renderEventNotice({kind, eventId, event, organizerName,
  guestName, waiting, places}: {
  kind: NoticeKind;
  eventId: string;
  event: EventDocument;
  organizerName: string | null;
  guestName: string | null;
  /** On the waitlist, rather than holding a place. */
  waiting: boolean;
  /** Places held on this one booking. */
  places: number;
}): RenderedMessage {
  const copy = eventActivityNotificationCopy(appNotices[kind], event);
  const title = oneLine(eventTitleLabel(event));
  const when = eventTimeLabel(event);
  const where = oneLine(placeLabel(event));
  const organizer = oneLine(organizerName ?? "the organizer");
  const link = `${BRAND.web.origin}` +
    destinationPath(eventDestination("event", eventId));
  const cancelled = kind === "cancelled";
  const why = waiting ? `you ${cancelled ? "were" : "are"} on the waitlist ` +
    `for ${title}` : `you ${cancelled ? "had" : "have"} a place at ${title}`;
  const firstName = leadFirstName(guestName);
  return {
    email: {
      subject: `${copy.title}: ${title}`,
      text: [
        `Hi ${firstName},`,
        "",
        copy.body,
        "",
        `Event: ${title}`,
        `When: ${when}`,
        `Where: ${where}`,
        ...(kind === "booked" && places > 1 ? [`Places: ${places}`] : []),
        "",
        ...(cancelled ? [] : [`See your event here: ${link}`, ""]),
        `You're getting this because ${why}. ${BRAND.name} sends it for ` +
          `${organizer}. For questions about the event, contact them ` +
          "directly.",
      ].join("\n"),
    },
    whatsapp: {
      template: TEMPLATES[kind],
      variables: {
        first_name: firstName,
        event_name: title,
        event_time: when,
        event_place: where,
        organizer_name: organizer,
        ...(cancelled ? {} : {event_link: link}),
      },
    },
  };
}
