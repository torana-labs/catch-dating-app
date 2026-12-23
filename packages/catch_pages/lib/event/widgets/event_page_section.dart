import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/reviews/review_keys.dart';
import 'package:catch_platform/maps/map_preview.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

// The event page's sections, in the page model's order. Each draws one part
// of [EventPageState] from catch_ui components and owns no reads.

/// The kind of event and its name: the page's one heading.
class EventHeading extends StatelessWidget {
  const EventHeading({super.key, required this.kicker, required this.title});

  final String? kicker;
  final String title;

  @override
  Widget build(BuildContext context) => CatchStack(
    gap: CatchStackGap.g8,
    children: [
      if (kicker case final kicker?)
        CatchText(kicker, variant: CatchTextVariant.labelKicker),
      CatchText(title, variant: CatchTextVariant.pageTitle),
    ],
  );
}

/// The top of the page. With a photo, the photo, and the heading follows it.
/// Without one, the format's colour, and the heading sits in it.
class EventHeroImage extends StatelessWidget {
  const EventHeroImage({
    super.key,
    required this.title,
    required this.kicker,
    required this.format,
    required this.photoUrl,
    required this.framed,
  });

  final String title;
  final String? kicker;
  final CatchFormat format;
  final String? photoUrl;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final photo = photoUrl;
    if (!CatchHeroImage.hasImage(photo)) {
      final color = CatchSurfaceColor.values.firstWhere(
        (color) => color.format == format,
      );
      final heading = EventHeading(kicker: kicker, title: title);
      if (framed) {
        return CatchSurface(
          block: CatchSurfaceBlock.spotlight,
          color: color,
          child: heading,
        );
      }
      return CatchSurface(
        block: CatchSurfaceBlock.band,
        color: color,
        padding: CatchSurfacePadding.lg,
        child: Padding(
          padding: EdgeInsets.only(
            top:
                MediaQuery.paddingOf(context).top +
                CatchTopBarTokens.compactRowMinHeight +
                CatchSpacing.s4,
          ),
          child: heading,
        ),
      );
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

/// How the event stands for this guest, said once and before anything else.
class EventStatusSection extends StatelessWidget {
  const EventStatusSection({
    super.key,
    required this.status,
    this.onAddToCalendar,
    this.onInvite,
    this.onCheckIn,
    this.onManage,
    this.onWriteReview,
    this.writeReviewLabel,
  });

  final EventPageStatus status;
  final ValueChanged<BuildContext>? onAddToCalendar;
  final ValueChanged<BuildContext>? onInvite;
  final VoidCallback? onCheckIn;
  final VoidCallback? onManage;
  final VoidCallback? onWriteReview;
  final String? writeReviewLabel;

  @override
  Widget build(BuildContext context) {
    final body = status.body;
    switch (status.kind) {
      case EventPageStatusKind.cancelled:
        return CatchBanner(
          tone: CatchBannerTone.danger,
          title: status.title,
          message: body ?? '',
        );
      case EventPageStatusKind.booked:
      case EventPageStatusKind.offer:
        final calendar = onAddToCalendar;
        final invite = onInvite;
        return CatchSurface(
          block: CatchSurfaceBlock.spotlight,
          color: CatchSurfaceColor.ink,
          child: CatchStack(
            gap: CatchStackGap.g16,
            children: [
              CatchStack(
                gap: CatchStackGap.g4,
                children: [
                  CatchText(
                    status.title,
                    variant: CatchTextVariant.displaySection,
                  ),
                  if (body != null)
                    CatchText(body, variant: CatchTextVariant.body),
                ],
              ),
              if (onCheckIn case final checkIn?)
                CatchButton(
                  label: 'Check in',
                  variant: CatchButtonVariant.light,
                  fullWidth: true,
                  onPressed: checkIn,
                )
              else if (calendar != null || invite != null)
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g8,
                  equal: true,
                  children: [
                    if (invite != null)
                      Builder(
                        builder: (anchor) => CatchButton(
                          label: 'Invite a friend',
                          variant: CatchButtonVariant.light,
                          fullWidth: true,
                          onPressed: () => invite(anchor),
                        ),
                      ),
                    if (calendar != null)
                      Builder(
                        builder: (anchor) => CatchButton(
                          label: 'Add to calendar',
                          variant: CatchButtonVariant.secondary,
                          fullWidth: true,
                          onPressed: () => calendar(anchor),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        );
      case EventPageStatusKind.waitlisted:
      case EventPageStatusKind.requested:
      case EventPageStatusKind.attended:
      case EventPageStatusKind.live:
      case EventPageStatusKind.ended:
        return CatchSurface(
          child: CatchStack(
            gap: CatchStackGap.g12,
            children: [
              CatchStack(
                gap: CatchStackGap.g2,
                children: [
                  CatchText(status.title, variant: CatchTextVariant.titleRow),
                  if (body != null)
                    CatchText(
                      body,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                ],
              ),
              if (onManage case final manage?)
                CatchButton(
                  label: 'Manage',
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: manage,
                ),
              if (onWriteReview case final write?)
                CatchButton(
                  label: writeReviewLabel ?? 'Write a review',
                  fullWidth: true,
                  onPressed: write,
                ),
            ],
          ),
        );
    }
  }
}

/// Who hosts it, when and where: one row each, once on the page. The price
/// joins them only when no booking bar carries it.
class EventFactsSection extends StatelessWidget {
  const EventFactsSection({
    super.key,
    required this.state,
    required this.showsPrice,
    required this.onOpenOrganizer,
    required this.onOpenMap,
    required this.onMessage,
  });

  final EventPageState state;
  final bool showsPrice;
  final VoidCallback onOpenOrganizer;
  final VoidCallback? onOpenMap;
  final VoidCallback? onMessage;

  @override
  Widget build(BuildContext context) {
    final host = state.host;
    final message = onMessage;
    return CatchSection(
      children: [
        CatchIndexRow(
          leading: CatchAvatar(
            size: CatchAvatarSize.md.extent,
            name: host.name,
            imageUrl: state.organizer.logoUrl,
            variant: CatchAvatarVariant.square,
          ),
          title: host.name,
          titleMaxLines: 2,
          badge: host.verified
              ? const CatchIndexRowBadge(
                  label: 'Verified',
                  tone: CatchBadgeTone.success,
                )
              : null,
          subtitle: host.rating ?? state.organizer.meta,
          density: CatchIndexRowSize.regular,
          trailing: message == null
              ? null
              : CatchButton(
                  label: 'Message',
                  variant: CatchButtonVariant.secondary,
                  size: CatchButtonSize.sm,
                  onPressed: message,
                ),
          chevron: message == null,
          onTap: onOpenOrganizer,
        ),
        CatchIndexRow(
          icon: CatchIcons.eventOutlined,
          title: state.when.value,
          subtitle: state.when.note,
          density: CatchIndexRowSize.regular,
          onTap: null,
        ),
        CatchIndexRow(
          icon: CatchIcons.locationOnOutlined,
          title: state.where.value,
          titleMaxLines: 3,
          subtitle: state.where.note,
          density: CatchIndexRowSize.regular,
          chevron: onOpenMap != null,
          onTap: onOpenMap,
        ),
        if (showsPrice)
          CatchIndexRow(
            icon: CatchIcons.ticket,
            title: state.price.value,
            subtitle: state.price.note,
            density: CatchIndexRowSize.regular,
            onTap: null,
          ),
      ],
    );
  }
}

/// What a guest with a booking or a request can open or change.
class EventYourPlaceSection extends StatelessWidget {
  const EventYourPlaceSection({
    super.key,
    required this.state,
    required this.over,
    required this.checkInOpen,
    required this.onOpenCompanion,
    required this.onManage,
  });

  final EventPageYourPlace state;
  final bool over;
  final bool checkInOpen;
  final VoidCallback onOpenCompanion;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: over ? 'Keep in touch' : 'Your booking',
      children: [
        if (state.companion && !checkInOpen)
          CatchIndexRow(
            icon: CatchIcons.magic,
            title: l10n.eventsEventDetailBodyTitleEventCompanion,
            subtitle: over
                ? 'See who you met and follow up.'
                : 'Check in when you arrive.',
            density: CatchIndexRowSize.regular,
            chevron: true,
            onTap: onOpenCompanion,
          ),
        if (state.chat)
          CatchIndexRow(
            icon: CatchIcons.chat,
            title: l10n.eventChatTitle,
            subtitle: over
                ? 'Talk to everyone who went.'
                : l10n.eventChatEntryBody,
            density: CatchIndexRowSize.regular,
            chevron: true,
            onTap: () {},
          ),
        if (state.manage)
          CatchIndexRow(
            icon: CatchIcons.settingsOutlined,
            title: 'Manage booking',
            subtitle: 'Messages, how your answers are used, or cancel.',
            density: CatchIndexRowSize.regular,
            chevron: true,
            onTap: onManage,
          ),
      ],
    );
  }
}

/// Coming on your own: what the host does so nobody stands alone. It is the
/// page's one black block until the guest has a place; after that their own
/// status is, and this turns quiet.
class EventWelcomeSection extends StatelessWidget {
  const EventWelcomeSection({
    super.key,
    required this.welcome,
    this.quiet = false,
  });

  final List<EventPageWelcome> welcome;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final content = CatchStack(
      gap: CatchStackGap.g8,
      children: [
        const CatchText(
          'Coming on your own?',
          variant: CatchTextVariant.labelKicker,
          tone: CatchTextTone.info,
        ),
        const CatchText(
          'You won’t be sitting alone.',
          variant: CatchTextVariant.sectionTitle,
        ),
        CatchSection(
          children: [
            for (final item in welcome)
              CatchIndexRow(
                title: switch (item) {
                  EventPageWelcome.introductions => 'A first hello',
                  EventPageWelcome.sharedActivities =>
                    'Something to do together',
                },
                body: switch (item) {
                  EventPageWelcome.introductions =>
                    'Your host makes introductions at the start, so you have '
                        'an easy reason to say hello.',
                  EventPageWelcome.sharedActivities =>
                    'The activity gives every conversation a starting point, '
                        'even if you arrive knowing nobody.',
                },
                density: CatchIndexRowSize.regular,
                onTap: null,
              ),
          ],
        ),
      ],
    );
    return quiet
        ? CatchSurface(child: content)
        : CatchSurface(
            block: CatchSurfaceBlock.spotlight,
            color: CatchSurfaceColor.ink,
            child: content,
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

/// The map and what to do on arrival. The venue's name is in the facts.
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

  static bool hasContent(EventPagePlace place) =>
      place.coordinate != null ||
      place.note != null ||
      place.routeDistance != null;

  @override
  Widget build(BuildContext context) {
    final coordinate = place.coordinate;
    final note = [?place.note, ?place.routeDistance].join(' · ');
    return CatchSection(
      title: 'Getting there',
      dividers: CatchSectionPlacement.none,
      children: [
        CatchStack(
          gap: CatchStackGap.g12,
          children: [
            if (coordinate != null)
              AspectRatio(
                aspectRatio: CatchAspectRatio.wide16x9,
                child: CatchPosterImage(
                  media: MapPreview(
                    coordinate: coordinate,
                    path: place.routePath,
                    fallbackLabel: 'Map',
                    enableNetworkTiles: enableNetworkTiles,
                  ),
                ),
              ),
            if (note.isNotEmpty) CatchText(note),
          ],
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
      children: [
        for (final note in notes)
          CatchIndexRow(
            title: note.label,
            body: note.body,
            density: CatchIndexRowSize.regular,
            onTap: null,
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
    return CatchStack(
      gap: CatchStackGap.g4,
      children: [
        CatchText(going.title, variant: CatchTextVariant.sectionTitle),
        CatchText(going.note, tone: CatchTextTone.secondary),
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
    this.showsWrite = true,
  });

  final EventPageReviews reviews;
  final VoidCallback? onWrite;
  final bool showsWrite;
  final ValueChanged<Review>? onRespond;

  @override
  Widget build(BuildContext context) {
    final writeLabel = reviews.writeLabel;
    final respond = onRespond;
    return CatchStack(
      children: [
        CatchSection(
          title: context.l10n.eventPageReviewsTitle,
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
                trailing: CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g4,
                  align: CatchStackAlign.center,
                  children: [
                    CatchIcon(CatchIcons.rating, size: CatchIconSize.xs),
                    CatchText(
                      review.rating.replaceAll('★ ', ''),
                      numeric: true,
                    ),
                  ],
                ),
                density: CatchIndexRowSize.roomy,
                onTap: switch (review.review) {
                  final own? when respond != null => () => respond(own),
                  _ => null,
                },
              ),
          ],
        ),
        if (writeLabel != null && showsWrite)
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
    return CatchSection(
      title: more.title,
      children: [
        for (final item in more.events.take(3))
          CatchIndexRow(
            date: CatchIndexRowDate(
              day: EventFormatters.shortMonth(item.event.localStartTime),
              date: '${item.event.localStartTime.day}',
              format: item.format,
            ),
            title: item.title,
            titleMaxLines: 2,
            subtitle:
                '${EventFormatters.shortWeekday(item.event.localStartTime)}, '
                '${EventFormatters.time(item.event.localStartTime)} · '
                '${item.event.place}',
            value: item.price,
            density: CatchIndexRowSize.regular,
            chevron: true,
            onTap: () => onOpenEvent(item.event),
          ),
      ],
    );
  }
}
