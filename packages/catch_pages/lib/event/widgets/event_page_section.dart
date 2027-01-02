import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/reviews/review_keys.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/maps/map_preview.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

// The event page's sections. Each draws one part of [EventPageState] from
// catch_ui components and owns no reads; the shared page layout orders them.

/// The kind of event and its name: the page's one heading.
class EventPageHeader extends StatelessWidget {
  const EventPageHeader({
    super.key,
    required this.kicker,
    required this.title,
    this.womenLed = false,
  });

  final String? kicker;
  final String title;

  /// The event is run by women: a badge under the name.
  final bool womenLed;

  @override
  Widget build(BuildContext context) => CatchStack(
    gap: CatchStackGap.g8,
    // The badge is as wide as its words, not the page.
    align: CatchStackAlign.start,
    children: [
      if (kicker case final kicker?)
        CatchText(kicker, variant: CatchTextVariant.labelKicker),
      CatchScreenTitleMarker(
        child: CatchText(title, variant: CatchTextVariant.pageTitle),
      ),
      if (womenLed) CatchBadge(label: context.l10n.organizerPageWomenLed),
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
    this.womenLed = false,
  });

  final String title;
  final String? kicker;
  final CatchFormat format;
  final String? photoUrl;
  final bool framed;

  /// Said in the heading, when there is no photo to put it under.
  final bool womenLed;

  @override
  Widget build(BuildContext context) {
    final photo = photoUrl;
    if (!CatchHeroImage.hasImage(photo)) {
      final color = CatchSurfaceColor.values.firstWhere(
        (color) => color.format == format,
      );
      final heading = EventPageHeader(
        kicker: kicker,
        title: title,
        womenLed: womenLed,
      );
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
        // The color runs up under the status bar and the floating top bar.
        child: CatchStack(
          gap: CatchStackGap.g16,
          children: [
            SizedBox(
              height:
                  MediaQuery.paddingOf(context).top +
                  CatchTopBarTokens.controlExtent,
            ),
            heading,
          ],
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
class EventStatusSection extends StatefulWidget {
  const EventStatusSection({
    super.key,
    required this.status,
    this.onAddToCalendar,
    this.onInvite,
    this.onCheckIn,
    this.onManage,
    this.onWriteReview,
  });

  final EventPageStatus status;
  final ValueChanged<BuildContext>? onAddToCalendar;
  final ValueChanged<BuildContext>? onInvite;
  final VoidCallback? onCheckIn;
  final VoidCallback? onManage;
  final VoidCallback? onWriteReview;

  @override
  State<EventStatusSection> createState() => _EventStatusSectionState();
}

class _EventStatusSectionState extends State<EventStatusSection> {
  // A share sheet points at the button that opened it.
  final _inviteKey = GlobalKey();
  final _calendarKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final body = widget.status.body;
    switch (widget.status.kind) {
      case EventPageStatusKind.cancelled:
        return CatchNotice.inline(
          tone: CatchNoticeTone.danger,
          title: body == null ? null : widget.status.title,
          body: body ?? widget.status.title,
        );
      case EventPageStatusKind.booked:
      case EventPageStatusKind.offer:
      case EventPageStatusKind.approved:
        final calendar = widget.onAddToCalendar;
        final invite = widget.onInvite;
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
                    widget.status.title,
                    variant: CatchTextVariant.displaySection,
                  ),
                  if (body != null) CatchText(body),
                ],
              ),
              if (widget.onCheckIn case final checkIn?)
                CatchButton(
                  label: l10n.eventPageCheckIn,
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
                      CatchButton(
                        key: _inviteKey,
                        label: l10n.eventPageInvite,
                        variant: CatchButtonVariant.light,
                        fullWidth: true,
                        onPressed: () => invite(_inviteKey.currentContext!),
                      ),
                    if (calendar != null)
                      CatchButton(
                        key: _calendarKey,
                        label: l10n.eventPageAddToCalendar,
                        variant: CatchButtonVariant.secondary,
                        fullWidth: true,
                        onPressed: () => calendar(_calendarKey.currentContext!),
                      ),
                  ],
                ),
            ],
          ),
        );
      case EventPageStatusKind.waitlisted:
      case EventPageStatusKind.requested:
      case EventPageStatusKind.started:
      case EventPageStatusKind.attended:
      case EventPageStatusKind.ended:
        final reviewLabel = widget.status.reviewLabel;
        return CatchSurface(
          child: CatchStack(
            children: [
              CatchStack(
                gap: CatchStackGap.g2,
                children: [
                  CatchText(
                    widget.status.title,
                    variant: CatchTextVariant.titleRow,
                  ),
                  if (body != null)
                    CatchText(
                      body,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                    ),
                ],
              ),
              if (widget.onManage case final manage?)
                CatchButton(
                  label: l10n.eventPageManage,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: manage,
                ),
              if (reviewLabel != null)
                CatchButton(
                  key: ReviewKeys.writeReviewButton,
                  label: reviewLabel,
                  fullWidth: true,
                  onPressed: widget.onWriteReview,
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
    this.messagePending = false,
    this.messageFailure,
  });

  final EventPageState state;
  final bool showsPrice;
  final VoidCallback onOpenOrganizer;
  final VoidCallback? onOpenMap;
  final VoidCallback? onMessage;
  final bool messagePending;

  /// Why the chat with the host could not be opened.
  final Object? messageFailure;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final organizer = state.organizer;
    final message = onMessage;
    return CatchSection(
      children: [
        if (messageFailure case final error?)
          CatchLocalizedErrorBanner(error, context: AppErrorContext.event),
        CatchIndexRow(
          leading: CatchAvatar(
            size: CatchAvatarSize.md.extent,
            name: organizer.name,
            imageUrl: organizer.logoUrl,
            variant: CatchAvatarVariant.square,
          ),
          title: organizer.name,
          titleMaxLines: 2,
          badge: organizer.verified
              ? CatchIndexRowBadge(
                  label: l10n.eventPageVerified,
                  tone: CatchBadgeTone.success,
                )
              : null,
          subtitle: organizer.detail,
          end: message == null
              ? const CatchRowEnd.opens()
              : CatchRowEnd.action(
                  label: l10n.organizerPageMessageHost,
                  onPressed: messagePending ? null : message,
                ),
          onTap: onOpenOrganizer,
        ),
        CatchIndexRow(
          icon: CatchIcons.event,
          title: state.when.value,
          subtitle: state.when.note,
          end: const CatchRowEnd.none(),
          onTap: null,
        ),
        CatchIndexRow(
          icon: CatchIcons.location,
          title: state.where.value,
          titleMaxLines: 3,
          subtitle: state.where.note,
          end: onOpenMap == null
              ? const CatchRowEnd.none()
              : const CatchRowEnd.opens(),
          onTap: onOpenMap,
        ),
        if (showsPrice)
          CatchIndexRow(
            icon: CatchIcons.ticket,
            title: state.price.label,
            subtitle: state.price.unit,
            end: const CatchRowEnd.none(),
            onTap: null,
          ),
      ],
    );
  }
}

