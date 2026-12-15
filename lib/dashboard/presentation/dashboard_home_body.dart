import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/dashboard/presentation/dashboard_full_view_model.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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
    final size = CatchRootScope.sizeClassOf(context);
    final next = viewModel.nextEvent;
    final yours = <Widget>[
      if (next == null)
        _NothingBooked(onExplore: actions.onExplore)
      else ...[
        _NextUp(
          event: next,
          now: now,
          organizerName: organizerNames[next.organizerId],
          canCheckIn: viewModel.arrivalAction?.card.eventId == next.eventId,
          checkIn: checkIn,
          showGroupChat: size != CatchWindowSize.compact,
          actions: actions,
        ),
      ],
      if (viewModel.windowedEvents.isNotEmpty ||
          viewModel.pendingReviewEvent != null)
        _AfterEventPrompts(viewModel: viewModel, now: now, actions: actions),
      if (viewModel.weekEvents.isNotEmpty)
        CatchSection(
          key: const ValueKey<String>('dashboard-home-week'),
          title: context.l10n.dashboardHomeLaterThisWeek,
          children: [
            for (final event in viewModel.weekEvents)
              _BookingRow(
                event: event,
                organizerName: organizerNames[event.organizerId],
                onTap: () => actions.onOpenBooking(event),
              ),
          ],
        ),
      // The way into every plan sits under what it summarises.
      CatchButton(
        key: actionKey('plans'),
        label: context.l10n.dashboardHomeYourPlans,
        variant: CatchButtonVariant.secondary,
        size: CatchButtonSize.md,
        trailing: CatchIcon(CatchIcons.forward),
        onPressed: actions.onOpenPlans,
      ),
    ];
    final discover = <Widget>[
      if (viewModel.nearYou.data?.isNotEmpty ?? true)
        _NearYou(section: viewModel.nearYou, actions: actions),
      if (viewModel.following.data?.isNotEmpty ?? true)
        _Following(section: viewModel.following, actions: actions),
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

String _dayAndTime(DateTime start) =>
    '${EventFormatters.shortWeekday(start)} ${EventFormatters.time(start)}';

CatchMetricValue _placesLeft(AppLocalizations l10n, Event event) =>
    CatchMetricValue(
      value: event.isFull ? l10n.dashboardHomeFull : '${event.spotsRemaining}',
      label: event.isFull ? l10n.dashboardHomeBooked : l10n.dashboardHomeLeft,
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

/// The next booking as the screen's poster, with what to do about it under
/// it: check in once doors open, otherwise open it; directions; and, where
/// there is room, the event's group chat.
class _NextUp extends StatelessWidget {
  const _NextUp({
    required this.event,
    required this.now,
    required this.organizerName,
    required this.canCheckIn,
    required this.checkIn,
    required this.showGroupChat,
    required this.actions,
  });

  final GuestEventCard event;
  final DateTime now;
  final String? organizerName;
  final bool canCheckIn;
  final DashboardCheckInState checkIn;
  final bool showGroupChat;
  final DashboardHomeActions actions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final start = event.localStartTime;
    final day = _dayLabel(l10n, start);
    final checkInPending = canCheckIn && checkIn.isPending;
    return CatchStack(
      key: const ValueKey<String>('dashboard-home-next'),
      gap: CatchStackGap.g12,
      children: [
        CatchSection(
          title: day,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchEventCard(
              title: event.title,
              format: catchFormatForActivity(event.activityKind),
              // The kicker stays one short word: a poster cannot shrink it.
              formatLabel: event.eventFormat.label,
              when: _withinWeek(start)
                  ? event.timeRangeLabel
                  : '${event.longDateLabel} · ${event.timeRangeLabel}',
              place: [event.locationName, ?organizerName].join(' · '),
              onTap: () => actions.onOpenBooking(event),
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
                key: DashboardHomeBody.actionKey('checkIn'),
                label: l10n.dashboardEventFocusRailLabelCheckIn,
                leading: CatchIcon(CatchIcons.scanQr),
                status: checkInPending
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                fullWidth: true,
                onPressed: checkInPending
                    ? null
                    : () => actions.onCheckIn(event),
              )
            else
              CatchButton(
                key: DashboardHomeBody.actionKey('viewEvent'),
                label: l10n.dashboardEventFocusRailLabelViewEvent,
                leading: CatchIcon(CatchIcons.ticket),
                fullWidth: true,
                onPressed: () => actions.onOpenBooking(event),
              ),
            CatchButton(
              key: DashboardHomeBody.actionKey('directions'),
              label: l10n.dashboardEventFocusRailLabelDirections,
              variant: CatchButtonVariant.secondary,
              leading: CatchIcon(CatchIcons.directions),
              fullWidth: true,
              onPressed: () => actions.onDirections(event),
            ),
            if (showGroupChat)
              CatchButton(
                key: DashboardHomeBody.actionKey('groupChat'),
                label: l10n.dashboardHomeGroupChat,
                variant: CatchButtonVariant.secondary,
                leading: CatchIcon(CatchIcons.conversations),
                fullWidth: true,
                onPressed: () => actions.onGroupChat(event),
              ),
          ],
        ),
        if (canCheckIn && checkIn.error != null)
          CatchLocalizedErrorBanner(
            checkIn.error!,
            context: AppErrorContext.dashboard,
            onRetry: actions.onResetCheckInError,
          ),
      ],
    );
  }

  bool _withinWeek(DateTime start) => start.isBefore(dashboardHomeWeekEnd(now));

  /// "Tonight" or "Today", "Tomorrow", the weekday within the week, else
  /// "Next up".
  String _dayLabel(AppLocalizations l10n, DateTime start) {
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
}

/// One of the guest's other bookings this week.
class _BookingRow extends StatelessWidget {
  const _BookingRow({
    required this.event,
    required this.organizerName,
    required this.onTap,
  });

  final GuestEventCard event;
  final String? organizerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final start = event.localStartTime;
    return CatchIndexRow(
      key: ValueKey<String>('dashboard-home-booking-${event.eventId}'),
      date: _dateTile(start, event.activityKind),
      title: event.title,
      meta: [EventFormatters.time(start), ?organizerName].join(' · '),
      onTap: onTap,
    );
  }
}

