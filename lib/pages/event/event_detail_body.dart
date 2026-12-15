import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/reviews/domain/review.dart';
import 'package:catch_dating_app/pages/event/event_page_state.dart';
import 'package:catch_dating_app/pages/event/location/map_preview.dart';
import 'package:catch_l10n/l10n.dart';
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
  final ValueChanged<Event> onOpenEvent;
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
    final photo = _EventPageHero(state: state, framed: !compact);
    final tag = heroTag;
    final hero = tag == null
        ? photo
        : CatchHeroViewport(tag: tag, child: photo);
    final sections = <Widget>[
      if (!compact) hero,
      _EventPageIntro(state: state, onOpenOrganizer: onOpenOrganizer),
      if (!state.yourPlace.isEmpty || messages != null)
        _EventPageYourPlace(
          state: state.yourPlace,
          onOpenCompanion: onOpenCompanion,
          onInvite: onInvite,
          messages: messages,
        ),
      if (state.plan case final plan?) _EventPagePlan(plan: plan),
      _EventPageWhere(
        place: state.place,
        onOpenMap: onOpenMap,
        enableNetworkTiles: enableMapNetworkTiles,
      ),
      if (state.goodToKnow.isNotEmpty)
        _EventPageGoodToKnow(notes: state.goodToKnow),
      if (state.going case final going?) _EventPageGoing(going: going),
      _EventPageOrganizerCard(
        organizer: state.organizer,
        onOpen: onOpenOrganizer,
        onMessage: onMessageHost,
      ),
      if (state.reviews case final reviews?)
        _EventPageReviews(
          reviews: reviews,
          onWrite: onWriteReview,
          onRespond: onRespondToReview,
        ),
      if (state.more case final more?)
        _EventPageMore(more: more, onOpenEvent: onOpenEvent),
    ];
    final body = CatchPageBody(
      child: CatchStack(gap: CatchStackGap.section, children: sections),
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

/// The photo, or the format poster when the event has none.
class _EventPageHero extends StatelessWidget {
  const _EventPageHero({required this.state, required this.framed});

  final EventPageState state;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final photo = state.photoUrl;
    if (!CatchHeroImage.hasImage(photo)) {
      final poster = CatchEventCard(
        title: state.title,
        format: state.format,
        formatLabel: state.kicker,
        when: state.when.note,
        place: state.where.value,
      );
      return framed ? poster : CatchPageBody(child: poster);
    }
    final image = CatchHeroImage(
      imageUrl: photo,
      semanticLabel: state.title,
      showScrim: !framed,
    );
    return AspectRatio(
      aspectRatio: framed
          ? CatchAspectRatio.wide16x9
          : CatchAspectRatio.standardPhoto,
      child: framed ? CatchPosterImage(media: image) : image,
    );
  }
}

class _EventPageIntro extends StatelessWidget {
  const _EventPageIntro({required this.state, required this.onOpenOrganizer});

  final EventPageState state;
  final VoidCallback onOpenOrganizer;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final host = state.host;
    final description = state.description;
    return CatchStack(
      gap: CatchStackGap.g24,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              state.kicker,
              variant: CatchTextVariant.labelKicker,
              tone: CatchTextTone.secondary,
            ),
            CatchText(state.title, variant: CatchTextVariant.pageTitle),
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g4,
              align: CatchStackAlign.center,
              wrap: true,
              children: [
                CatchText(
                  l10n.eventPageHostedBy,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
                CatchButton(
                  label: host.name,
                  variant: CatchButtonVariant.quiet,
                  size: CatchButtonSize.sm,
                  onPressed: onOpenOrganizer,
                ),
                if (host.verified)
                  CatchIcon(
                    CatchIcons.protected,
                    size: CatchIconSize.xs,
                    label: l10n.eventPageVerifiedOrganizer,
                  ),
                if (host.rating case final rating?)
                  CatchText(
                    '· $rating',
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
              ],
            ),
          ],
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          equal: true,
          children: [
            for (final fact in [state.when, state.where, state.price])
              CatchMetricTile.stat(
                label: fact.label,
                value: fact.value,
                note: fact.note,
              ),
          ],
        ),
        if (description != null)
          CatchText(description, variant: CatchTextVariant.bodyLead),
      ],
    );
  }
}

/// The booked guest's own rows, then the event chat and message choices.
class _EventPageYourPlace extends StatelessWidget {
  const _EventPageYourPlace({
    required this.state,
    required this.onOpenCompanion,
    required this.onInvite,
    required this.messages,
  });

