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
import type {ReactNode} from "react";
import {eventPageCopy as copy} from "../../../content/events";
import {listingRequestCopy} from "../../../content/listingRequest";
import type {EventPageView} from "../eventPageModel";

/**
 * The event page in the app's order, each fact once: the name in the heading
 * (inside the format's colour when there is no photo), how the event stands,
 * who hosts it, when and where, then the sections the event has. The price and
 * the places left sit with the booking.
 */
export function EventPageMain({view, mapImageUrl, onOutboundClick, onShare}: {
  view: EventPageView;
  /** A static map of the meeting point, once the page has a map provider. */
  mapImageUrl?: string;
  onOutboundClick?: (placement: "maps") => void;
  onShare?: () => void;
}) {
  const over = view.cancelled || !view.booking.open;
  const more = view.more ? <EventMore more={view.more} /> : null;
  return (
    <CatchStack gap={40}>
      <EventIntro onShare={onShare} view={view} />
      {over ? more : null}
      {view.description ? <CatchText as="p" variant="body">{view.description}</CatchText> : null}
      {!over && view.moments ? <EventMoments moments={view.moments} /> : null}
      {!over && view.plan ? <EventPlan format={view.format} plan={view.plan} /> : null}
      {!over ? <EventWhere mapImageUrl={mapImageUrl} onMapsClick={() => onOutboundClick?.("maps")} where={view.where} /> : null}
      {!over && view.goodToKnow.length ? <EventGoodToKnow items={view.goodToKnow} /> : null}
      {!over && view.going ? <EventGoing going={view.going} /> : null}
      {view.reviews ? <EventReviews reviews={view.reviews} /> : null}
      {over ? null : more}
      <CatchStack align="start">
        <CatchButton href={`/listings/request/?event=${encodeURIComponent(view.eventId)}`} label={listingRequestCopy.reportLink} recipe="text" tone="neutral" />
      </CatchStack>
    </CatchStack>
  );
}

function EventHeading({view, onShare, light = false}: {view: EventPageView; onShare?: () => void; light?: boolean}) {
  return (
    <CatchStack gap={8}>
      <CatchStack align="center" direction="row" gap={12} justify="between">
        <CatchText variant="label-kicker">{view.activityLabel}</CatchText>
        {onShare ? <CatchButton label={copy.share} leadingIcon="share" onPressed={onShare} size="sm" variant={light ? "light" : "secondary"} /> : null}
      </CatchStack>
      <CatchText as="h1" id="event-title" variant="page-title">{view.title}</CatchText>
    </CatchStack>
  );
}

function EventIntro({view, onShare}: {view: EventPageView; onShare?: () => void}) {
  const {media, facts, host} = view;
  const ended = !view.cancelled && !view.booking.open;
  return (
    <CatchStack aria-labelledby="event-title" as="section" gap={20}>
      {media.kind === "photo" ? (
        <>
          <CatchHeroImage framed imageUrl={media.url} semanticLabel={media.alt} showScrim={false} />
          <EventHeading onShare={onShare} view={view} />
        </>
      ) : (
        <CatchSurface block="spotlight" color={view.format}>
          <EventHeading light onShare={onShare} view={view} />
        </CatchSurface>
      )}
      {view.cancelled ? <CatchBanner message="The organizer called it off." title="This event is cancelled" tone="danger" /> : null}
      {ended ? <CatchSurface><CatchText as="p" variant="title-row">This event has ended</CatchText></CatchSurface> : null}
      <CatchSection>
        <CatchIndexRow
          density="regular"
          href={host.path}
          leading={<CatchAvatar imageUrl={view.organizer.logoUrl} name={host.name} recipe="system" size="md" variant="square" />}
          status={host.verified ? "Verified" : undefined}
          statusTone="success"
          subtitle={host.rating ?? undefined}
          title={host.name}
          wrap
        />
        <CatchIndexRow density="regular" icon="event" subtitle={facts.when.note} title={facts.when.value} wrap />
        <CatchIndexRow density="regular" icon="location" subtitle={facts.where.note} title={facts.where.value} wrap />
      </CatchSection>
    </CatchStack>
  );
}

/** Coming on your own: the page's one ink spotlight, with what the organizer does so nobody stands alone. */
function EventMoments({moments}: {moments: NonNullable<EventPageView["moments"]>}) {
  return (
    <CatchSurface aria-labelledby="event-moments" as="section" block="spotlight" color="ink">
      <CatchText tone="info" variant="label-kicker">{copy.moments.label}</CatchText>
      <CatchText as="h2" id="event-moments" variant="display-sm">{copy.moments.title}</CatchText>
      <CatchSection>
        {moments.map((moment) => <CatchIndexRow density="regular" key={moment.title} subtitle={moment.body} title={moment.title} wrap />)}
      </CatchSection>
    </CatchSurface>
  );
}

