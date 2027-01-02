import {CatchNotice, CatchNoticeRegion, CatchRoot, CatchStack, CatchSurface, type CatchNoticeData} from "@catch/web-ui";
import {useEffect, useMemo, useRef, useState, type ReactNode} from "react";
import {activeMarket, websiteCities, websiteCountries} from "@content/markets";
import {trackEventPageViewed} from "../../../shared/analytics/analytics";
import {eventPageCopy as copy, guestEventCopy} from "../../../content/events";
import {recordEventInviteLinkOpen} from "../../../shared/firebase/firebase";
import {eventInviteSessionId, eventInviteToken} from "../../../shared/eventInviteAttribution";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain, type SiteCityLinks} from "../../../shared/site";
import {observeOrganizerPageView, trackOrganizerAnalytics} from "../../organizers/model/analytics";
import {observeOrganizerProviders} from "../../organizers/model/observeOrganizerProviders";
import type {HostListing} from "../../organizers/model/types";
import {EventBooking} from "./EventBooking";
import {GuestEventEntry} from "./GuestEventEntry";
import {buildEventPageView, type EventPageData, type EventPageView} from "../model/eventPageModel";
import {EventPageMain} from "./sections/EventPageSections";

/**
 * The public event page on the white ground, as the RbWebEventV2 board: the
 * site top bar, then a reading lane beside the booking card, then the site
 * footer. It renders from its eventPublicPage read model.
 * `listing` is the organizer listing the analytics observers still read;
 * `mapImageUrl` is the server's map of the meeting point while maps are on.
 */
export function EventDetailPage({cityLinks, page, listing, mapImageUrl}: {
  /** The event's city's pages, for the header and footer. */
  cityLinks?: SiteCityLinks;
  page: EventPageData; listing: HostListing; mapImageUrl?: string;
}) {
  const view = useMemo(() => buildEventPageView(page), [page]);
  const {eventId} = view;
  useEffect(() => observeOrganizerPageView(listing, "eventView", "event_detail", eventId), [listing, eventId]);
  const tracking = page.tracking ?? null;
  useEffect(() => observeOrganizerProviders(listing, eventId, {tracking}), [listing, eventId, tracking]);
  const inviteToken = eventInviteToken();
  useEffect(() => {
    if (!inviteToken) return;
    void recordEventInviteLinkOpen({
      eventId,
      inviteLinkId: inviteToken,
      surface: "marketingWeb",
      sessionId: eventInviteSessionId(),
    }).catch(() => undefined);
  }, [eventId, inviteToken]);
  const notices = useNotice();
  const paid = page.item.source === "catch" && page.item.event.registrationMode === "paid";
  // The ad tags' view of this page: the event, its activity, the city
  // it is held in and the Catch ticket price, in the event's own currency, when the
  // page shows one.
  const activityKind = page.item.event.activityKind;
  const city = (page.item.source === "catch" ? page.item.event.city : undefined) ?? page.organizer.city;
  const ticketPaise = page.item.source === "catch" && paid && !page.item.event.priceHidden ?
    page.item.event.amountPaise ?? null : null;
  const currency = (page.item.source === "catch" ? page.item.event.currency : undefined) ?? cityCurrency(city);
  useEffect(() => {
    trackEventPageViewed({eventId, activityKind, city, amountPaise: ticketPaise, currency});
  }, [eventId, activityKind, city, ticketPaise, currency]);

  async function share() {
    const url = `${window.location.origin}${view.path}`;
    try {
      if (navigator.share) {
        await navigator.share({title: view.title, url});
        return;
      }
      await navigator.clipboard.writeText(url);
      notices.show({id: "share", title: copy.shareCopied, message: url, tone: "success"});
    } catch (error) {
      // A dismissed share sheet is not a failure.
      if (error instanceof DOMException && error.name === "AbortError") return;
      notices.show({id: "share", title: copy.shareFailed, tone: "warning"});
    }
  }

  function trackBookingClick() {
    trackOrganizerAnalytics(listing, "outboundClick", "external_event_booking", eventId);
  }

  return (
    <EventPageFrame
      booking={(
        <EventBooking
          catchEntry={<GuestEventEntry event={view.calendar ?? undefined} eventId={eventId} key={eventId}
            startLabel={paid ? guestEventCopy.book : guestEventCopy.register} terms={view.terms ?? undefined} />}
          onExternalClick={trackBookingClick}
          view={view}
        />
      )}
      cityLinks={cityLinks}
      mapImageUrl={mapImageUrl}
      onShare={() => void share()}
      view={view}
    >
      {notices.current ? (
        <CatchNoticeRegion label={copy.share}>
          <CatchNotice dismissLabel={guestEventCopy.close} notice={notices.current} onDismiss={notices.dismiss} />
        </CatchNoticeRegion>
      ) : null}
    </EventPageFrame>
  );
}

/**
 * The page around the event: the site top bar, the event beside the booking
 * rail, then the site footer (owner decision, 14 Nov 2026). There is no
 * breadcrumb row: it would name the event a second time above its heading. Stories render it with a
 * stand-in for the booking steps.
 */
export function EventPageFrame({booking, children, cityLinks, mapImageUrl, onShare, view}: {
  booking: ReactNode;
  children?: ReactNode;
  cityLinks?: SiteCityLinks;
  mapImageUrl?: string;
  onShare?: () => void;
  view: EventPageView;
}) {
  const page = <EventPageMain mapImageUrl={mapImageUrl} onShare={onShare} view={view} />;
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader newToCity={cityLinks?.newToCity} whatsOnHref={cityLinks?.whatsOnHref} />
      <WebsitePageMain id="event-detail">
        {/*
          * The band is the page container the booking aside measures to dock on a phone,
          * at the site's content width. From expanded up the booking keeps a 380px rail that
          * sticks while the page scrolls, and the page takes the rest (RbWebEventV2, E1).
          * An event that is over or cancelled has no booking: its column stands in the middle.
          */}
        <CatchSurface bandWidth={view.status ? "reading" : undefined} block="band" padding="compact">
          {view.status ? page : (
            <CatchStack collapseBelow="expanded" direction="row" gap={48} railWidth="narrow" stickyRail>
              {page}
              {booking}
            </CatchStack>
          )}
        </CatchSurface>
      </WebsitePageMain>
      <PublicSiteFooter cityFormats={cityLinks?.cityFormats} exploreHref={cityLinks?.whatsOnHref} />
      {children}
    </CatchRoot>
  );
}

/**
 * The currency for a page snapshot that carries none: the market catalog's
 * currency for the event's city, else the active market's.
 */
function cityCurrency(city: string): string {
  const key = city.trim().toLocaleLowerCase("en");
  const listed = key ? websiteCities.find((item) =>
    [item.label, ...item.aliases].some((label) => label.toLocaleLowerCase("en") === key)) : undefined;
  return websiteCountries.find((country) => country.isoCode === listed?.countryIsoCode)?.currencyCode ??
    activeMarket.currencyCode;
}

/** One notice at a time, dismissed after a short read. */
function useNotice() {
  const [current, setCurrent] = useState<CatchNoticeData | null>(null);
  const timer = useRef<number | undefined>(undefined);
  useEffect(() => () => window.clearTimeout(timer.current), []);
  return {
    current,
    show(notice: CatchNoticeData) {
      window.clearTimeout(timer.current);
      setCurrent(notice);
      timer.current = window.setTimeout(() => setCurrent(null), 4000);
    },
    dismiss() {
      window.clearTimeout(timer.current);
      setCurrent(null);
    },
  };
}
