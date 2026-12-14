import 'dart:async';

import 'package:catch_dating_app/contexts/events/data/event_calendar_links.dart';
import 'package:catch_dating_app/contexts/events/domain/event_location_links.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/messaging/domain/activity_notification.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizer_name_lookup.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/dashboard/presentation/activity_controller.dart';
import 'package:catch_dating_app/dashboard/presentation/dashboard_event_focus_controller.dart';
import 'package:catch_dating_app/dashboard/presentation/dashboard_full_view_model.dart';
import 'package:catch_dating_app/dashboard/presentation/notifications_list_state.dart';
import 'package:catch_dating_app/dashboard/presentation/widgets/dashboard_empty_sliver_body.dart';
import 'package:catch_dating_app/dashboard/presentation/widgets/empty_hero_card.dart';
import 'package:catch_dating_app/dashboard/presentation/widgets/event_focus_list.dart';
import 'package:catch_dating_app/dashboard/presentation/widgets/organizer_posts_home_section.dart';
import 'package:catch_dating_app/event_success/event_success.dart'
    show showEventVenueSessionScanner;
import 'package:catch_dating_app/event_success/event_success_companion_launcher.dart';
import 'package:catch_dating_app/events/shared/event_check_in_celebration_screen.dart';
import 'package:catch_dating_app/pages/reviews/write_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class DashboardFullSliverBody extends ConsumerStatefulWidget {
  const DashboardFullSliverBody({
    super.key,
    required this.viewModel,
    required this.user,
  });

  final DashboardFullViewModel viewModel;
  final UserProfile user;

  @override
  ConsumerState<DashboardFullSliverBody> createState() =>
      _DashboardFullSliverBodyState();
}

