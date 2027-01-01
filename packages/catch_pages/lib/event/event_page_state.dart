import 'package:catch_bookings/domain/event_arrival_action.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_kernel/location_coordinate.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_organizers/domain/page_review.dart';
import 'package:catch_pages/event/event_detail_information_state.dart';
import 'package:catch_pages/event/event_route_labels.dart';
import 'package:catch_pages/public_page_layout.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:flutter/foundation.dart';

/// The event page as one model, built from the record the website's event page
/// is built from (`website/src/features/events/model/eventPageModel.ts`). Each part
/// is null or empty when the event has nothing to show, so its section
/// disappears. `contracts/catalogs/public_page_layout.json` sets the order.
@immutable
class EventPageState {
  const EventPageState({
    required this.eventId,
    required this.title,
    required this.kicker,
    required this.welcomeTitle,
    required this.format,
    required this.photoUrl,
    required this.organizer,
    required this.when,
    required this.where,
    required this.price,
    required this.description,
    required this.plan,
    required this.welcome,
    required this.place,
    required this.goodToKnow,
    required this.goingCount,
    required this.reviews,
    required this.more,
    this.womenLed = false,
    this.yourBooking = const EventPageYourBooking(),
    this.status,
  });

  /// How the event stands for this guest; null when the page can just sell.
  final EventPageStatus? status;
  final String eventId;
  final String title;

  /// The kind of event: "Trivia", or "Social run · 6 km · easy pace".
  final String kicker;

  /// The event is run by women: a badge under the name.
  final bool womenLed;
  final CatchFormat format;
  final String? photoUrl;
  final EventPageOrganizer organizer;
  final EventPageFact when;
  final EventPageFact where;
  final EventPagePrice price;
  final String? description;
  final EventPagePlan? plan;

  /// What the host does so nobody stands alone.
  final List<EventPageWelcome> welcome;

  /// What nobody does alone here: sitting, running or playing.
  final String welcomeTitle;
  final EventPagePlace place;
  final List<EventPageNote> goodToKnow;

  /// How many have a place; null when the page does not say.
  final int? goingCount;
  final List<EventPageReview> reviews;
  final List<EventPageMoreEvent> more;
  final EventPageYourBooking yourBooking;

  bool get isOver => status?.kind.isOver ?? false;

  /// Whether this event has something to say in [section].
  bool shows(EventPageSection section) => switch (section) {
    // Without a photo the name sits in the format's color above.
    EventPageSection.heading => photoUrl?.trim().isNotEmpty ?? false,
    EventPageSection.status => status != null,
    EventPageSection.facts => true,
    EventPageSection.yourBooking => !yourBooking.isEmpty,
    EventPageSection.description => description != null,
    EventPageSection.welcome => welcome.isNotEmpty,
    EventPageSection.plan => plan != null,
    EventPageSection.gettingThere => !place.isEmpty,
    EventPageSection.goodToKnow => goodToKnow.isNotEmpty,
    EventPageSection.going => goingCount != null,
    EventPageSection.reviews => reviews.isNotEmpty,
    EventPageSection.more => more.isNotEmpty,
  };
}

enum EventPageStatusKind {
  booked,
  offer,
  approved,
  waitlisted,
  requested,
  started,
  attended,
  ended,
  cancelled;

  /// Over, one way or the other: nothing left to get to or bring.
  bool get isOver => this == attended || this == ended || this == cancelled;

  /// The guest can still take a place, so the booking bar shows.
  bool get canBook => this == offer || this == approved;
}

/// The one line that says how the event stands for this guest.
@immutable
class EventPageStatus {
  const EventPageStatus({
    required this.kind,
    required this.title,
    this.body,
    this.reviewLabel,
  });

  final EventPageStatusKind kind;
  final String title;
  final String? body;

  /// "Write a review" or "Edit your review", for a guest who went.
  final String? reviewLabel;
}

