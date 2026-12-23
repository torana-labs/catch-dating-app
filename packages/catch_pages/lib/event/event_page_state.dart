import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_organizers/domain/page_review.dart';
import 'package:catch_pages/event/event_detail_information_state.dart';
import 'package:catch_pages/event/event_route_labels.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/foundation.dart';

/// The event page as one model, built from the record the website's event page
/// is built from (`website/src/features/events/eventPageModel.ts`): the same
/// sections in the same order, each null or empty when the event has nothing
/// to show, so the section disappears. The platform changes only the frame.
///
/// In order: the head (photo, kicker, title, host), three facts, what it is,
/// the plan, where, good to know, who's going, the organiser, what people
/// say and more from the organiser. The app adds the booked guest's own
/// rows ([yourPlace]) after the head, and in who's going it names only
/// people the guest knows.
@immutable
class EventPageState {
  const EventPageState({
    required this.eventId,
    required this.title,
    required this.kicker,
    required this.format,
    required this.photoUrl,
    required this.host,
    required this.when,
    required this.where,
    required this.price,
    required this.description,
    required this.plan,
    this.welcome = const [],
    required this.place,
    required this.goodToKnow,
    required this.going,
    required this.organizer,
    required this.reviews,
    required this.more,
    this.yourPlace = const EventPageYourPlace(),
    this.status,
  });

  /// How the event stands for this guest; null when the page can just sell.
  final EventPageStatus? status;
  final String eventId;
  final String title;

  /// The activity and the day: "Trivia · Tue 3 Nov".
  final String kicker;
  final CatchFormat format;
  final String? photoUrl;
  final EventPageHost host;
  final EventPageFact when;
  final EventPageFact where;
  final EventPageFact price;
  final String? description;
  final EventPagePlan? plan;

  /// What the host does so nobody stands alone.
  final List<EventPageWelcome> welcome;
  final EventPagePlace place;
  final List<EventPageNote> goodToKnow;
  final EventPageGoing? going;
  final EventPageOrganizer organizer;
  final EventPageReviews? reviews;
  final EventPageMore? more;
  final EventPageYourPlace yourPlace;
}

enum EventPageStatusKind {
  booked,
  offer,
  waitlisted,
  requested,
  attended,
  live,
  ended,
  cancelled;

  /// Over, one way or the other: nothing left to get to or bring.
  bool get isOver => this == attended || this == ended || this == cancelled;
}

/// The one line that says how the event stands for this guest.
@immutable
class EventPageStatus {
  const EventPageStatus({required this.kind, required this.title, this.body});

  final EventPageStatusKind kind;
  final String title;
  final String? body;
}

/// Who hosts it, under the title.
@immutable
class EventPageHost {
  const EventPageHost({
    required this.organizerId,
    required this.name,
    required this.verified,
    required this.rating,
  });

  final String organizerId;
  final String name;
  final bool verified;

  /// "4.8 from 212 reviews", or null before the first review.
  final String? rating;
}

/// One of the three facts under the title.
@immutable
class EventPageFact {
  const EventPageFact({required this.label, required this.value, this.note});

  final String label;
  final String value;
  final String? note;
}

@immutable
class EventPagePlan {
  const EventPagePlan({required this.title, required this.steps});

  final String title;
  final List<EventPagePlanStep> steps;
}

@immutable
class EventPagePlanStep {
  const EventPagePlanStep({
    required this.time,
    required this.title,
    this.body,
    this.tag,
  });

  /// "7:30", the step's clock time.
  final String time;
  final String title;
  final String? body;

  /// "3 km" for a route leg.
  final String? tag;
}

/// Where: the meeting point, its note, and the map when there is a
/// coordinate.
@immutable
class EventPagePlace {
  const EventPagePlace({
    required this.name,
    required this.note,
    required this.coordinate,
    required this.mapLabel,
    this.routePath = const [],
    this.routeDistance,
  });