/** The plan for the night: each step at its time on a joined line of format markers. */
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

/** Where: the map when there is one, the meeting point, and Google Maps in a new tab. */
function EventWhere({where, mapImageUrl, onMapsClick}: {
  where: EventPageView["where"]; mapImageUrl?: string; onMapsClick: () => void;
}) {
  return (
    <CatchSection
      dividers="none"
      footer={(
        <CatchStack align="start">
          <CatchButton href={where.mapsHref} label={copy.where.openMaps} newTab onPressed={onMapsClick} recipe="text"
            tone="neutral" trailingIcon="openExternal" />
        </CatchStack>
      )}
      title="Getting there"
    >
      {where.map && mapImageUrl ? <MapPreview coordinate={where.map} fallbackLabel={where.map.alt} framed imageUrl={mapImageUrl} /> : null}
      {where.note ? <CatchText as="p" variant="body">{where.note}</CatchText> : null}
    </CatchSection>
  );
}

/** Good to know: a row for each thing. */
function EventGoodToKnow({items}: {items: EventPageView["goodToKnow"]}) {
  return (
    <CatchSection title={copy.goodToKnow.title}>
      {items.map((item) => <CatchIndexRow body={item.body} density="regular" key={item.key} title={item.label} wrap />)}
    </CatchSection>
  );
}

/** Who's going: a count; the places left sit with the booking. */
function EventGoing({going}: {going: NonNullable<EventPageView["going"]>}) {
  return (
    <CatchSection title={`${going.going} going`}>
      <CatchText as="p" tone="secondary" variant="body">After the event, stay in touch with anyone who went.</CatchText>
    </CatchSection>
  );
}

/** What people say: each review with its stars, booked on Catch or unverified, and the organiser's reply. */
function EventReviews({reviews}: {reviews: NonNullable<EventPageView["reviews"]>}) {
  return (
    <CatchStack gap={0} id="event-reviews">
      <CatchSection title={copy.reviews.title}>
        {reviews.items.map((review) => (
          <CatchIndexRow
            body={review.body}
            density="roomy"
            key={review.id}
            badge={{label: review.verified ? copy.reviews.verified : copy.reviews.unverified, tone: review.verified ? "success" : "neutral"}}
            meta={review.reply ? `${review.reply.author} ${review.reply.verb} ${review.reply.text}` : undefined}
            subtitle={review.meta}
            title={review.name}
            trailing={<><CatchIcon name="rating" size={16} /><CatchText numeric variant="label-action">{review.rating}</CatchText></>}
            wrap
          />
        ))}
      </CatchSection>
    </CatchStack>
  );
}

/** More from the organiser: their next events, a row each. */
function EventMore({more}: {more: NonNullable<EventPageView["more"]>}) {
  return (
    <CatchSection title="More from this organizer">
      {more.cards.slice(0, 3).map((card) => {
        const [weekday, date, month, ...rest] = card.label.split(" ");
        return (
          <CatchIndexRow chevron date={{day: month, date, format: card.format}} density="regular" href={card.href} key={card.href}
            subtitle={`${weekday}, ${rest.join(" ").replace(/^· /u, "")}`} title={card.title} value={card.meta.split(" · ")[0]} wrap />
        );
      })}
    </CatchSection>
  );
}

/**
 * The booking card: the price and when, then where to book. A Catch event
 * takes the booking steps the page passes; an imported event links out to
 * its source. The cancellation terms close it, as the board's card does.
 * The sticky aside that holds it names the booking landmark, so the card is
 * not one.
 */
export function EventBookingCard({view, catchEntry, onExternalClick}: {
  view: EventPageView;
  catchEntry: ReactNode;
  onExternalClick: () => void;
}) {
  const {booking, facts} = view;
  return (
    <CatchSurface block="floating">
      <CatchStack gap={4}>
        <CatchStack align="baseline" direction="row" gap={8} wrap>
          <CatchText as="h2" variant="display-sm">{view.priceLabel}</CatchText>
          {facts.price.note ? <CatchText tone="secondary" variant="body-small">{facts.price.note}</CatchText> : null}
        </CatchStack>
        {view.placesLeft ? <CatchText as="p" tone="secondary" variant="body-small">{view.placesLeft}</CatchText> : null}
      </CatchStack>
      {!booking.open ? <CatchText as="p" tone="secondary" variant="body">{view.cancelled ? copy.booking.cancelled : copy.booking.closed}</CatchText> :
        booking.kind === "catch" ? catchEntry : (
          <CatchStack gap={12}>
            <CatchText as="p" tone="secondary" variant="body-small">{copy.booking.externalNote(booking.label)}</CatchText>
            <CatchButton fill href={booking.url} label={copy.booking.externalAction(booking.label)} newTab
              onPressed={onExternalClick} trailingIcon="openExternal" />
          </CatchStack>
        )}
    </CatchSurface>
  );
}
