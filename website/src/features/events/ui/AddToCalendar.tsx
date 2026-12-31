import {CatchButton} from "@catch/web-ui";
import {eventCalendarCopy as copy} from "../../../content/events";
import {saveEventToCalendar, type CalendarEvent} from "../model/eventCalendar";

/** A booked guest's calendar file: the event's name, times and place. */
export function AddToCalendar({event}: {event: CalendarEvent}) {
  return <CatchButton fullWidth label={copy.add} leadingIcon="addToCalendar" onPressed={() => saveEventToCalendar(event)}
    variant="secondary" />;
}
