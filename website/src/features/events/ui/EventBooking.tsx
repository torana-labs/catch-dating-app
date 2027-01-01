import {CatchStack, CatchStickyAside, CatchText} from "@catch/web-ui";
import type {ReactNode} from "react";
import {eventPageCopy as copy} from "../../../content/events";
import type {EventPageView} from "../model/eventPageModel";
import {EventBookingCard} from "./sections/EventPageSections";

/**
 * The event page's booking (CAT-252), as the board places it: from 840px the
 * card sticks beside the page; on a phone a docked bar shows the price, the
 * date and the places left, and opens the card in a sheet. A price that goes
 * up takes the date's place in the bar: the page shows the date already.
 */
export function EventBooking({view, catchEntry, onExternalClick}: {
  view: EventPageView;
  /** A Catch event's booking steps. */
  catchEntry: ReactNode;
  onExternalClick: () => void;
}) {
  const {booking, price} = view;
  const external = booking.kind === "external";
  return (
    <CatchStickyAside
      closeLabel={copy.booking.close}
      dock={(
        <CatchStack gap={2}>
          <CatchText variant="title-row">{[price.label, price.unit].filter(Boolean).join(" ")}</CatchText>
          <CatchText maxLines={2} tone="secondary" variant="body-meta">
            {(price.note ? [price.places, price.note] :
              [price.when, external ? copy.ticketsOn(booking.label) : price.places]).filter(Boolean).join(" · ")}
          </CatchText>
        </CatchStack>
      )}
      label={copy.booking.label}
      openLabel={external ? copy.booking.getTickets : copy.booking.book}
      sheetTitle={view.title}
    >
      <EventBookingCard catchEntry={catchEntry} onExternalClick={onExternalClick} view={view} />
    </CatchStickyAside>
  );
}
