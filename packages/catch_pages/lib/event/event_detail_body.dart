import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/event/widgets/event_page_section.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The event page, section by section in the page model's order: the photo,
/// the head and three facts, what it is, the guest's own place, the plan,
/// where, good to know, who's going, the organiser, what people say and
/// more from the organiser. A section the model leaves empty is not drawn.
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
    this.onWriteReview,
    this.onRespondToReview,
    this.onMessageHost,
    this.messages,
    this.heroTag,
    this.enableMapNetworkTiles = true,
  });

  final EventPageState state;
  final VoidCallback onOpenOrganizer;

  /// Null when there is no meeting point to show on a map.
  final VoidCallback? onOpenMap;
  final ValueChanged<PageEvent> onOpenEvent;
  final VoidCallback onOpenCompanion;

  /// Takes the row's context, so the share sheet anchors to it.
  final ValueChanged<BuildContext> onInvite;
  final VoidCallback? onWriteReview;

  /// Null unless the viewer hosts the event and can answer reviews.
  final ValueChanged<Review>? onRespondToReview;

  /// Null unless the guest can write to the organiser's host.
  final VoidCallback? onMessageHost;

  /// The event chat and message preferences, which own their reads.
  final Widget? messages;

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
      when: state.when.note,
      place: state.where.value,
      framed: !compact,
    );
    final tag = heroTag;
    final hero = tag == null
        ? photo
        : CatchHeroViewport(tag: tag, child: photo);
    final sections = <Widget>[
      EventIntroSection(state: state, onOpenOrganizer: onOpenOrganizer),
      if (!state.yourPlace.isEmpty || messages != null)
        EventYourPlaceSection(
          state: state.yourPlace,
          onOpenCompanion: onOpenCompanion,
          onInvite: onInvite,
          messages: messages,
        ),
      if (state.plan case final plan?) EventPlanSection(plan: plan),
      EventWhereSection(
        place: state.place,
        onOpenMap: onOpenMap,
        enableNetworkTiles: enableMapNetworkTiles,
      ),
      if (state.goodToKnow.isNotEmpty)
        EventGoodToKnowSection(notes: state.goodToKnow),
      if (state.going case final going?) EventGoingSection(going: going),
      EventOrganizerCard(
        organizer: state.organizer,
        onOpen: onOpenOrganizer,
        onMessage: onMessageHost,
      ),
      if (state.reviews case final reviews?)
        EventPageReviewsSection(
          reviews: reviews,
          onWrite: onWriteReview,
          onRespond: onRespondToReview,
        ),
      if (state.more case final more?)
        EventMoreSection(more: more, onOpenEvent: onOpenEvent),
    ];
    return _EventPageLane(hero: hero, compact: compact, children: sections);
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
      when: EventFormatters.time(opening.localStartTime),
      place: opening.locationName,
      framed: !compact,
    );
    final tag = heroTag;
    final hero = tag == null
        ? photo
        : CatchHeroViewport(tag: tag, child: photo);
    return _EventPageLane(
      hero: hero,
      compact: compact,
      children: [
        CatchText(opening.title, variant: CatchTextVariant.pageTitle),
        sections,
      ],
    );
  }
}

/// The page's lane: the photo runs edge to edge over the sections on phones,
/// and heads them inside the 600 px reading lane from medium.
class _EventPageLane extends StatelessWidget {
  const _EventPageLane({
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