/// Home before the first booking: where the next one will show, and the
/// way to Explore.
class _NothingBooked extends StatelessWidget {
  const _NothingBooked({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchEmptyState(
      key: const ValueKey<String>('dashboard-home-nothing-booked'),
      icon: CatchIcons.date,
      title: l10n.dashboardHomeNothingBookedTitle,
      message: l10n.dashboardHomeNothingBookedBody,
      actions: [
        CatchButton(
          key: DashboardHomeBody.actionKey('findEvent'),
          label: l10n.dashboardHomeFindSomething,
          onPressed: onExplore,
        ),
      ],
    );
  }
}

/// Home's loading shape, drawn from the real components.
class DashboardHomeLoading extends StatelessWidget {
  const DashboardHomeLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final row = CatchIndexRow(
      title: l10n.dashboardHomeLaterThisWeek,
      meta: l10n.dashboardHomeYourPlans,
      date: const CatchIndexRowDate(day: '', date: ''),
      onTap: null,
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

/// The stay-in-touch windows still open and the latest event waiting for a
/// review, as rows on one tile.
class _AfterEventPrompts extends StatelessWidget {
  const _AfterEventPrompts({
    required this.viewModel,
    required this.now,
    required this.actions,
  });

  final DashboardFullViewModel viewModel;
  final DateTime now;
  final DashboardHomeActions actions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final review = viewModel.pendingReviewEvent;
    final rows = [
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
          chevron: true,
          onTap: () => actions.onStayInTouch(window.event),
        ),
      if (review != null)
        CatchIndexRow(
          key: ValueKey<String>('dashboard-home-review-${review.eventId}'),
          icon: CatchIcons.feedback,
          iconTone: CatchIndexRowTone.info,
          title: l10n.dashboardHomeReviewTitle(eventName: review.title),
          subtitle: l10n.dashboardHomeReviewBody,
          titleMaxLines: 2,
          chevron: true,
          onTap: () => actions.onReview(review),
        ),
    ];
    return CatchSurface(
      key: const ValueKey<String>('dashboard-home-after-event'),
      padding: CatchSurfacePadding.sm,
      child: CatchSection(children: rows),
    );
  }
}

/// Events this week in the guest's city: a rail of posters on phones, a
/// grid wider, with the way to Explore under it.
class _NearYou extends StatelessWidget {
  const _NearYou({required this.section, required this.actions});