  /// The street address, when the venue's name does not say it.
  final String? name;
  final String? note;
  final LocationCoordinate? coordinate;
  final String mapLabel;

  /// The host's drawn route, start to finish; empty when there is none.
  final List<LocationCoordinate> routePath;

  /// The route's length line ("About 5.2 km route"), when one is drawn.
  final String? routeDistance;
}

/// The colour a Good to know tile's kicker takes: the board's colours for
/// what to expect, what to bring, attendance and cancelling.
enum EventPageNoteTone { info, danger, success, warning, secondary }

@immutable
class EventPageNote {
  const EventPageNote({
    required this.label,
    required this.body,
    required this.tone,
  });

  final String label;
  final String body;
  final EventPageNoteTone tone;
}

/// Who's going: a count and the places left. The page names nobody; the app
/// names only people the guest knows.
@immutable
class EventPageGoing {
  const EventPageGoing({required this.title, required this.note});

  final String title;
  final String note;
}

@immutable
class EventPageOrganizer {
  const EventPageOrganizer({
    required this.id,
    required this.name,
    required this.logoUrl,
    required this.meta,
  });

  final String id;
  final String name;
  final String? logoUrl;

  /// "Mumbai · 1,284 followers".
  final String? meta;
}

@immutable
class EventPageReviews {
  const EventPageReviews({
    required this.note,
    required this.items,
    required this.writeLabel,
  });

  final String? note;
  final List<EventPageReview> items;

  /// "Write a review" or "Edit your review" when the guest can write one.
  final String? writeLabel;
}

@immutable
class EventPageReview {
  const EventPageReview({
    required this.review,
    required this.name,
    required this.rating,
    required this.body,
    required this.meta,
    required this.badge,
    required this.verified,
  });

  /// The review itself, when the viewer may edit or answer it.
  final Review? review;
  final String name;

  /// "★ 5": the stars as the row's value.
  final String rating;
  final String body;

  /// The month, and the organiser's reply when there is one.
  final String meta;
  final String badge;
  final bool verified;
}

@immutable
class EventPageMore {
  const EventPageMore({required this.title, required this.events});

  final String title;
  final List<EventPageMoreEvent> events;
}

@immutable
class EventPageMoreEvent {
  const EventPageMoreEvent({
    required this.event,
    required this.when,
    required this.title,
    required this.price,
    required this.format,
    required this.formatLabel,
    this.photoUrl,
  });

  final PageEvent event;
  final String when;
  final String title;
  final String price;
  final CatchFormat format;
  final String formatLabel;
  final String? photoUrl;
}

/// The booked guest's own rows: the companion and bringing someone. Each is
/// off unless the guest has it.
@immutable
class EventPageYourPlace {
  const EventPageYourPlace({
    this.companion = false,
    this.invite = false,
    this.chat = false,
    this.manage = false,
  });

  final bool companion;
  final bool invite;
  final bool chat;

  /// Messages, how answers are used, and cancelling, in one sheet.
  final bool manage;

  bool get isEmpty => !companion && !chat && !manage;
}