  final EventPageYourPlace state;
  final VoidCallback onOpenCompanion;
  final ValueChanged<BuildContext> onInvite;
  final Widget? messages;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final messages = this.messages;
    return CatchSection(
      title: l10n.eventPageYourPlaceTitle,
      children: [
        if (state.companion)
          CatchIndexRow(
            icon: CatchIcons.magic,
            title: l10n.eventsEventDetailBodyTitleEventCompanion,
            subtitle: l10n.eventsEventDetailBodyBodyCheckInSeeYour,
            chevron: true,
            onTap: onOpenCompanion,
          ),
        if (state.invite)
          Builder(
            builder: (rowContext) => CatchIndexRow(
              icon: CatchIcons.send,
              title: l10n.eventsEventDetailBodyTitleBringSomeoneIntoThe,
              subtitle: l10n.eventsEventDetailBodyBodyYourSpotIsBooked,
              chevron: true,
              onTap: () => onInvite(rowContext),
            ),
          ),
        ?messages,
      ],
    );
  }
}

class _EventPagePlan extends StatelessWidget {
  const _EventPagePlan({required this.plan});

  final EventPagePlan plan;

  @override
  Widget build(BuildContext context) {
    final steps = plan.steps;
    return CatchSection(
      title: plan.title,
      timeline: true,
      dividers: CatchSectionPlacement.none,
      children: [
        for (final (index, step) in steps.indexed)
          CatchIndexRow(
            time: step.time,
            marker: index == steps.length - 1
                ? CatchIndexRowTone.neutral
                : CatchIndexRowTone.info,
            title: step.title,
            subtitle: step.body,
            value: step.tag,
            density: CatchIndexRowSize.compact,
            titleMaxLines: 2,
            onTap: null,
          ),
      ],
    );
  }
}

class _EventPageWhere extends StatelessWidget {
  const _EventPageWhere({
    required this.place,
    required this.onOpenMap,
    required this.enableNetworkTiles,
  });

  final EventPagePlace place;
  final VoidCallback? onOpenMap;
  final bool enableNetworkTiles;

  @override
  Widget build(BuildContext context) {
    final coordinate = place.coordinate;
    return CatchSection(
      title: context.l10n.eventPageWhereTitle,
      dividers: CatchSectionPlacement.none,
      children: [
        if (coordinate != null)
          AspectRatio(
            aspectRatio: CatchAspectRatio.wide16x9,
            child: CatchPosterImage(
              media: MapPreview(
                coordinate: coordinate,
                fallbackLabel: place.mapLabel,
                enableNetworkTiles: enableNetworkTiles,
              ),
            ),
          ),
        CatchIndexRow(
          title: place.name,
          subtitle: place.note,
          titleMaxLines: 3,
          density: CatchIndexRowSize.compact,
          chevron: onOpenMap != null,
          semanticLabel: onOpenMap == null
              ? null
              : '${place.name}. ${context.l10n.eventPageOpenMap}',
          onTap: onOpenMap,
        ),
      ],
    );
  }
}

class _EventPageGoodToKnow extends StatelessWidget {
  const _EventPageGoodToKnow({required this.notes});

  final List<EventPageNote> notes;

