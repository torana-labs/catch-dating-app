import 'package:catch_consumer_app/home/dashboard_full_view_model.dart';
import 'package:catch_consumer_app/home/widgets/near_you_section.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the guest can do from Home; the screen turns each into navigation
/// or a command.
class DashboardHomeActions {
  const DashboardHomeActions({
    required this.onOpenBooking,
    required this.onCheckIn,
    required this.onDirections,
    required this.onGroupChat,
    required this.onStayInTouch,
    required this.onReview,
    required this.onOpenEvent,
    required this.onOpenPlans,
    required this.onExplore,
    required this.onRetryNearYou,
    required this.onRetryFollowing,
    required this.onRetryAfterEvent,
    required this.onResetCheckInError,
  });

  final ValueChanged<GuestEventCard> onOpenBooking;
  final ValueChanged<GuestEventCard> onCheckIn;
  final ValueChanged<GuestEventCard> onDirections;
  final ValueChanged<GuestEventCard> onGroupChat;
  final ValueChanged<GuestEventCard> onStayInTouch;
  final ValueChanged<GuestEventCard> onReview;
  final ValueChanged<Event> onOpenEvent;
  final VoidCallback onOpenPlans;
  final VoidCallback onExplore;
  final VoidCallback onRetryNearYou;
  final VoidCallback onRetryFollowing;

  /// Reads the nights out and the reviews behind the after-event prompts
  /// again.
  final VoidCallback onRetryAfterEvent;
  final VoidCallback onResetCheckInError;
}

/// Whether the check-in command is running or failed.
class DashboardCheckInState {
  const DashboardCheckInState({this.isPending = false, this.error});

  static const idle = DashboardCheckInState();

  final bool isPending;
  final Object? error;
}

/// Home in board order: the next booking and what to do about it, the
/// after-event prompts, the rest of the week with the way into Your plans,
/// then what is on near the guest and from the organisers they follow.
///
/// Phones and tablets read it as one column; the tablet's rail wraps into
/// a grid. Expanded windows put the guest's own plans on the left and the
/// discovery sections on the right.
class DashboardHomeBody extends StatelessWidget {
  const DashboardHomeBody({
    super.key,
    required this.viewModel,
    required this.now,
    required this.actions,
    this.organizerNames = const <String, String>{},
    this.checkIn = DashboardCheckInState.idle,
  });

  static Key actionKey(String action) =>
      ValueKey<String>('dashboard-home-action-$action');

  final DashboardFullViewModel viewModel;
  final DateTime now;
  final DashboardHomeActions actions;

  /// Organizer names by id, for the bookings; missing names are left out.
  final Map<String, String> organizerNames;
  final DashboardCheckInState checkIn;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final size = CatchRootScope.sizeClassOf(context);
    final next = viewModel.nextEvent;

