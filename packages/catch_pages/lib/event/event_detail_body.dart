import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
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
/// medium it sits framed in the 600 px reading lane with everything else.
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
    this.showsPrice = true,
    this.onAddToCalendar,
    this.onManage,
    this.checkInOpen = false,
    this.entry,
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

  /// False when the booking bar carries the price.
  final bool showsPrice;
  final ValueChanged<BuildContext>? onAddToCalendar;

  /// Opens what a guest with a place or a request can change.
  final VoidCallback? onManage;

  /// The guest can check themselves in now.
  final bool checkInOpen;

  /// The guest's pair or team, beside what else they booked.
  final Widget? entry;

  /// Carries the card the guest opened into the page's photo.
  final Object? heroTag;
  final bool enableMapNetworkTiles;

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
    return EventDetailLayout(
      hero: tag == null ? photo : CatchHeroViewport(tag: tag, child: photo),
      compact: compact,
      children: [
        CatchStack(
          gap: CatchStackGap.g20,
          children: [
            for (final section in layout.intro)
              if (state.shows(section)) EventDetailSection(section, this),
          ],
        ),
        for (final section in layout.body) ...[
          if (state.shows(section)) EventDetailSection(section, this),
          if (section == EventPageSection.yourBooking) ?entry,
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
      EventPageSection.going => EventGoingSection(count: state.goingCount!),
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

/// The page's loading shape, drawn from the real components: the poster,
/// the head and two sections of rows. The event the guest tapped keeps its
/// photo and name, so opening it never starts from a blank page.
class EventDetailLoadingBody extends StatelessWidget {
  const EventDetailLoadingBody({super.key, this.opening, this.heroTag});

  final Event? opening;

  /// Carries the card the guest opened into the page's photo.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final opening = this.opening;
    final row = CatchIndexRow(
      title: l10n.eventPageWhereTitle,
      subtitle: l10n.eventPageOpenMap,
      onTap: null,
      end: const CatchRowEnd.none(),
      density: CatchIndexRowSize.roomy,
    );
    final sections = CatchSkeleton.content(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [
          if (opening == null)
            CatchEventCard(
              title: l10n.eventPageWhereTitle,
              format: CatchFormat.games,
              when: l10n.eventPageFactWhen,
              place: l10n.eventPageFactWhere,
            ),
          CatchSection(title: l10n.eventPageWhereTitle, children: [row, row]),
          CatchSection(title: l10n.eventPageReviewsTitle, children: [row, row]),
        ],
      ),
    );
    if (opening == null) return CatchPageBody(child: sections);

    final compact =
        CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact;
    final photo = EventHeroImage(
      title: opening.title,
      format: catchFormatForActivity(opening.activityKind),
      photoUrl: opening.photoUrl,
      kicker: opening.activityKind.label,
      framed: !compact,
    );
    final tag = heroTag;
    final hero = tag == null
        ? photo
        : CatchHeroViewport(tag: tag, child: photo);
    return EventDetailLayout(
      hero: hero,
      compact: compact,
      children: [
        if (CatchHeroImage.hasImage(opening.photoUrl))
          EventPageHeader(
            kicker: opening.activityKind.label,
            title: opening.title,
          ),
        sections,
      ],
    );
  }
}

/// The page's lane: the photo runs edge to edge over the sections on phones,
/// and heads them inside the 600 px reading lane from medium.
class EventDetailLayout extends StatelessWidget {
  const EventDetailLayout({
    super.key,
    required this.hero,
    required this.compact,
    required this.children,
  });

  final Widget hero;
  final bool compact;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final body = CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [if (!compact) hero, ...children],
      ),
    );
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [hero, body],
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: GeneratedCatchLayoutTokens.paneLane,
        ),
        child: body,
      ),
    );
  }
}