/// How the event stands for this guest, or null when it only sells.
///
/// [approvedToBook] is whether the host approved this guest's request; [ownReview] is theirs, when they can write one.
EventPageStatus? eventPageStatusFrom({
  required Event event,
  required EventParticipation? participation,
  required DateTime now,
  required AppLocalizations l10n,
  bool isOrganizerMember = false,
  bool approvedToBook = false,
  bool canReview = false,
  bool hasReviewed = false,
}) {
  if (event.isCancelled) {
    return EventPageStatus(
      kind: EventPageStatusKind.cancelled,
      title: l10n.eventsEventDetailScreenStateLabelEventCancelled,
      body: switch (event.cancellationReason?.trim()) {
        final reason? when reason.isNotEmpty => reason,
        _ => l10n.eventPageCancelledNote,
      },
    );
  }
  final standing = participation?.status;
  if (!event.endTime.isAfter(now)) {
    if (standing != EventParticipationStatus.attended) {
      return EventPageStatus(
        kind: EventPageStatusKind.ended,
        title: l10n.eventsEventDetailScreenStateLabelThisEventHasEnded,
      );
    }
    return EventPageStatus(
      kind: EventPageStatusKind.attended,
      title: canReview && !hasReviewed
          ? l10n.eventPageAttendedAsk
          : l10n.eventPageAttendedTitle,
      reviewLabel: !canReview
          ? null
          : hasReviewed
          ? l10n.reviewsReviewsSectionLabelEditYourReview
          : l10n.reviewsReviewsSectionLabelWriteAReview,
    );
  }
  if (standing == EventParticipationStatus.attended) {
    return EventPageStatus(
      kind: EventPageStatusKind.booked,
      title: l10n.eventPageCheckedInTitle,
    );
  }
  if (standing == EventParticipationStatus.signedUp) {
    return EventPageStatus(
      kind: EventPageStatusKind.booked,
      title: l10n.eventPageBookedTitle,
      body:
          isSelfCheckInOpenForParticipationStatus(
            event: event,
            status: standing,
            now: now,
          )
          ? l10n.eventPageBookedCheckIn
          : null,
    );
  }
  if (!event.startTime.isAfter(now)) {
    return EventPageStatus(
      kind: EventPageStatusKind.started,
      title: l10n.eventsEventDetailScreenStateLabelEventInProgress,
    );
  }
  if (standing != EventParticipationStatus.waitlisted) return null;
  final snapshot = ParticipationStatusSnapshot.of(participation!, now: now);
  if (snapshot.isWaitlistOfferActive || snapshot.isWaitlistOfferAccepted) {
    return EventPageStatus(
      kind: EventPageStatusKind.offer,
      title: l10n.eventPageOfferTitle,
      body: switch (participation.waitlistOfferExpiresAt) {
        final until? => l10n.eventPageOfferBody(
          time: EventFormatters.time(until),
        ),
        null => null,
      },
    );
  }
  if (approvedToBook) {
    return EventPageStatus(
      kind: EventPageStatusKind.approved,
      title: l10n.eventPageApprovedTitle,
      body: l10n.eventPageApprovedBody,
    );
  }
  final admission = event.effectiveEventPolicy.admissionPolicy;
  if (admission.manualApprovalRequired &&
      !(admission.approvedMembersSkipReview && isOrganizerMember)) {
    return EventPageStatus(
      kind: EventPageStatusKind.requested,
      title: l10n.eventPageRequestedTitle,
      body: l10n.eventPageJoiningApproval,
    );
  }
  return EventPageStatus(
    kind: EventPageStatusKind.waitlisted,
    title: l10n.eventPageWaitlistedTitle,
    body: switch (admission.waitlistPolicy.mode) {
      EventWaitlistMode.rankedOffer => l10n.eventPageWaitlistedInOrder,
      EventWaitlistMode.broadcastFirstComeFirstServed =>
        l10n.eventsEventDetailInformationStateBodyEligiblePeopleAreNotified,
      EventWaitlistMode.manualReview =>
        l10n.eventsEventDetailInformationStateBodyTheHostReviewsWaitingRequests,
      EventWaitlistMode.disabled => null,
    },
  );
}

/// Who hosts it: the first row under the heading.
@immutable
class EventPageOrganizer {
  const EventPageOrganizer({
    required this.id,
    required this.name,
    required this.logoUrl,
    required this.verified,
    required this.detail,
  });

  final String id;
  final String name;
  final String? logoUrl;
  final bool verified;

  /// "4.8 from 212 reviews", or before the first review
  /// "Mumbai · 1,284 followers".
  final String detail;
}

@immutable
class EventPageFact {
  const EventPageFact({required this.value, this.note});

  final String value;
  final String? note;
}

/// What a place costs and how many are left, for the booking bar.
@immutable
class EventPagePrice {
  const EventPagePrice({
    required this.label,
    this.unit,
    this.places,
    this.scarce = false,
  });

  final String label;

  /// "a place", under an amount.
  final String? unit;

  /// "12 places left" or "Full"; null when the page does not count them.
  final String? places;

  /// Full, or nearly.
  final bool scarce;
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

/// The meeting point's map and what to do on arrival. Its name and address
/// are in the facts.
@immutable
class EventPagePlace {
  const EventPagePlace({
    required this.note,
    required this.coordinate,
    this.routePath = const [],
    this.routeDistance,
  });

  final String? note;
  final LocationCoordinate? coordinate;

  /// The host's drawn route, start to finish; empty when there is none.
  final List<LocationCoordinate> routePath;

  /// The route's length line ("About 5.2 km route"), when one is drawn.
  final String? routeDistance;