/// What a guest with a place can open or change.
class EventYourBookingSection extends StatelessWidget {
  const EventYourBookingSection({
    super.key,
    required this.state,
    required this.over,
    required this.checkInOpen,
    required this.onOpenCompanion,
    required this.onOpenChat,
    required this.onRetryChat,
    required this.onManage,
  });

  final EventPageYourBooking state;

  /// The event is over: the rows are for keeping in touch.
  final bool over;

  /// The status block carries the way to check in.
  final bool checkInOpen;
  final VoidCallback onOpenCompanion;
  final VoidCallback? onOpenChat;
  final VoidCallback? onRetryChat;
  final VoidCallback? onManage;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: over
          ? l10n.eventPageKeepInTouchTitle
          : l10n.eventPageYourBookingTitle,
      children: [
        if (state.companion && !checkInOpen)
          CatchIndexRow(
            icon: CatchIcons.magic,
            title: l10n.eventsEventDetailBodyTitleEventCompanion,
            subtitle: over
                ? l10n.eventPageCompanionAfter
                : l10n.eventPageCompanionBefore,
            end: const CatchRowEnd.opens(),
            onTap: onOpenCompanion,
          ),
        if (state.chat != EventPageChat.hidden)
          CatchIndexRow(
            icon: CatchIcons.chat,
            title: l10n.eventChatTitle,
            subtitle: state.chat == EventPageChat.failed
                ? l10n.eventPageChatFailed
                : over
                ? l10n.eventPageChatAfter
                : l10n.eventChatEntryBody,
            end: state.chat == EventPageChat.failed
                ? CatchRowEnd.action(
                    label: l10n.eventPageChatRetry,
                    onPressed: onRetryChat,
                  )
                : const CatchRowEnd.opens(),
            onTap: state.chat == EventPageChat.failed ? null : onOpenChat,
          ),
        if (state.canLeave || state.preferences)
          CatchIndexRow(
            icon: CatchIcons.settings,
            title: state.canLeave
                ? l10n.eventPageManageTitle
                : l10n.eventPagePreferencesTitle,
            subtitle: state.canLeave
                ? l10n.eventPageManageBody
                : l10n.eventPagePreferencesBody,
            end: const CatchRowEnd.opens(),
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
    required this.title,
    required this.welcome,
    this.quiet = false,
  });