  @override
  Widget build(BuildContext context) {
    return CatchSection(
      title: context.l10n.eventsEventDetailOverviewSectionTitleGoodToKnow,
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            for (final note in notes)
              CatchSurface(
                padding: CatchSurfacePadding.sm,
                child: CatchStack(
                  gap: CatchStackGap.g4,
                  children: [
                    CatchText(
                      note.label,
                      variant: CatchTextVariant.labelKicker,
                      tone: switch (note.tone) {
                        EventPageNoteTone.info => CatchTextTone.info,
                        EventPageNoteTone.danger => CatchTextTone.danger,
                        EventPageNoteTone.success => CatchTextTone.success,
                        EventPageNoteTone.warning => CatchTextTone.warning,
                        EventPageNoteTone.secondary => CatchTextTone.secondary,
                      },
                    ),
                    CatchText(note.body, variant: CatchTextVariant.bodySmall),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _EventPageGoing extends StatelessWidget {
  const _EventPageGoing({required this.going});

  final EventPageGoing going;

  @override
  Widget build(BuildContext context) {
    return CatchSurface(
      child: CatchStack(
        gap: CatchStackGap.g2,
        children: [
          CatchText(going.title, variant: CatchTextVariant.titleRow),
          CatchText(
            going.note,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        ],
      ),
    );
  }
}

class _EventPageOrganizerCard extends StatelessWidget {
  const _EventPageOrganizerCard({
    required this.organizer,
    required this.onOpen,
    required this.onMessage,
  });

  final EventPageOrganizer organizer;
  final VoidCallback onOpen;
  final VoidCallback? onMessage;

  @override
  Widget build(BuildContext context) {
    final message = onMessage;
    final card = CatchSurface(
      padding: CatchSurfacePadding.none,
      onPress: onOpen,
      semanticLabel:
          '${organizer.name}. ${context.l10n.eventPageOrganizerOpen}',
      child: CatchIndexRow(
        leading: CatchAvatar(
          size: CatchAvatarSize.md.extent,
          name: organizer.name,
          imageUrl: organizer.logoUrl,
          variant: CatchAvatarVariant.square,
        ),
        title: organizer.name,
        subtitle: organizer.meta,
        density: CatchIndexRowSize.regular,
        chevron: true,
        onTap: null,
      ),
    );
    if (message == null) return card;
    return CatchStack(
      gap: CatchStackGap.g8,
      children: [
        card,
        CatchButton(
          label: context.l10n.eventsEventDetailBodyTooltipMessageHost,
          variant: CatchButtonVariant.secondary,
          leading: CatchIcon(CatchIcons.chat),
          fullWidth: true,
          onPressed: message,
        ),
      ],
    );
  }
}

class _EventPageReviews extends StatelessWidget {
  const _EventPageReviews({
    required this.reviews,
    required this.onWrite,
    required this.onRespond,
  });

  final EventPageReviews reviews;
  final VoidCallback? onWrite;
  final ValueChanged<Review>? onRespond;

  @override
  Widget build(BuildContext context) {
    final writeLabel = reviews.writeLabel;
    final respond = onRespond;
    return CatchStack(
      children: [
        CatchSection(
          title: context.l10n.eventPageReviewsTitle,
          note: reviews.note,
          children: [
            for (final review in reviews.items)
              CatchIndexRow(
                title: review.name,
                badge: CatchIndexRowBadge(
                  label: review.badge,
                  tone: review.verified
                      ? CatchBadgeTone.success
                      : CatchBadgeTone.neutral,
                ),
                body: review.body,
                meta: review.meta,
                value: review.rating,
                density: CatchIndexRowSize.roomy,
                onTap: respond == null ? null : () => respond(review.review),
              ),
          ],
        ),
        if (writeLabel != null)
          CatchButton(
            label: writeLabel,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: onWrite,
          ),
      ],
    );
  }
}

class _EventPageMore extends StatelessWidget {
  const _EventPageMore({required this.more, required this.onOpenEvent});

  final EventPageMore more;
  final ValueChanged<Event> onOpenEvent;

  @override
  Widget build(BuildContext context) {
    return CatchSection.horizontal(
      title: more.title,
      itemCount: more.events.length,
      height: null,
      itemWidth: const CatchRailItemWidth.fractional(
        fraction: CatchLayout.recommendationRailItemWidthFraction,
        min: CatchLayout.recommendationRailItemMinWidth,
        max: CatchLayout.recommendationRailItemMaxWidth,
      ),
      itemBuilder: (context, index) {
        final event = more.events[index];
        return CatchSurface(
          onPress: () => onOpenEvent(event.event),
          semanticLabel: '${event.title}, ${event.when}',
          child: CatchStack(
            gap: CatchStackGap.g4,
            children: [
              CatchText(
                event.when,
                variant: CatchTextVariant.labelKicker,
                tone: CatchTextTone.secondary,
              ),
              CatchText(
                event.title,
                variant: CatchTextVariant.titleRow,
                maxLines: 2,
              ),
              CatchText(
                event.price,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The page's loading shape, drawn from the real components: the poster,
/// the head and two sections of rows.
class EventDetailLoadingBody extends StatelessWidget {
  const EventDetailLoadingBody({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = CatchIndexRow(
      title: l10n.eventPageWhereTitle,
      subtitle: l10n.eventPageOpenMap,
      onTap: null,
      density: CatchIndexRowSize.roomy,
    );
    return CatchSkeleton.content(
      child: CatchPageBody(
        child: CatchStack(
          gap: CatchStackGap.section,
          children: [
            CatchEventCard(
              title: l10n.eventPageWhereTitle,
              format: CatchFormat.games,
              when: l10n.eventPageFactWhen,
              place: l10n.eventPageFactWhere,
            ),
            CatchSection(title: l10n.eventPageWhereTitle, children: [row, row]),
            CatchSection(
              title: l10n.eventPageReviewsTitle,
              children: [row, row],
            ),
          ],
        ),
      ),
    );
  }
}