/// The page for one event, from its page record.
///
/// [event] is the event a guest books here, which adds what the record leaves
/// to the apps: the drawn route and how booking works. A draft has none.
/// [reviews] are those the viewer may act on.
EventPageState eventPageStateFrom({
  required EventPage page,
  required Event? event,
  required AppLocalizations l10n,
  required DateTime now,
  List<Review> reviews = const [],
  String? currentUid,
  bool canWriteReview = false,
  EventPageYourPlace yourPlace = const EventPageYourPlace(),
  EventPageStatus? status,
}) {
  final ended = !(page.localEndTime ?? page.localStartTime).isAfter(now);
  final start = page.localStartTime;
  final day = _day(start);
  final venue = page.place;
  final address = venue.address;
  final hasAddress = address != null && address != venue.name;
  final organizer = page.organizer;
  final routePlan = event?.eventFormat.routePlan;
  final routePath = routePlan?.pathCoordinates ?? const <LocationCoordinate>[];
  return EventPageState(
    eventId: page.eventId,
    title: page.title,
    status: status,
    kicker: [
      page.activityKind.label,
      if (event != null && event.eventFormat.isDistanceBased) ...[
        '${EventFormatters.distanceKm(event.distanceKm, includeUnit: false)} km',
        '${event.pace.label.toLowerCase()} pace',
      ],
    ].join(' · '),
    format: catchFormatForActivity(page.activityKind),
    photoUrl: page.photoUrl,
    host: EventPageHost(
      organizerId: organizer.organizerId,
      name: organizer.name,
      verified: organizer.verified,
      rating: switch (organizer.rating) {
        final rating? when organizer.reviewCount > 0 =>
          l10n.eventPageHostRating(
            rating: rating.toStringAsFixed(1),
            count: organizer.reviewCount,
          ),
        _ => null,
      },
    ),
    when: EventPageFact(
      label: l10n.eventPageFactWhen,
      value: day,
      note: _timeRange(start, page.localEndTime, l10n),
    ),
    where: EventPageFact(
      label: l10n.eventPageFactWhere,
      value: venue.name,
      note: hasAddress ? address : null,
    ),
    price: EventPageFact(
      label: l10n.eventPageFactPrice,
      value: page.priceLabel,
      note: page.isPaid ? l10n.eventPagePerPlace : null,
    ),
    description: page.summary.isEmpty ? null : page.summary,
    plan: _planFor(page, l10n),
    welcome: page.welcome,
    place: EventPagePlace(
      name: hasAddress ? address : null,
      note: venue.notes,
      coordinate: venue.coordinate,
      mapLabel: l10n.eventPageMapLabel(place: venue.name),
      routePath: routePath,
      routeDistance: routePath.length < 2
          ? null
          : l10n.eventPageRouteDistance(
              distance: routeDistanceKmLabel(routePlan!.pathDistanceMeters),
            ),
    ),
    goodToKnow: _goodToKnowFor(
      page,
      ended ? null : event,
      l10n,
      booking: status != null,
    ),
    going: _goingFor(page, l10n, ended: ended),
    organizer: EventPageOrganizer(
      id: organizer.organizerId,
      name: organizer.name,
      logoUrl: organizer.logoUrl,
      meta: [
        organizer.city,
        if (organizer.followerCount > 0)
          l10n.eventPageOrganizerFollowers(count: organizer.followerCount),
      ].join(' · '),
    ),
    reviews: _reviewsFor(
      page,
      reviews,
      l10n,
      currentUid: currentUid,
      canWrite: canWriteReview,
    ),
    more: _moreFor(page, l10n, now),
    yourPlace: yourPlace,
  );
}

/// "Tue 3 Nov".
String _day(DateTime time) =>
    EventFormatters.shortDate(time).replaceAll(',', '');

/// "7:00 AM to 9:00 AM", with the day when it ends on another, or the start
/// alone when the record has no end.
String _timeRange(DateTime start, DateTime? end, AppLocalizations l10n) {
  if (end == null) return EventFormatters.time(start);
  final sameDay =
      end.year == start.year &&
      end.month == start.month &&
      end.day == start.day;
  return l10n.eventPageTimeRange(
    start: EventFormatters.time(start),
    end: sameDay
        ? EventFormatters.time(end)
        : '${_day(end)}, ${EventFormatters.time(end)}',
  );
}

