import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/event/widgets/event_page_section.dart';
import 'package:catch_pages/public_page_layout.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The event page: the photo or the format's colour, then every section in
/// the order [EventPageLayout] sets for the website and the app alike. A
/// section the model leaves empty is not drawn.
///
/// On phones the photo runs edge to edge under the subject top bar; from
/// medium it sits framed in the 600 px reading lane with everything else. A
/// page wide enough for two columns keeps what the guest decides on beside the
/// rest: how it stands, the [booking], when and where, and their own rows.
class EventDetailBody extends StatelessWidget {
  const EventDetailBody({
    super.key,
    required this.state,
    required this.onOpenOrganizer,
    required this.onOpenMap,
    required this.onOpenEvent,
    required this.onOpenCompanion,
    required this.onInvite,
    this.onOpenChat,
    this.onRetryChat,
    this.onWriteReview,
    this.onRespondToReview,
    this.onMessageHost,
    this.messagePending = false,
    this.messageFailure,
    this.showsPrice = true,
    this.onAddToCalendar,
    this.onManage,
    this.checkInOpen = false,
    this.entry,
    this.booking,
    this.heroTag,
    this.enableMapNetworkTiles = true,
  });

  final EventPageState state;
  final VoidCallback onOpenOrganizer;

  /// Null when there is no meeting point to show on a map.
  final VoidCallback? onOpenMap;
  final ValueChanged<PageEvent> onOpenEvent;
  final VoidCallback onOpenCompanion;

  /// Takes the button's context, so the share sheet anchors to it.
  final ValueChanged<BuildContext> onInvite;
  final VoidCallback? onOpenChat;
  final VoidCallback? onRetryChat;
  final VoidCallback? onWriteReview;

  /// Null unless the viewer hosts the event and can answer reviews.
  final ValueChanged<Review>? onRespondToReview;

  /// Null unless the guest can write to the organizer's host.
  final VoidCallback? onMessageHost;

  /// The chat with the host is being opened.
  final bool messagePending;

  /// Why the chat could not be opened; it stays until the next try.
  final Object? messageFailure;

  /// False when the booking bar carries the price.
  final bool showsPrice;
  final ValueChanged<BuildContext>? onAddToCalendar;

  /// Opens what a guest with a place or a request can change.
  final VoidCallback? onManage;

  /// The guest can check themselves in now.
  final bool checkInOpen;

  /// The guest's pair or team, beside what else they booked.
  final Widget? entry;

  /// What a place costs and the way to book, on a page with two columns; the
  /// dock carries it on a narrower one.
  final Widget? booking;

  /// Carries the card the guest opened into the page's photo.
  final Object? heroTag;
  final bool enableMapNetworkTiles;

  static const _aside = {
    EventPageSection.status,
    EventPageSection.facts,
    EventPageSection.yourBooking,
  };

  @override
  Widget build(BuildContext context) {
    final compact =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;
    final photo = EventHeroImage(
      title: state.title,
      format: state.format,
      photoUrl: state.photoUrl,
      kicker: state.kicker,
      womenLed: state.womenLed,
      framed: !compact,
    );
    final tag = heroTag;
    final layout = state.isOver ? EventPageLayout.over : EventPageLayout.open;
    final shown = [...layout.intro, ...layout.body].where(state.shows);
    return EventDetailLayout(
      hero: tag == null ? photo : CatchHeroViewport(tag: tag, child: photo),
      compact: compact,
      beside: [
        for (final part in shown)
          if (!_aside.contains(part)) EventDetailSection(part, this),
      ],
      aside: [
        if (state.shows(EventPageSection.status))
          EventDetailSection(EventPageSection.status, this),
        ?booking,
        for (final part in shown)
          if (_aside.contains(part) && part != EventPageSection.status)
            EventDetailSection(part, this),
        ?entry,
      ],
      // One column keeps the order the website has.
      column: [
        for (final part in [...layout.intro, ...layout.body]) ...[
          if (state.shows(part)) EventDetailSection(part, this),
          if (part == EventPageSection.yourBooking) ?entry,
        ],
      ],
    );
  }
}

/// One section of [page], which the model has something for.
class EventDetailSection extends StatelessWidget {
  const EventDetailSection(this.section, this.page, {super.key});

  final EventPageSection section;
  final EventDetailBody page;