  bool get isEmpty =>
      coordinate == null && note == null && routeDistance == null;
}

@immutable
class EventPageNote {
  const EventPageNote({required this.label, required this.body});

  final String label;
  final String body;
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
    this.reply,
  });

  /// The review itself, when the viewer may edit or answer it.
  final Review? review;
  final String name;

  /// "5 stars".
  final String rating;
  final String body;

  /// The month.
  final String meta;

  /// "Mira replied: See you Sunday", or null before a reply.
  final String? reply;
  final String badge;
  final bool verified;
}

@immutable
class EventPageMoreEvent {
  const EventPageMoreEvent({
    required this.event,
    required this.detail,
    required this.format,
  });

  final PageEvent event;

  /// "Thu, 7:30 PM · Carter Road Amphitheatre".
  final String detail;
  final CatchFormat format;
}

enum EventPageChat { hidden, open, failed }

/// What a guest with a place can open or change. Each is off unless the
/// guest has it.
@immutable
class EventPageYourBooking {
  const EventPageYourBooking({
    this.companion = false,
    this.invite = false,
    this.chat = EventPageChat.hidden,
    this.canLeave = false,
    this.preferences = false,
  });

  final bool companion;
  final bool invite;
  final EventPageChat chat;

  /// The guest can still cancel.
  final bool canLeave;

  /// Event messages and how the guest's answers are used.
  final bool preferences;

  bool get isEmpty =>
      !companion && chat == EventPageChat.hidden && !canLeave && !preferences;
}