EventPagePlan? _planFor(EventPage page, AppLocalizations l10n) {
  if (page.plan.isEmpty) return null;
  final start = page.localStartTime;
  final part = start.hour < 12
      ? 'morning'
      : start.hour < 17
      ? 'afternoon'
      : 'evening';
  return EventPagePlan(
    title: l10n.eventPagePlanTitle(part: part),
    steps: [
      for (final step in page.plan)
        EventPagePlanStep(
          time: _clock(start.add(Duration(minutes: step.offsetMinutes))),
          title: step.title,
          body: step.description,
          tag: switch (step.routeDistanceMeters) {
            final metres? when metres > 0 => l10n.eventPageDistance(
              kilometres: EventFormatters.distanceKm(
                metres / 1000,
                includeUnit: false,
              ),
            ),
            _ => null,
          },
        ),
    ],
  );
}

/// "7:30": the plan's clock, without the period.
String _clock(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return '$hour:${time.minute.toString().padLeft(2, '0')}';
}

/// The website's tiles in its order, then how booking works in the app.
List<EventPageNote> _goodToKnowFor(
  EventPage page,
  Event? event,
  AppLocalizations l10n, {
  required bool booking,
}) {
  final cancelled = page.cancelled || event?.isCancelled == true;
  final cancellation = page.cancellationPolicy;
  return [
    if (false)
      // ignore: dead_code
      EventPageNote(
        label: l10n.eventsEventDetailScreenStateLabelEventCancelled,
        body: switch (event?.cancellationReason?.trim()) {
          final reason? when reason.isNotEmpty => reason,
          _ => l10n.eventPageCancelledNote,
        },
        tone: EventPageNoteTone.danger,
      ),
    if (page.included case final included?)
      EventPageNote(
        label: l10n.eventPageIncluded,
        body: included,
        tone: EventPageNoteTone.info,
      ),
    if (page.requirements case final requirements?)
      EventPageNote(
        label: l10n.eventPageBring,
        body: requirements,
        tone: EventPageNoteTone.danger,
      ),
    if (page.accessibility case final accessibility?)
      EventPageNote(
        label: l10n.eventPageAccessibility,
        body: accessibility,
        tone: EventPageNoteTone.success,
      ),
    if (cancellation.isApplicable && !cancelled)
      EventPageNote(
        label: l10n.eventPageCancellation,
        body: EventCancellationPolicy.fromJson({
          'policyId': cancellation.name,
        }).attendeeSummary,
        tone: EventPageNoteTone.warning,
      ),
    if (page.joining.isNotEmpty)
      EventPageNote(
        label: l10n.eventPageJoining,
        body: [
          for (final joining in page.joining)
            switch (joining) {
              EventPageJoining.approval => l10n.eventPageJoiningApproval,
              EventPageJoining.invitation => l10n.eventPageJoiningInvitation,
              EventPageJoining.membership => l10n.eventPageJoiningMembership,
            },
        ].join(' '),
        tone: EventPageNoteTone.secondary,
      ),
    if (event != null && !cancelled)
      for (final row
          in eventDetailInformationRowsFrom(event: event, l10n: l10n).where(
            (row) => !_filler(row.title, page, event, l10n, booking: booking),
          ))
        EventPageNote(
          label: row.title.startsWith('If it fills')
              ? 'How the waitlist works'
              : row.title,
          body: row.body,
          tone: EventPageNoteTone.secondary,
        ),
  ];
}

bool _filler(
  String title,
  EventPage page,
  Event event,
  AppLocalizations l10n, {
  required bool booking,
}) =>
    title.contains(' km ') ||
    ((booking || !page.isFull) &&
        (title == l10n.eventsEventDetailDesignPrimitivesTitleIfItFillsA ||
            title ==
                l10n.eventsEventDetailInformationStateTitleIfItFillsSpotsReopen ||
            title ==
                l10n.eventsEventDetailInformationStateTitleHostManagedWaitlist));