    // The next booking as the screen's poster, with what to do about it
    // under it: check in once doors open, otherwise open it; directions;
    // and, where there is room, the event's group chat.
    final Widget? nextUp;
    if (next == null) {
      nextUp = null;
    } else {
      final start = next.localStartTime;
      final organizerName = organizerNames[next.organizerId];
      final canCheckIn = viewModel.arrivalAction?.card.eventId == next.eventId;
      final checkInPending = canCheckIn && checkIn.isPending;
      final checkInError = canCheckIn ? checkIn.error : null;
      nextUp = CatchStack(
        key: const ValueKey<String>('dashboard-home-next'),
        children: [
          CatchSection(
            title: _dayLabel(l10n, start, now),
            dividers: CatchSectionPlacement.none,
            children: [
              CatchEventCard(
                title: next.title,
                format: catchFormatForActivity(next.activityKind),
                // The kicker stays one short word: a poster cannot shrink it.
                formatLabel: next.eventFormat.label,
                when: start.isBefore(dashboardHomeWeekEnd(now))
                    ? next.timeRangeLabel
                    : '${next.longDateLabel} · ${next.timeRangeLabel}',
                place: [next.locationName, ?organizerName].join(' · '),
                onTap: () => actions.onOpenBooking(next),
              ),
            ],
          ),
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            equal: true,
            children: [
              if (canCheckIn)
                CatchButton(
                  key: actionKey('checkIn'),
                  label: l10n.dashboardEventFocusRailLabelCheckIn,
                  leading: CatchIcon(CatchIcons.scanQr),
                  status: checkInPending
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  fullWidth: true,
                  onPressed: checkInPending
                      ? null
                      : () => actions.onCheckIn(next),
                )
              else
                CatchButton(
                  key: actionKey('viewEvent'),
                  label: l10n.dashboardEventFocusRailLabelViewEvent,
                  leading: CatchIcon(CatchIcons.ticket),
                  fullWidth: true,
                  onPressed: () => actions.onOpenBooking(next),
                ),
              CatchButton(
                key: actionKey('directions'),
                label: l10n.dashboardEventFocusRailLabelDirections,
                variant: CatchButtonVariant.secondary,
                leading: CatchIcon(CatchIcons.directions),
                fullWidth: true,
                onPressed: () => actions.onDirections(next),
              ),
              if (size != CatchWindowSize.compact)
                CatchButton(
                  key: actionKey('groupChat'),
                  label: l10n.dashboardHomeGroupChat,
                  variant: CatchButtonVariant.secondary,
                  leading: CatchIcon(CatchIcons.conversations),
                  fullWidth: true,
                  onPressed: () => actions.onGroupChat(next),
                ),
            ],
          ),
          if (checkInError != null)
            CatchLocalizedErrorBanner(
              checkInError,
              context: AppErrorContext.dashboard,
              onRetry: actions.onResetCheckInError,
            ),
        ],
      );
    }

    // The stay-in-touch windows still open and the latest event waiting
    // for a review, as rows on one tile. When what they are made from could
    // not be read, a line says so.
    final review = viewModel.pendingReviewEvent;
    final afterEvent = <Widget>[
      if (CatchFilled.of([
            for (final window in viewModel.windowedEvents)
              CatchIndexRow(
                key: ValueKey<String>(
                  'dashboard-home-window-${window.event.eventId}',
                ),
                icon: CatchIcons.people,
                iconTone: CatchIndexRowTone.success,
                title: l10n.dashboardHomeStayInTouchTitle(
                  eventName: window.event.title,
                ),
                subtitle: l10n.dashboardHomeStayInTouchBody(
                  hours: _hoursLeft(window.windowClosesAt, now),
                ),
                titleMaxLines: 2,
                onTap: () => actions.onStayInTouch(window.event),
                end: const CatchRowEnd.opens(),
              ),
            if (review != null)
              CatchIndexRow(
                key: ValueKey<String>(
                  'dashboard-home-review-${review.eventId}',
                ),
                icon: CatchIcons.feedback,
                iconTone: CatchIndexRowTone.info,
                title: l10n.dashboardHomeReviewTitle(eventName: review.title),
                subtitle: l10n.dashboardHomeReviewBody,
                titleMaxLines: 2,
                onTap: () => actions.onReview(review),
                end: const CatchRowEnd.opens(),
              ),
          ])
          case final rows?)
        CatchSurface(
          key: const ValueKey<String>('dashboard-home-after-event'),
          padding: CatchSurfacePadding.sm,
          child: CatchSection(children: [...rows]),
        ),
      if (viewModel.afterEventFailed)
        CatchSection.failed(
          key: const ValueKey<String>('dashboard-home-after-event-failed'),
          message: l10n.loadFailedPastEvents,
          retryLabel: l10n.sharedActionTryAgain,
          onRetry: actions.onRetryAfterEvent,
        ),
    ];

    // The guest's other bookings this week.
    final Widget? week = switch (CatchFilled.of(viewModel.weekEvents)) {
      null => null,
      final events => CatchSection(
        key: const ValueKey<String>('dashboard-home-week'),
        title: l10n.dashboardHomeLaterThisWeek,
        children: [
          for (final event in events)
            CatchIndexRow(
              key: ValueKey<String>('dashboard-home-booking-${event.eventId}'),
              date: _dateTile(event.localStartTime, event.activityKind),
              title: event.title,
              meta: [
                EventFormatters.time(event.localStartTime),
                ?organizerNames[event.organizerId],
              ].join(' · '),
              onTap: () => actions.onOpenBooking(event),
              end: const CatchRowEnd.opens(),
            ),
        ],
      ),
    };

    // Events this week in the guest's city, with the way to Explore under
    // them unless the page already leads with it.
    final nearYou = viewModel.nearYou;
    final Widget? nearYouSection = (nearYou.data?.isNotEmpty ?? true)
        ? NearYouSection(
            events: nearYou,
            onOpenEvent: actions.onOpenEvent,
            onRetry: actions.onRetryNearYou,
            onExplore: next == null ? null : actions.onExplore,
          )
        : null;

    // Coming events from organisers the guest follows, with how full each
    // is.
    final following = viewModel.following;
    final followingEvents = following.data;
    final Widget? followingSection = following.hasError
        ? CatchSection.failed(
            key: const ValueKey<String>('dashboard-home-following'),
            title: l10n.dashboardHomeFollowingTitle,
            message: l10n.loadFailedEvents,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: actions.onRetryFollowing,
          )
        : followingEvents == null
        ? CatchSection.loading(
            key: const ValueKey<String>('dashboard-home-following'),
            title: l10n.dashboardHomeFollowingTitle,
          )
        : switch (CatchFilled.of(followingEvents)) {
            null => null,
            final events => CatchSection(
              key: const ValueKey<String>('dashboard-home-following'),
              title: l10n.dashboardHomeFollowingTitle,
              children: [
                for (final event in events)
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'dashboard-home-following-${event.id}',
                    ),
                    date: _dateTile(event.localStartTime, event.activityKind),
                    title: event.title,
                    meta: [
                      ?event.organizerSummary?.name,
                      dashboardEventPrice(l10n, event),
                    ].join(' · '),
                    progress: CatchIndexRowProgress(
                      value: event.signedUpCount,
                      max: event.capacityLimit > 0 ? event.capacityLimit : 1,
                      label: l10n.dashboardHomeBooked,
                    ),
                    onTap: () => actions.onOpenEvent(event),
                    end: CatchRowEnd.value(
                      event.isFull
                          ? l10n.dashboardHomeFull
                          : l10n.dashboardHomePlacesLeft(
                              count: event.spotsRemaining,
                            ),
                      tone: event.isFull
                          ? CatchIndexRowTone.danger
                          : CatchIndexRowTone.neutral,
                    ),
                  ),
              ],
            ),
          };

    final discover = <Widget>[?nearYouSection, ?followingSection];

    // Before the first booking the message leads, and what there is to do
    // follows it.
    if (nextUp == null) {
      return CatchPageBody(
        child: CatchEmptyState.because(
          CatchEmptyReason.firstUse(
            title: l10n.dashboardPlansBookedEmpty,
            message: l10n.emptyHomeBody,
            action: CatchEmptyAction(
              key: actionKey('findEvent'),
              label: l10n.dashboardHomeFindSomething,
              onPressed: actions.onExplore,
            ),
          ),
          key: const ValueKey<String>('dashboard-home-nothing-booked'),
          icon: CatchIcons.date,
          next: [...afterEvent, ...discover],
        ),
      );
    }

    final yours = <Widget>[
      nextUp,
      ...afterEvent,
      ?week,
      // The way into every plan sits under what it summarises.
      CatchButton(
        key: actionKey('plans'),
        label: l10n.dashboardHomeYourPlans,
        variant: CatchButtonVariant.secondary,
        size: CatchButtonSize.md,
        trailing: CatchIcon(CatchIcons.forward),
        onPressed: actions.onOpenPlans,
      ),
    ];

    if (size == CatchWindowSize.expanded) {
      return CatchPageBody(
        child: CatchPaneLayout(
          pattern: CatchPaneLayoutMode.feed,
          children: [
            CatchStack(gap: CatchStackGap.g28, children: yours),
            CatchStack(gap: CatchStackGap.g28, children: discover),
          ],
        ),
      );
    }
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.section,
        children: [...yours, ...discover],
      ),
    );
  }
}