class _DashboardFullSliverBodyState
    extends ConsumerState<DashboardFullSliverBody> {
  @override
  Widget build(BuildContext context) {
    final focusEvents = [
      ...widget.viewModel.windowedEvents.map((window) => window.event),
      ...widget.viewModel.upcomingEvents,
      if (widget.viewModel.pendingReviewEvent != null)
        widget.viewModel.pendingReviewEvent!,
    ];
    final organizerNamesAsync = ref.watch(
      organizerNameLookupProvider(
        OrganizerNameLookupQuery(focusEvents.map((event) => event.organizerId)),
      ),
    );
    final organizerNames = catchAsyncStateFromAsyncValue(
      organizerNamesAsync,
    ).value;
    final checkInMutation = ref.watch(
      DashboardEventFocusController.selfCheckInMutation,
    );

    return SliverToBoxAdapter(
      child: CatchSectionList(
        emptyStateOmitted: true,
        gap: CatchSpacing.micro18,
        children: [
          if (focusEvents.isEmpty) ...[
            EmptyHeroCard(onFindEvent: () => _openExplore(context)),
            const HowCatchWorksSection(),
          ] else
            EventFocusList(
              upcomingEvents: widget.viewModel.upcomingEvents,
              arrivalAction: widget.viewModel.arrivalAction,
              windowedEvents: widget.viewModel.windowedEvents,
              pendingReviewEvent: widget.viewModel.pendingReviewEvent,
              now: ref.watch(dashboardNowProvider),
              onWindowImpression: _logWindowImpression,
              organizerNameBuilder: (event) =>
                  organizerNames?[event.organizerId],
              checkInState: EventFocusCheckInState(
                isPending: checkInMutation.isPending,
                error: checkInMutation.hasError
                    ? (checkInMutation as MutationError).error
                    : null,
              ),
              actions: _buildEventFocusActions(context),
            ),
          if (widget.viewModel.organizerPostNotifications.isNotEmpty)
            OrganizerPostsHomeSection(
              notifications: widget.viewModel.organizerPostNotifications,
              onOpenPost: (notification) =>
                  _openOrganizerPost(context, notification),
            ),
        ],
      ),
    );
  }

  void _logWindowImpression(GuestEventCard event) {
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.catchWindowImpression,
          parameters: {
            AnalyticsParameters.surface: 'home',
            AnalyticsParameters.eventId: event.eventId,
          },
        );
  }

  EventFocusActions _buildEventFocusActions(BuildContext context) {
    return EventFocusActions(
      onViewEvent: (event) => _openEvent(context, event),
      onCheckIn: (event) => _checkIn(context, event),
      onOpenSwipe: (event) => _openSwipe(context, event),
      onWriteReview: (event) => _writeReview(context, event),
      onOpenDirections: _openDirections,
      onAddToCalendar: _addToCalendar,
      onResetCheckInError: () =>
          DashboardEventFocusController(ref: ref).resetSelfCheckInError(),
    );
  }

  void _logAction(String module, String action) {
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.homeActionTap,
          parameters: {
            AnalyticsParameters.homeModule: module,
            AnalyticsParameters.homeAction: action,
          },
        );
  }

  String _moduleForEvent(GuestEventCard event) {
    return widget.viewModel.windowedEvents.any(
          (window) => window.event.eventId == event.eventId,
        )
        ? context.l10n.dashboardDashboardFullVisiblecopyCatchWindow
        : context.l10n.dashboardDashboardFullVisiblecopyFocusRail;
  }

  void _openExplore(BuildContext context) {
    _logAction(
      context.l10n.dashboardDashboardFullVisiblecopyIdleCta,
      context.l10n.dashboardDashboardFullVisiblecopyFindEvent,
    );
    context.go(Routes.exploreScreen.path);
  }

  void _openOrganizerPost(
    BuildContext context,
    ActivityNotification notification,
  ) {
    _logAction(
      context.l10n.dashboardDashboardFullVisiblecopyOrganizerPosts,
      context.l10n.dashboardDashboardFullVisiblecopyOpenPost,
    );
    final parameters = <String, Object>{};
    final organizerId = notification.organizerId;
    final eventId = notification.eventId;
    if (organizerId != null) {
      parameters[AnalyticsParameters.organizerId] = organizerId;
    }
    if (eventId != null) {
      parameters[AnalyticsParameters.eventId] = eventId;
    }
    ref
        .read(appAnalyticsProvider)
        .logEvent(AnalyticsEvents.organizerPostOpen, parameters: parameters);
    unawaited(
      ref
          .read(activityControllerProvider.notifier)
          .markAllRead(uid: notification.uid, notifications: [notification]),
    );
    final route = notificationRoute(notification);
    if (route != null) {
      context.push(route);
    }
  }

  void _openEvent(BuildContext context, GuestEventCard event) {
    _logAction(
      _moduleForEvent(event),
      context.l10n.dashboardDashboardFullVisiblecopyViewEvent,
    );
    // Event detail reads the event itself; the card carries no live terms.
    context.pushNamed(
      Routes.dashboardEventDetailScreen.name,
      pathParameters: {
        'organizerId': event.organizerId,
        'eventId': event.eventId,
      },
    );
  }

  void _openDirections(GuestEventCard event) {
    _logAction(
      _moduleForEvent(event),
      context.l10n.dashboardDashboardFullVisiblecopyDirections,
    );
    unawaited(
      ref
          .read(externalLinkControllerProvider)
          .openExternal(directionsUriForCard(event)),
    );
  }

  void _addToCalendar(GuestEventCard event) {
    _logAction(
      _moduleForEvent(event),
      context.l10n.dashboardDashboardFullVisiblecopyAddToCalendar,
    );
    unawaited(
      ref.read(eventCalendarControllerProvider).addCardToCalendar(event),
    );
  }

  void _openSwipe(BuildContext context, GuestEventCard event) {
    _logAction(
      _moduleForEvent(event),
      context.l10n.dashboardDashboardFullVisiblecopyOpenCatchWindow,
    );
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          AnalyticsEvents.catchWindowOpen,
          parameters: {
            AnalyticsParameters.surface: 'home',
            AnalyticsParameters.eventId: event.eventId,
          },
        );
    context.pushNamed(
      Routes.eventRecapScreen.name,
      pathParameters: {'eventId': event.eventId},
    );
  }

  void _writeReview(BuildContext context, GuestEventCard event) {
    _logAction(
      _moduleForEvent(event),
      context.l10n.dashboardDashboardFullVisiblecopyWriteReview,
    );
    showWriteReviewSheet(
      context: context,
      organizerId: event.organizerId,
      eventId: event.eventId,
      reviewer: widget.user,
    );
  }

  void _checkIn(BuildContext context, GuestEventCard event) {
    _logAction(
      _moduleForEvent(event),
      context.l10n.dashboardDashboardFullVisiblecopyCheckIn,
    );
    unawaited(_runCheckInFlow(context, event));
  }

  Future<void> _runCheckInFlow(
    BuildContext context,
    GuestEventCard card,
  ) async {
    final controller = DashboardEventFocusController(ref: ref);
    final venueSessionToken = await showEventVenueSessionScanner(
      context: context,
      eventId: card.eventId,
    );
    if (venueSessionToken == null || !context.mounted) return;
    try {
      await DashboardEventFocusController.selfCheckInMutation.run(ref, (
        tx,
      ) async {
        await controller.selfCheckIn(tx, card.eventId, venueSessionToken);
        if (!context.mounted) return;
        // The companion and the celebration need the whole event; read the
        // one event checked in to, not the list.
        final event = await controller.readCheckedInEvent(tx, card.eventId);
        if (event == null || !context.mounted) return;
        final launchResult = await launchEventSuccessCompanionIfAvailable(
          context: context,
          ref: ref,
          uid: widget.user.uid,
          event: event,
        );
        if (!context.mounted ||
            launchResult != EventSuccessCompanionLaunchResult.unavailable) {
          return;
        }
        await Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (routeContext) => EventCheckInCelebrationScreen(
              event: event,
              onViewEvent: () {
                Navigator.of(routeContext).pop();
                GoRouter.of(context).goNamed(
                  Routes.eventDetailScreen.name,
                  pathParameters: {
                    'organizerId': event.organizerId,
                    'eventId': event.id,
                  },
                  extra: event,
                );
              },
              onBackHome: () {
                Navigator.of(routeContext).pop();
                GoRouter.of(context).goNamed(Routes.dashboardScreen.name);
              },
            ),
          ),
        );
      });
    } catch (_) {
      // Mutation state owns the inline error display in EventFocusList.
    }
  }
}