EventPageGoing? _goingFor(
  EventPage page,
  AppLocalizations l10n, {
  required bool ended,
}) {
  final left = page.spotsLeft;
  // The host can hide who else is going, and nobody booked is nothing to
  // show: the dock still counts the places.
  if (ended ||
      !page.showsWhoIsGoing ||
      page.cancelled ||
      page.bookedCount <= 0 ||
      left == null) {
    return null;
  }
  return EventPageGoing(
    title: '${page.bookedCount} going',
    note: 'After the event, stay in touch with anyone who went.',
  );
}

EventPageReviews? _reviewsFor(
  EventPage page,
  List<Review> actionable,
  AppLocalizations l10n, {
  required String? currentUid,
  required bool canWrite,
}) {
  final own = currentUid == null
      ? null
      : actionable
            .where((review) => review.reviewerUserId == currentUid)
            .firstOrNull;
  final writeLabel = !canWrite
      ? null
      : own != null
      ? l10n.reviewsReviewsSectionLabelEditYourReview
      : l10n.reviewsReviewsSectionLabelWriteAReview;
  final shown = page.reviews;
  // A review just written reads here before the record has it.
  final onlyMine = own != null && !shown.any((review) => review.id == own.id)
      ? own
      : null;
  if (shown.isEmpty && onlyMine == null && writeLabel == null) return null;
  final byId = {for (final review in actionable) review.id: review};
  final rating = page.organizer.rating;
  return EventPageReviews(
    note: rating == null || page.organizer.reviewCount == 0
        ? null
        : l10n.eventPageReviewsNote(
            rating: rating.toStringAsFixed(1),
            count: page.organizer.reviewCount,
          ),
    writeLabel: writeLabel,
    items: [
      if (onlyMine != null)
        _reviewItem(
          review: onlyMine,
          name: onlyMine.reviewerName,
          rating: onlyMine.rating,
          comment: onlyMine.comment,
          createdAt: onlyMine.createdAt,
          verified: onlyMine.verificationStatus == 'verified',
          reply: switch (onlyMine.ownerResponse) {
            final reply? => (reply.hostName, reply.message),
            null => null,
          },
          l10n: l10n,
        ),
      for (final review in shown)
        _reviewItem(
          review: byId[review.id],
          name: review.reviewerName,
          rating: review.rating,
          comment: review.comment,
          createdAt: review.createdAt,
          verified: review.verified,
          reply: switch (review.reply) {
            PageReviewReply(:final hostName, :final message) => (
              hostName,
              message,
            ),
            null => null,
          },
          l10n: l10n,
        ),
    ],
  );
}

EventPageReview _reviewItem({
  required Review? review,
  required String name,
  required int rating,
  required String comment,
  required DateTime createdAt,
  required bool verified,
  required (String host, String message)? reply,
  required AppLocalizations l10n,
}) => EventPageReview(
  review: review,
  name: name,
  rating: l10n.eventPageReviewStars(rating: rating),
  body: comment,
  meta: switch (reply) {
    (final host, final message) => l10n.eventPageReviewReply(
      month: _month(createdAt),
      host: host,
      reply: message,
    ),
    null => _month(createdAt),
  },
  verified: verified,
  badge: verified
      ? l10n.eventPageReviewVerified(brand: Brand.name)
      : l10n.eventPageReviewUnverified,
);

/// "Oct 2026".
String _month(DateTime time) =>
    '${EventFormatters.shortMonth(time)} ${time.year}';

EventPageMore? _moreFor(EventPage page, AppLocalizations l10n, DateTime now) {
  final coming = page.moreEvents.where((event) => event.isComingUpAt(now));
  if (coming.isEmpty) return null;
  return EventPageMore(
    title: 'More from this organizer',
    events: [
      for (final event in coming)
        EventPageMoreEvent(
          event: event,
          when:
              '${_day(event.localStartTime)} · '
              '${EventFormatters.time(event.localStartTime)}',
          title: event.title,
          price: event.priceLabel,
          format: catchFormatForActivity(event.activityKind),
          formatLabel: event.activityKind.label,
          photoUrl: event.photoUrl,
        ),
    ],
  );
}