/// What an event costs, as Home says it.
String dashboardEventPrice(AppLocalizations l10n, Event event) => event.isFree
    ? l10n.dashboardHomeFree
    : EventFormatters.priceInPaise(
        event.priceInPaise,
        currencyCode: event.currency,
      );

CatchIndexRowDate _dateTile(DateTime start, ActivityKind kind) =>
    CatchIndexRowDate(
      day: EventFormatters.shortWeekday(start),
      date: '${start.day}',
      format: catchFormatForActivity(kind),
    );

int _hoursLeft(DateTime closesAt, DateTime now) {
  final remaining = closesAt.difference(now);
  if (remaining.isNegative) return 0;
  return (remaining.inMinutes / 60).ceil();
}

/// "Tonight" or "Today", "Tomorrow", the weekday within the week, else
/// "Next up".
String _dayLabel(AppLocalizations l10n, DateTime start, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(start.year, start.month, start.day);
  final days = day.difference(today).inDays;
  if (days <= 0) {
    return start.hour >= 17
        ? l10n.dashboardHomeTonight
        : l10n.dashboardHomeToday;
  }
  if (days == 1) return l10n.dashboardHomeTomorrow;
  if (days < dashboardHomeWeekDays) {
    return EventFormatters.longWeekday(start);
  }
  return l10n.dashboardHomeNextUp;
}

/// Home's loading shape, drawn from the real components.
class DashboardHomeSkeleton extends StatelessWidget {
  const DashboardHomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = CatchIndexRow(
      title: l10n.dashboardHomeLaterThisWeek,
      meta: l10n.dashboardHomeYourPlans,
      date: const CatchIndexRowDate(day: '', date: ''),
      onTap: null,
      end: const CatchRowEnd.none(),
    );
    return CatchPageBody(
      child: CatchSkeleton.content(
        child: CatchStack(
          gap: CatchStackGap.section,
          children: [
            CatchEventCard(
              title: l10n.dashboardHomeNextUp,
              format: CatchFormat.games,
              when: l10n.dashboardHomeTonight,
              place: l10n.dashboardHomeLaterThisWeek,
            ),
            CatchSection(
              title: l10n.dashboardHomeLaterThisWeek,
              children: [row, row],
            ),
          ],
        ),
      ),
    );
  }
}
