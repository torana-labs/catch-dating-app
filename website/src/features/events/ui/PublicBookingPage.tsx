import {CatchSkeleton, CatchText} from "@catch/web-ui";
import {useEffect, useState} from "react";
import {useParams, useSearchParams} from "react-router";
import {publicCheckoutCopy as copy} from "../../../content/events";
import {GuestEventEntry} from "./GuestEventEntry";
import {PublicPaidEventRegistration} from "./PublicPaidEventRegistration";
import {EventBookingFrame} from "../../../shared/site/EventBookingFrame";

const eventIdPattern = /^[A-Za-z0-9_:-]{1,180}$/u;
const paymentIdPattern = /^pp_[a-f0-9]{32}$/u;

/** Whether the event still has a public page to book on. */
async function eventPageExists(path: string): Promise<boolean> {
  try {
    // A receipt's address holds a payment ID, so the check says nothing of where it came from.
    return (await fetch(path, {method: "HEAD", credentials: "omit", referrerPolicy: "no-referrer"})).ok;
  } catch {
    return false;
  }
}

function replaceLocation(path: string) {
  window.location.replace(path);
}

/**
 * The old booking link (CAT-252). The event page's booking card does what
 * this page did, so the link goes there. A payment receipt stays here: a
 * listing can close or disappear while its guest still needs the receipt,
 * and a payment ID never goes onto a cached public page. It links to the event
 * page while there is one. So does a booking
 * whose event has no public page any more, with no more event detail than
 * this page ever showed.
 */
export function PublicBookingPage({pageExists = eventPageExists, redirect = replaceLocation}: {
  pageExists?: (path: string) => Promise<boolean>;
  redirect?: (path: string) => void;
} = {}) {
  const {eventId = ""} = useParams<{eventId: string}>();
  const [search] = useSearchParams();
  const paymentId = search.get("payment");
  const valid = eventIdPattern.test(eventId) && (paymentId === null || paymentIdPattern.test(paymentId));
  const eventPath = `/events/${encodeURIComponent(eventId)}/`;
  const [stayed, setStayed] = useState(false);
  const [linkedPath, setLinkedPath] = useState<string | null>(null);
  useEffect(() => {
    if (!valid) return undefined;
    let active = true;
    void pageExists(eventPath).then((exists) => {
      if (!active) return;
      if (paymentId !== null) setLinkedPath(exists ? eventPath : null);
      else if (exists) redirect(eventPath);
      else setStayed(true);
    });
    return () => {
      active = false;
    };
  }, [eventPath, pageExists, paymentId, redirect, valid]);

  return (
    <EventBookingFrame body={copy.bookingBody} title={copy.bookingTitle}>
      {!valid ? <CatchText as="p" role="status" variant="body">{copy.unavailable}</CatchText> :
        paymentId !== null ? (
          <PublicPaidEventRegistration allowNewBookings={false} eventHref={linkedPath ?? undefined} eventId={eventId} initialPaymentId={paymentId}
            inviteToken={null} key={`${eventId}:${paymentId}`} />
        ) : stayed ? <GuestEventEntry eventId={eventId} /> : <CatchSkeleton count={3} label={copy.loading} shape="rows" />}
    </EventBookingFrame>
  );
}