  @override
  Widget build(BuildContext context) {
    final state = page.state;
    final kind = state.status?.kind;
    final booked = kind == EventPageStatusKind.booked;
    final waiting =
        kind == EventPageStatusKind.waitlisted ||
        kind == EventPageStatusKind.requested;
    return switch (section) {
      EventPageSection.heading => EventPageHeader(
        kicker: state.kicker,
        title: state.title,
        womenLed: state.womenLed,
      ),
      EventPageSection.status => EventStatusSection(
        status: state.status!,
        onAddToCalendar: booked ? page.onAddToCalendar : null,
        onInvite: booked && state.yourBooking.invite ? page.onInvite : null,
        onCheckIn: page.checkInOpen ? page.onOpenCompanion : null,
        onManage: waiting ? page.onManage : null,
        onWriteReview: page.onWriteReview,
      ),
      EventPageSection.facts => EventFactsSection(
        state: state,
        showsPrice: page.showsPrice,
        onOpenOrganizer: page.onOpenOrganizer,
        onOpenMap: page.onOpenMap,
        onMessage: page.onMessageHost,
        messagePending: page.messagePending,
        messageFailure: page.messageFailure,
      ),
      EventPageSection.yourBooking => EventYourBookingSection(
        state: state.yourBooking,
        over: state.isOver,
        checkInOpen: page.checkInOpen,
        onOpenCompanion: page.onOpenCompanion,
        onOpenChat: page.onOpenChat,
        onRetryChat: page.onRetryChat,
        onManage: page.onManage,
      ),
      EventPageSection.description => CatchText(state.description!),
      EventPageSection.welcome => EventWelcomeSection(
        title: state.welcomeTitle,
        welcome: state.welcome,
        quiet: kind != null,
      ),
      EventPageSection.plan => EventPlanSection(plan: state.plan!),
      EventPageSection.gettingThere => EventGettingThereSection(
        place: state.place,
        enableNetworkTiles: page.enableMapNetworkTiles,
      ),
      EventPageSection.goodToKnow => EventGoodToKnowSection(
        notes: state.goodToKnow,
      ),
      EventPageSection.reviews => EventPageReviewsSection(
        reviews: state.reviews,
        onRespond: page.onRespondToReview,
      ),
      EventPageSection.more => EventMoreSection(
        events: state.more,
        onOpenEvent: page.onOpenEvent,
      ),
    };
  }
}

/// The page while it loads, drawn from its own sections: the photo or the
/// color band, who and when and where, a paragraph and what to know, each where
/// it will stay. The event the guest tapped keeps its photo and name, so
/// opening it never starts from a blank page.
class EventDetailLoadingBody extends StatelessWidget {
  const EventDetailLoadingBody({super.key, this.opening, this.heroTag});

  final Event? opening;

  /// Carries the card the guest opened into the page's photo.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final opening = this.opening;
    final compact =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;
    final state = _sample(opening);
    final photo = CatchSkeleton.content(
      enabled: opening == null,
      child: EventHeroImage(
        title: state.title,
        format: state.format,
        photoUrl: state.photoUrl,
        kicker: state.kicker,
        framed: !compact,
      ),
    );
    final heading = state.shows(EventPageSection.heading)
        ? EventPageHeader(kicker: state.kicker, title: state.title)
        : null;
    final facts = CatchSkeleton.content(
      child: EventFactsSection(
        state: state,
        showsPrice: false,
        onOpenOrganizer: () {},
        onOpenMap: () {},
        onMessage: null,
      ),
    );
    final description = CatchSkeleton.content(
      child: CatchText(state.description!),
    );
    final notes = CatchSkeleton.content(
      child: EventGoodToKnowSection(notes: state.goodToKnow),
    );
    final tag = heroTag;
    return EventDetailLayout(
      hero: tag == null ? photo : CatchHeroViewport(tag: tag, child: photo),
      compact: compact,
      beside: [?heading, description, notes],
      aside: [facts],
      column: [?heading, facts, description, notes],
    );
  }

  static EventPageState _sample(Event? opening) {
    const note = EventPageNote(
      label: CatchSkeleton.sampleMetadataText,
      body: CatchSkeleton.sampleSupportingText,
    );
    const fact = EventPageFact(
      value: CatchSkeleton.sampleDateText,
      note: CatchSkeleton.sampleTimestampText,
    );
    return EventPageState(
      eventId: '',
      title: opening?.title ?? CatchSkeleton.sampleRecordTitle,
      kicker: opening?.activityKind.label ?? CatchSkeleton.sampleMetadataText,
      welcomeTitle: '',
      format: opening == null
          ? CatchFormat.games
          : catchFormatForActivity(opening.activityKind),
      photoUrl: opening?.photoUrl,
      organizer: const EventPageOrganizer(
        id: '',
        name: CatchSkeleton.samplePersonName,
        logoUrl: null,
        verified: false,
        detail: CatchSkeleton.sampleContextText,
      ),
      when: fact,
      where: fact,
      price: const EventPagePrice(label: ''),
      description: List.filled(
        5,
        CatchSkeleton.sampleDescriptionText,
      ).join(' '),
      plan: null,
      welcome: const [],
      place: const EventPagePlace(note: null, coordinate: null),
      goodToKnow: const [note, note, note],
      goingCount: null,
      reviews: const [],
      more: const [],
    );
  }
}

/// The page's columns: on phones the photo runs edge to edge over the one
/// [column], and from medium it heads it inside the 600 px reading lane. Where
/// two fit, the [aside] stands beside the photo and the sections [beside] it.
class EventDetailLayout extends StatelessWidget {
  const EventDetailLayout({
    super.key,
    required this.hero,
    required this.compact,
    required this.beside,
    required this.aside,
    required this.column,
  });

  final Widget hero;
  final bool compact;
  final List<Widget> beside;
  final List<Widget> aside;
  final List<Widget> column;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [hero, CatchPageBody.sections(column)],
      );
    }
    return CatchViewport.box(
      builder: (context, page) => CatchPageBody.hasAsideAt(page.width)
          ? CatchPageBody.sections([hero, ...beside], aside: aside)
          : CatchPageBody.sections([
              hero,
              ...column,
            ], lane: CatchPageBodySize.reading),
    );
  }
}