  final String title;
  final List<EventPageWelcome> welcome;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final content = CatchStack(
      gap: CatchStackGap.g8,
      children: [
        CatchText(
          l10n.eventPageWelcomeKicker,
          variant: CatchTextVariant.labelKicker,
          tone: CatchTextTone.info,
        ),
        CatchText(title, variant: CatchTextVariant.sectionTitle),
        CatchSection(
          children: [
            for (final item in welcome)
              CatchIndexRow(
                title: switch (item) {
                  EventPageWelcome.introductions =>
                    l10n.eventPageWelcomeHelloTitle,
                  EventPageWelcome.sharedActivities =>
                    l10n.eventPageWelcomeTogetherTitle,
                },
                body: switch (item) {
                  EventPageWelcome.introductions =>
                    l10n.eventPageWelcomeHelloBody,
                  EventPageWelcome.sharedActivities =>
                    l10n.eventPageWelcomeTogetherBody,
                },
                end: const CatchRowEnd.none(),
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
            density: CatchIndexRowSize.compact,
            titleMaxLines: 2,
            end: step.tag == null
                ? const CatchRowEnd.none()
                : CatchRowEnd.value(step.tag),
            onTap: null,
          ),
      ],
    );
  }
}

/// The map and what to do on arrival. The venue's name is in the facts.
class EventGettingThereSection extends StatelessWidget {
  const EventGettingThereSection({
    super.key,
    required this.place,
    required this.enableNetworkTiles,
  });

  final EventPagePlace place;
  final bool enableNetworkTiles;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final coordinate = place.coordinate;
    final note = [?place.note, ?place.routeDistance].join(' · ');
    return CatchSection(
      title: l10n.eventPageWhereTitle,
      dividers: CatchSectionPlacement.none,
      footer: coordinate == null || note.isEmpty ? null : CatchText(note),
      children: [
        if (coordinate != null)
          AspectRatio(
            aspectRatio: CatchAspectRatio.wide16x9,
            child: CatchPosterImage(
              media: MapPreview(
                coordinate: coordinate,
                path: place.routePath,
                fallbackLabel: l10n.eventPageMap,
                enableNetworkTiles: enableNetworkTiles,
              ),
            ),
          )
        else if (note.isNotEmpty)
          CatchText(note),
      ],
    );
  }
}

class EventGoodToKnowSection extends StatelessWidget {
  const EventGoodToKnowSection({super.key, required this.notes});

  final List<EventPageNote> notes;

  @override
  Widget build(BuildContext context) => CatchSection(
    title: context.l10n.eventsEventDetailOverviewSectionTitleGoodToKnow,
    children: [
      for (final note in notes)
        CatchIndexRow(
          title: note.label,
          body: note.body,
          end: const CatchRowEnd.none(),
          onTap: null,
        ),
    ],
  );
}

/// How many are going. The page names nobody.
class EventGoingSection extends StatelessWidget {
  const EventGoingSection({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => CatchSection(
    title: context.l10n.eventPageGoingTitle(count: count),
    children: [
      CatchText(context.l10n.eventPageGoingNote, tone: CatchTextTone.secondary),
    ],
  );
}

class EventPageReviewsSection extends StatelessWidget {
  const EventPageReviewsSection({
    super.key,
    required this.reviews,
    required this.onRespond,
  });

  final List<EventPageReview> reviews;

  /// Null unless the viewer hosts the event and can answer reviews.
  final ValueChanged<Review>? onRespond;

  @override
  Widget build(BuildContext context) {
    final respond = onRespond;
    return CatchSection(
      title: context.l10n.eventPageReviewsTitle,
      children: [
        for (final review in reviews)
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
            footer: switch (review.reply) {
              final reply? => CatchText(
                reply,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
              null => null,
            },
            density: CatchIndexRowSize.roomy,
            end: CatchRowEnd.value(review.rating),
            onTap: switch (review.review) {
              final own? when respond != null => () => respond(own),
              _ => null,
            },
          ),
      ],
    );
  }
}

class EventMoreSection extends StatelessWidget {
  const EventMoreSection({
    super.key,
    required this.events,
    required this.onOpenEvent,
  });

  final List<EventPageMoreEvent> events;
  final ValueChanged<PageEvent> onOpenEvent;

  @override
  Widget build(BuildContext context) => CatchSection(
    title: context.l10n.eventPageMoreTitle,
    children: [
      for (final EventPageMoreEvent(:event, :detail, :format) in events.take(3))
        CatchIndexRow(
          date: CatchIndexRowDate(
            day: EventFormatters.shortMonth(event.localStartTime),
            date: '${event.localStartTime.day}',
            format: format,
          ),
          title: event.title,
          titleMaxLines: 2,
          subtitle: detail,
          end: CatchRowEnd.value(event.priceLabel),
          onTap: () => onOpenEvent(event),
        ),
    ],
  );
}