/// The page for one event, from its page record.
///
/// [event] is the event a guest books here, which adds what the record leaves
/// to the apps: the drawn route and how booking works. A draft has none.
/// [reviews] are those the viewer may act on, and [quote] is the price booking
/// here gave this guest, in place of the page's.
EventPageState eventPageStateFrom({
  required EventPage page,
  required Event? event,
  required AppLocalizations l10n,
  required DateTime now,
  List<Review> reviews = const [],
  String? currentUid,
  EventPageYourBooking yourBooking = const EventPageYourBooking(),
  EventPageStatus? status,
  EventPagePrice? quote,
}) {
  final start = page.localStartTime;
  final venue = page.place;
  final address = venue.address;
  final organizer = page.organizer;
  final routePlan = event?.eventFormat.routePlan;
  final routePath = routePlan?.pathCoordinates ?? const <LocationCoordinate>[];
  final left = page.spotsLeft;
  return EventPageState(
    eventId: page.eventId,
    title: page.title,
    womenLed: page.womenLed,
    status: status,
    kicker: event != null && event.eventFormat.isDistanceBased
        ? l10n.eventPageRunKicker(
            activity: page.activityKind.label,
            distance: EventFormatters.distanceKm(
              event.distanceKm,
              includeUnit: false,
            ),
            pace: event.pace.label.toLowerCase(),
          )
        : page.activityKind.label,
    format: catchFormatForActivity(page.activityKind),
    photoUrl: page.photoUrl,
    organizer: EventPageOrganizer(
      id: organizer.organizerId,
      name: organizer.name,
      logoUrl: organizer.logoUrl,
      verified: organizer.verified,
      detail: switch (organizer.rating) {
        final rating? when organizer.reviewCount > 0 =>
          l10n.eventPageHostRating(
            rating: rating.toStringAsFixed(1),
            count: organizer.reviewCount,
          ),
        _ => [
          organizer.city,
          if (organizer.followerCount > 0)
            l10n.eventPageOrganizerFollowers(count: organizer.followerCount),
        ].join(' · '),
      },
    ),
    when: EventPageFact(
      value: _day(start),
      note: _timeRange(start, page.localEndTime, l10n),
    ),
    where: EventPageFact(
      value: venue.name,
      note: address == venue.name ? null : address,
    ),
    price:
        quote ??
        EventPagePrice(
          label: page.priceLabel,
          unit: page.isPaid ? l10n.eventPagePerPlace : null,
          places: left == null
              ? null
              : page.isFull
              ? l10n.organizerPageFull
              : l10n.organizerPagePlacesLeft(count: left),
          scarce: left != null && left <= 3,
        ),
    description: page.summary.isEmpty ? null : page.summary,
    plan: event?.planVisibleToGuests == false ? null : _planFor(page, l10n),
    welcome: page.welcome,
    welcomeTitle: _welcomeTitle(page.activityKind, l10n),
    place: EventPagePlace(
      note: venue.notes,
      coordinate: venue.coordinate,
      routePath: routePath,
      routeDistance: routePath.length < 2
          ? null
          : l10n.eventPageRouteDistance(
              distance: routeDistanceKmLabel(routePlan!.pathDistanceMeters),
            ),
    ),
    goodToKnow: _goodToKnowFor(
      page,
      event,
      l10n,
      showsWaitlist: page.isFull && status == null,
    ),
    // The host can hide who else is going, and nobody booked is nothing to
    // show: the booking bar still counts the places.
    goingCount: page.showsWhoIsGoing && page.bookedCount > 0
        ? page.bookedCount
        : null,
    reviews: _reviewsFor(page, reviews, l10n, currentUid: currentUid),
    more: [
      for (final other in page.moreEvents)
        if (other.eventId != page.eventId && other.isComingUpAt(now))
          EventPageMoreEvent(
            event: other,
            detail:
                '${EventFormatters.shortWeekday(other.localStartTime)}, '
                '${EventFormatters.time(other.localStartTime)} · '
                '${other.place}',
            format: catchFormatForActivity(other.activityKind),
          ),
    ],
    yourBooking: yourBooking,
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

/// The website's rows in its order, then how booking works in the app.
List<EventPageNote> _goodToKnowFor(
  EventPage page,
  Event? event,
  AppLocalizations l10n, {
  required bool showsWaitlist,
}) {
  final cancellation = page.cancellationPolicy;
  return [
    if (page.included case final included?)
      EventPageNote(label: l10n.eventPageIncluded, body: included),
    if (page.requirements case final requirements?)
      EventPageNote(label: l10n.eventPageBring, body: requirements),
    if (page.accessibility case final accessibility?)
      EventPageNote(label: l10n.eventPageAccessibility, body: accessibility),
    if (cancellation.isApplicable)
      EventPageNote(
        label: l10n.eventPageCancellation,
        body: EventCancellationPolicy.fromJson({
          'policyId': cancellation.name,
        }).attendeeSummary,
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
      ),
    if (event != null)
      for (final row in eventDetailInformationRowsFrom(
        event: event,
        l10n: l10n,
        showsWaitlist: showsWaitlist,
      ))
        EventPageNote(label: row.title, body: row.body),
  ];
}

List<EventPageReview> _reviewsFor(
  EventPage page,
  List<Review> actionable,
  AppLocalizations l10n, {
  required String? currentUid,
}) {
  final own = currentUid == null
      ? null
      : actionable
            .where((review) => review.reviewerUserId == currentUid)
            .firstOrNull;
  final byId = {for (final review in actionable) review.id: review};
  return [
    // A review just written reads here before the record has it.
    if (own != null && !page.reviews.any((review) => review.id == own.id))
      _reviewItem(
        review: own,
        name: own.reviewerName,
        rating: own.rating,
        comment: own.comment,
        createdAt: own.createdAt,
        verified: own.verificationStatus == 'verified',
        reply: switch (own.ownerResponse) {
          final reply? => (reply.hostName, reply.message),
          null => null,
        },
        l10n: l10n,
      ),
    for (final review in page.reviews)
      eventPageReviewFrom(review, l10n, actionable: byId[review.id]),
  ];
}

/// [review] as a public page's row shows it, on this page and the organizer's.
EventPageReview eventPageReviewFrom(
  PageReview review,
  AppLocalizations l10n, {
  Review? actionable,
}) => _reviewItem(
  review: actionable,
  name: review.reviewerName,
  // An edit or a reply just written reads here before the record has it.
  rating: actionable?.rating ?? review.rating,
  comment: actionable?.comment ?? review.comment,
  createdAt: review.createdAt,
  verified: review.verified,
  reply: switch ((actionable?.ownerResponse, review.reply)) {
    (final reply?, _) => (reply.hostName, reply.message),
    (null, final reply?) => (reply.hostName, reply.message),
    _ => null,
  },
  l10n: l10n,
);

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
  meta: _month(createdAt),
  reply: switch (reply) {
    (final host, final message) => l10n.reviewsHistoryHostReplied(
      hostName: host,
      message: message,
    ),
    null => null,
  },
  verified: verified,
  badge: verified
      ? l10n.eventPageReviewVerified(brand: Brand.name)
      : l10n.eventPageReviewUnverified,
);

/// "Oct 2026".
String _month(DateTime time) =>
    '${EventFormatters.shortMonth(time)} ${time.year}';

/// The heading for guests who come alone, in the words of the activity. The
/// website picks it the same way (`eventPageModel.ts`).
String _welcomeTitle(ActivityKind kind, AppLocalizations l10n) =>
    switch (kind) {
      ActivityKind.dinner || ActivityKind.pubQuiz => l10n.eventPageWelcomeTitle,
      ActivityKind.socialRun ||
      ActivityKind.running => l10n.eventPageWelcomeTitleRunning,
      ActivityKind.pickleball ||
      ActivityKind.padel ||
      ActivityKind.tennis ||
      ActivityKind.badminton => l10n.eventPageWelcomeTitlePlaying,
      _ => l10n.eventPageWelcomeTitleOther,
    };
