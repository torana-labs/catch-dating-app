import {
  CatchAvatar,
  CatchBanner,
  CatchButton,
  CatchHeroImage,
  CatchIcon,
  CatchIndexRow,
  CatchSection,
  CatchStack,
  CatchSurface,
  CatchText,
  MapPreview,
} from "@catch/web-ui";
import {Fragment, type ReactNode} from "react";
import {eventPageCopy as copy} from "../../../content/events";
import {listingRequestCopy} from "../../../content/listingRequest";
import {
  eventPageHeadings as headings,
  eventPageKickers as kickers,
  eventPageLayout,
  type EventPageSection,
} from "../../../shared/pages/generated/publicPageLayout";
import type {EventPageView} from "../eventPageModel";

/**
 * The event page, in the order the app shares
 * (contracts/catalogs/public_page_layout.json): each fact in one place, and a
 * section only when the event has something for it. The price and the places
 * left sit with the booking, beside the page.
 */
export function EventPageMain({view, mapImageUrl, onOutboundClick, onShare}: {
  view: EventPageView;
  /** A static map of the meeting point, once the page has a map provider. */
  mapImageUrl?: string;
  onOutboundClick?: (placement: "maps") => void;
  onShare?: () => void;
}) {
  const sections: Record<EventPageSection, ReactNode> = {
    heading: <EventHeading onShare={onShare} view={view} />,
    status: view.status ? <EventStatus status={view.status} /> : null,
    facts: <EventFacts view={view} />,
    description: view.description ? <CatchText as="p" variant="body">{view.description}</CatchText> : null,
    welcome: view.welcome.length ? <EventWelcome welcome={view.welcome} /> : null,
    plan: view.plan ? <EventPlan format={view.format} plan={view.plan} /> : null,
    gettingThere: <EventGettingThere mapImageUrl={mapImageUrl} onMapsClick={() => onOutboundClick?.("maps")} place={view.gettingThere} />,
    goodToKnow: view.goodToKnow.length ? <EventGoodToKnow items={view.goodToKnow} /> : null,
    going: view.going === null ? null : <EventGoing count={view.going} />,
    reviews: view.reviews.length ? <EventReviews reviews={view.reviews} /> : null,
    more: view.more.length ? <EventMore events={view.more} /> : null,
    report: (
      <CatchStack align="start">
        <CatchButton href={`/listings/request/?event=${encodeURIComponent(view.eventId)}`} label={listingRequestCopy.reportLink}
          recipe="text" tone="neutral" />
      </CatchStack>
    ),
  };
  const layout = eventPageLayout[view.status ? "over" : "open"];
  const draw = (ids: readonly EventPageSection[]) => ids.map((id) => <Fragment key={id}>{sections[id]}</Fragment>);
  return (
    <CatchStack gap={40}>
      <CatchStack aria-labelledby="event-title" as="section" gap={20}>{draw(layout.intro)}</CatchStack>
      {draw(layout.body)}
    </CatchStack>
  );
}

/** The photo over the name, or the name in the format's color: the page says it once. */
function EventHeading({view, onShare}: {view: EventPageView; onShare?: () => void}) {
  const {photo} = view;
  const heading = (
    <CatchStack gap={8}>
      <CatchStack align="center" direction="row" gap={12} justify="between">
        <CatchText variant="label-kicker">{view.kicker}</CatchText>
        {onShare ? <CatchButton label={copy.share} leadingIcon="share" onPressed={onShare} size="sm" variant={photo ? "secondary" : "light"} /> : null}
      </CatchStack>
      <CatchText as="h1" id="event-title" variant="page-title">{view.title}</CatchText>
    </CatchStack>
  );
  if (!photo) return <CatchSurface block="spotlight" color={view.format}>{heading}</CatchSurface>;
  return (
    <>
      <CatchHeroImage framed imageUrl={photo.url} semanticLabel={photo.alt} showScrim={false} />
      {heading}
    </>
  );
}

/** An event that is cancelled or over says so before anything else. */
function EventStatus({status}: {status: NonNullable<EventPageView["status"]>}) {
  if (status.kind === "cancelled") return <CatchBanner message={status.body ?? undefined} title={status.title} tone="danger" />;
  return <CatchSurface><CatchText as="p" variant="title-row">{status.title}</CatchText></CatchSurface>;
}

/** Who hosts it, when and where: a row each. */
function EventFacts({view}: {view: EventPageView}) {
  const {organizer, when, where} = view;
  return (
    <CatchSection>
      <CatchIndexRow
        badge={organizer.verified ? {label: copy.verified, tone: "success"} : undefined}
        density="regular"
        href={organizer.path}
        leading={<CatchAvatar imageUrl={organizer.logoUrl} name={organizer.name} recipe="system" size="md" variant="square" />}
        subtitle={organizer.rating ?? undefined}
        title={organizer.name}
        wrap
      />
      <CatchIndexRow density="regular" icon="event" subtitle={when.note} title={when.value} wrap />
      <CatchIndexRow density="regular" icon="location" subtitle={where.note} title={where.value} wrap />
    </CatchSection>
  );
}

