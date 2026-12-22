import 'package:catch_events/domain/page_event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/reviews/review_keys.dart';
import 'package:catch_platform/maps/map_preview.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

// The event page's sections, in the page model's order. Each draws one part
// of [EventPageState] from catch_ui components and owns no reads.

/// The photo, or the format poster when the event has none.
class EventHeroImage extends StatelessWidget {
  const EventHeroImage({
    super.key,
    required this.title,
    required this.format,
    required this.photoUrl,
    required this.when,
    required this.place,
    required this.framed,
  });

  final String title;
  final CatchFormat format;
  final String? photoUrl;
  final String? when;
  final String place;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final photo = photoUrl;
    if (!CatchHeroImage.hasImage(photo)) {
      final poster = CatchEventCard(
        title: title,
        format: format,
        // The intro under the hero carries the kicker; a poster cannot
        // shrink a long one.
        when: when,
        place: place,
      );
      return framed ? poster : CatchPageBody(child: poster);
    }
    final image = CatchHeroImage(
      imageUrl: photo,
      semanticLabel: title,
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

class EventIntroSection extends StatelessWidget {
  const EventIntroSection({
    super.key,
    required this.state,
    required this.onOpenOrganizer,
  });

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
          collapseBelow: CatchWindowSize.medium,
          children: [
            // The website's fact tile: a small tile with words for a value.
            for (final fact in [state.when, state.where, state.price])
              CatchSurface(
                padding: CatchSurfacePadding.sm,
                child: CatchStack(
                  gap: CatchStackGap.g2,
                  children: [
                    CatchText(
                      fact.label,
                      variant: CatchTextVariant.labelKicker,
                      tone: CatchTextTone.secondary,
                    ),
                    CatchText(fact.value, variant: CatchTextVariant.titleRow),
                    if (fact.note case final note?)
                      CatchText(
                        note,
                        variant: CatchTextVariant.bodyMeta,
                        tone: CatchTextTone.secondary,
                      ),
                  ],
                ),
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
class EventYourPlaceSection extends StatelessWidget {
  const EventYourPlaceSection({
    super.key,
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

class EventPlanSection extends StatelessWidget {
  const EventPlanSection({super.key, required this.plan});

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

class EventWhereSection extends StatelessWidget {
  const EventWhereSection({
    super.key,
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
                path: place.routePath,
                fallbackLabel: place.mapLabel,
                enableNetworkTiles: enableNetworkTiles,
              ),
            ),
          ),
        CatchIndexRow(
          title: place.name,
          subtitle: switch ((place.note, place.routeDistance)) {
            (final note?, final route?) => '$note · $route',
            (final note, final route) => note ?? route,
          },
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

class EventGoodToKnowSection extends StatelessWidget {
  const EventGoodToKnowSection({super.key, required this.notes});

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

class EventGoingSection extends StatelessWidget {
  const EventGoingSection({super.key, required this.going});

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

class EventOrganizerCard extends StatelessWidget {
  const EventOrganizerCard({
    super.key,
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
      // The row pads its top and bottom; the card owes it the sides.
      child: Padding(
        padding: CatchInsets.contentHorizontal,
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

class EventPageReviewsSection extends StatelessWidget {
  const EventPageReviewsSection({
    super.key,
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
                onTap: switch (review.review) {
                  final own? when respond != null => () => respond(own),
                  _ => null,
                },
              ),
          ],
        ),
        if (writeLabel != null)
          CatchButton(
            key: ReviewKeys.writeReviewButton,
            label: writeLabel,
            variant: CatchButtonVariant.secondary,
            fullWidth: true,
            onPressed: onWrite,
          ),
      ],
    );
  }
}

class EventMoreSection extends StatelessWidget {
  const EventMoreSection({
    super.key,
    required this.more,
    required this.onOpenEvent,
  });

  final EventPageMore more;
  final ValueChanged<PageEvent> onOpenEvent;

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
        return CatchEventCard(
          variant: CatchEventCardVariant.compact,
          title: event.title,
          format: event.format,
          formatLabel: event.formatLabel,
          when: event.when,
          price: event.price,
          imageUrl: event.photoUrl,
          onTap: () => onOpenEvent(event.event),
          semanticLabel: '${event.title}, ${event.when}',
        );
      },
    );
  }
}