  final DashboardSectionModel<List<Event>> section;
  final DashboardHomeActions actions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final size = CatchRootScope.sizeClassOf(context);
    final events = section.data;
    return CatchStack(
      key: const ValueKey<String>('dashboard-home-near-you'),
      gap: CatchStackGap.g12,
      children: [
        CatchSection(
          title: l10n.dashboardHomeNearYouTitle,
          dividers: CatchSectionPlacement.none,
          children: [
            if (section.hasError)
              CatchLocalizedErrorState(
                section.error!,
                context: AppErrorContext.dashboard,
                mode: CatchErrorStateMode.compact,
                onRetry: actions.onRetryNearYou,
              )
            else
              CatchSkeleton.content(
                enabled: section.isLoading,
                child: CatchRail(
                  label: l10n.dashboardHomeNearYouTitle,
                  itemWidth: CatchLayout.recommendationRailItemMinWidth,
                  wrap: size == CatchWindowSize.compact
                      ? CatchRailMode.never
                      : CatchRailMode.always,
                  children: [
                    if (events == null)
                      for (var index = 0; index < 2; index += 1)
                        CatchEventCard(
                          title: l10n.dashboardHomeNearYouTitle,
                          format: CatchFormat.games,
                          when: l10n.dashboardHomeLaterThisWeek,
                          place: l10n.dashboardHomeYourPlans,
                        )
                    else
                      for (final event in events)
                        CatchEventCard(
                          key: ValueKey<String>(
                            'dashboard-home-near-you-${event.id}',
                          ),
                          title: event.title,
                          format: catchFormatForActivity(event.activityKind),
                          formatLabel: event.eventFormat.label,
                          when: _dayAndTime(event.localStartTime),
                          place: event.locationName,
                          counts: [_placesLeft(l10n, event)],
                          onTap: () => actions.onOpenEvent(event),
                        ),
                  ],
                ),
              ),
          ],
        ),
        if (events != null)
          CatchButton(
            key: DashboardHomeBody.actionKey('explore'),
            label: l10n.dashboardHomeSeeMoreOnExplore,
            variant: CatchButtonVariant.quiet,
            size: CatchButtonSize.sm,
            trailing: CatchIcon(CatchIcons.forward),
            onPressed: actions.onExplore,
          ),
      ],
    );
  }
}

/// Coming events from organisers the guest follows, with how full each is.
class _Following extends StatelessWidget {
  const _Following({required this.section, required this.actions});

  final DashboardSectionModel<List<Event>> section;
  final DashboardHomeActions actions;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final events = section.data;
    return CatchSection(
      key: const ValueKey<String>('dashboard-home-following'),
      title: l10n.dashboardHomeFollowingTitle,
      children: [
        if (section.hasError)
          CatchLocalizedErrorState(
            section.error!,
            context: AppErrorContext.dashboard,
            mode: CatchErrorStateMode.compact,
            onRetry: actions.onRetryFollowing,
          )
        else if (events == null)
          for (var index = 0; index < 2; index += 1)
            CatchSkeleton.content(
              child: CatchIndexRow(
                title: l10n.dashboardHomeFollowingTitle,
                meta: l10n.dashboardHomeLaterThisWeek,
                date: const CatchIndexRowDate(day: '', date: ''),
                onTap: null,
              ),
            )
        else
          for (final event in events)
            CatchIndexRow(
              key: ValueKey<String>('dashboard-home-following-${event.id}'),
              date: _dateTile(event.localStartTime, event.activityKind),
              title: event.title,
              meta: [
                ?event.organizerSummary?.name,
                event.isFree
                    ? l10n.dashboardHomeFree
                    : EventFormatters.priceInPaise(
                        event.priceInPaise,
                        currencyCode: event.currency,
                      ),
              ].join(' · '),
              status: event.isFull
                  ? l10n.dashboardHomeFull
                  : l10n.dashboardHomePlacesLeft(count: event.spotsRemaining),
              statusTone: event.isFull
                  ? CatchIndexRowTone.danger
                  : CatchIndexRowTone.neutral,
              progress: CatchIndexRowProgress(
                value: event.signedUpCount,
                max: event.capacityLimit > 0 ? event.capacityLimit : 1,
                label: l10n.dashboardHomeBooked,
              ),
              onTap: () => actions.onOpenEvent(event),
            ),
      ],
    );
  }
}