/** Coming on your own: the page's one ink spotlight, with what the organizer does so nobody stands alone. */
function EventWelcome({welcome}: {welcome: EventPageView["welcome"]}) {
  return (
    <CatchSurface aria-labelledby="event-welcome" as="section" block="spotlight" color="ink">
      <CatchText tone="info" variant="label-kicker">{kickers.welcome}</CatchText>
      <CatchText as="h2" id="event-welcome" variant="display-sm">{headings.welcome}</CatchText>
      <CatchSection>
        {welcome.map((moment) => <CatchIndexRow density="regular" key={moment.title} subtitle={moment.body} title={moment.title} wrap />)}
      </CatchSection>
    </CatchSurface>
  );
}

/** The plan: each step at its time on a joined line of format markers. */
function EventPlan({plan, format}: {plan: NonNullable<EventPageView["plan"]>; format: EventPageView["format"]}) {
  return (
    <CatchSection dividers="none" timeline title={plan.title}>
      {plan.steps.map((step, index) => (
        <CatchIndexRow
          density="compact"
          key={`${step.marker}-${step.title}`}
          marker={index < plan.steps.length - 1 ? {tone: "format", format, size: 12} : {tone: "ink", size: 12}}
          subtitle={step.body}
          time={step.marker}
          title={step.title}
          value={step.tag}
          wrap
        />
      ))}
    </CatchSection>
  );
}

/** Getting there: the map when there is one, the organizer's directions, and Google Maps in a new tab. */
function EventGettingThere({place, mapImageUrl, onMapsClick}: {
  place: EventPageView["gettingThere"]; mapImageUrl?: string; onMapsClick: () => void;
}) {
  return (
    <CatchSection
      dividers="none"
      footer={(
        <CatchStack align="start">
          <CatchButton href={place.mapsHref} label={copy.gettingThere.openMaps} newTab onPressed={onMapsClick} recipe="text"
            tone="neutral" />
        </CatchStack>
      )}
      title={headings.gettingThere}
    >
      {place.map && mapImageUrl ? <MapPreview coordinate={place.map} fallbackLabel={place.map.alt} framed imageUrl={mapImageUrl} /> : null}
      {place.note ? <CatchText as="p" variant="body">{place.note}</CatchText> : null}
    </CatchSection>
  );
}

/** Good to know: a row for each thing. */
function EventGoodToKnow({items}: {items: EventPageView["goodToKnow"]}) {
  return (
    <CatchSection title={headings.goodToKnow}>
      {items.map((item) => <CatchIndexRow body={item.body} density="regular" key={item.key} title={item.label} wrap />)}
    </CatchSection>
  );
}

/** How many are going; the places left sit with the booking. */
function EventGoing({count}: {count: number}) {
  return (
    <CatchSection title={headings.going.replace("{count}", String(count))}>
      <CatchText as="p" tone="secondary" variant="body">{copy.goingNote}</CatchText>
    </CatchSection>
  );
}

/** What people say: each review with its stars, whether they booked here, and the organizer's reply. */
function EventReviews({reviews}: {reviews: EventPageView["reviews"]}) {
  return (
    <CatchStack gap={0} id="event-reviews">
      <CatchSection title={headings.reviews}>
        {reviews.map((review) => (
          <CatchIndexRow
            badge={review.verified ? {label: copy.reviews.verified, tone: "success"} : {label: copy.reviews.unverified, tone: "neutral"}}
            body={review.body}
            density="roomy"
            key={review.id}
            meta={review.reply}
            subtitle={review.meta}
            title={review.name}
            trailing={(
              <>
                <CatchIcon label={copy.reviews.rated} name="rating" size={16} />
                <CatchText numeric variant="label-action">{review.rating}</CatchText>
              </>
            )}
            wrap
          />
        ))}
      </CatchSection>
    </CatchStack>
  );
}

/** The organizer's next events, a row each. */
function EventMore({events}: {events: EventPageView["more"]}) {
  return (
    <CatchSection title={headings.more}>
      {events.map((event) => (
        <CatchIndexRow
          chevron
          date={event.date ? {day: event.date.month, date: event.date.day, format: event.format} : undefined}
          density="regular"
          href={event.href}
          key={event.href}
          subtitle={event.detail}
          title={event.title}
          value={event.price}
          wrap
        />
      ))}
    </CatchSection>
  );
}

/**
 * The booking card: the price and the places left, then where to book. A
 * Catch event takes the booking steps the page passes; an event sold
 * elsewhere links out to its source. The sticky aside that holds it names the
 * booking landmark, so the card is not one.
 */
export function EventBookingCard({view, catchEntry, onExternalClick}: {
  view: EventPageView;
  catchEntry: ReactNode;
  onExternalClick: () => void;
}) {
  const {booking, price} = view;
  return (
    <CatchSurface block="floating">
      <CatchStack gap={4}>
        <CatchStack align="baseline" direction="row" gap={8} wrap>
          <CatchText as="h2" variant="display-sm">{price.label}</CatchText>
          {price.unit ? <CatchText tone="secondary" variant="body-small">{price.unit}</CatchText> : null}
        </CatchStack>
        {price.places ? <CatchText as="p" tone="secondary" variant="body-small">{price.places}</CatchText> : null}
      </CatchStack>
      {booking.kind === "catch" ? catchEntry : (
        <CatchStack gap={12}>
          <CatchText as="p" tone="secondary" variant="body-small">{copy.booking.externalNote(booking.label)}</CatchText>
          <CatchButton fill href={booking.url} label={copy.booking.externalAction(booking.label)} newTab
            onPressed={onExternalClick} trailingIcon="openExternal" />
        </CatchStack>
      )}
    </CatchSurface>
  );
}
