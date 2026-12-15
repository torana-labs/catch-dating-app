import 'dart:async';

import 'package:catch_dating_app/contexts/bookings/data/guest_event_cards_repository.dart';
import 'package:catch_dating_app/contexts/discovery/data/event_discovery_repository.dart';
import 'package:catch_dating_app/contexts/discovery/data/explore_recommendations_repository.dart';
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_location_links.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/messaging/data/activity_notification_repository.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizer_follow_repository.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizer_name_lookup.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/user_profile.dart';
import 'package:catch_dating_app/dashboard/presentation/dashboard_event_focus_controller.dart';
import 'package:catch_dating_app/dashboard/presentation/dashboard_full_view_model.dart';
import 'package:catch_dating_app/dashboard/presentation/dashboard_home_body.dart';
import 'package:catch_dating_app/dashboard/presentation/your_plans_screen.dart';
import 'package:catch_dating_app/event_success/event_success.dart'
    show showEventVenueSessionScanner;
import 'package:catch_dating_app/event_success/event_success_companion_launcher.dart';
import 'package:catch_dating_app/events/shared/event_check_in_celebration_screen.dart';
import 'package:catch_dating_app/pages/reviews/write_review_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// The consumer Home tab: the guest's time axis.
///
/// It keeps Home's clock, watches [dashboardHomeScreenStateProvider], logs
/// what Home shows and turns the body's actions into navigation and the
/// check-in command. Every read behind it is a listener or a cached read.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  Timer? _homeClock;
  String? _lastLoggedHomeState;
  final Set<String> _loggedModuleImpressions = <String>{};
  final Set<String> _loggedWindowImpressions = <String>{};

  @override
  void initState() {
    super.initState();
    _homeClock = Timer.periodic(dashboardHomeClockTick, (_) {
      if (mounted) ref.invalidate(dashboardNowProvider);
    });
  }

  @override
  void dispose() {
    _homeClock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = ref.watch(dashboardNowProvider);
    final state = ref.watch(dashboardHomeScreenStateProvider);
    _logHomeAnalytics(state, now: now);
    final user = state.user;
    final uid = state.notificationUid;

    final Widget body = switch (state.status) {
      DashboardHomeScreenStatus.loading => const DashboardHomeLoading(),
      DashboardHomeScreenStatus.error => CatchLocalizedErrorState(
        state.error!.error,
        context: AppErrorContext.dashboard,
        onRetry: () => _retry(state.error!),
      ),
      DashboardHomeScreenStatus.empty => CatchPageBody(
        child: CatchEmptyState(
          icon: CatchIcons.explore,
          title: l10n.dashboardDashboardFullViewModelTitleLetSFindYour,
          message: l10n.dashboardHomeNothingBookedBody,
          actions: [
            CatchButton(
              label: l10n.dashboardHomeFindSomething,
              onPressed: _openExplore,
            ),
          ],
        ),
      ),
      DashboardHomeScreenStatus.full => _HomeContent(
        viewModel: state.viewModel!,
        user: user!,
        followedOrganizerIds: state.followedOrganizerIds,
        now: now,
        actions: _actions(state),
      ),
    };

    final header = state.header;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('dashboard-home-scroll-view'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          kicker: _kicker(context, now, header.city),
          title: header.title(l10n),
          actions: [if (uid != null) _ActivityBell(uid: uid)],
          identity: user == null
              ? null
              : CatchTopBarIdentity(
                  name: user.accountDisplayName,
                  label: l10n.dashboardHomeYouLabel,
                  photoUrl: user.primaryPhotoThumbnailUrl,
                  onTap: () => context.go(Routes.profileScreen.path),
                ),
        ),
        body: body,
      ),
    );
  }

  String _kicker(BuildContext context, DateTime now, String? city) {
    final date = DateFormat(
      'EEEE d MMMM',
      Localizations.localeOf(context).toLanguageTag(),
    ).format(now);
    return city == null
        ? date
        : context.l10n.dashboardHomeKicker(date: date, city: city);
  }

  void _retry(DashboardHomeLoadError error) {
    final uid = error.uid;
    switch (error.retryTarget) {
      case DashboardHomeRetryTarget.userProfile:
        ref.invalidate(watchUserProfileProvider);
      case DashboardHomeRetryTarget.memberships:
        if (uid != null) {
          ref.invalidate(watchActiveOrganizerFollowsForUserProvider(uid));
        }
      case DashboardHomeRetryTarget.signedUpEvents:
        if (uid != null) {
          ref.invalidate(watchSignedUpEventCardsProvider(uid));
        }
    }
  }

  DashboardHomeActions _actions(DashboardHomeScreenState state) {
    final user = state.user!;
    final now = ref.read(dashboardNowProvider);
    return DashboardHomeActions(
      onOpenBooking: (event) {
        _logAction(_moduleFor(state, event), 'view_event');
        // Event detail reads the event itself; the card carries no live terms.
        context.pushNamed(
          Routes.dashboardEventDetailScreen.name,
          pathParameters: {
            'organizerId': event.organizerId,
            'eventId': event.eventId,
          },
        );
      },
      onCheckIn: (event) {
        _logAction(_moduleFor(state, event), 'check_in');
        unawaited(_runCheckInFlow(user, event));
      },
      onDirections: (event) {
        _logAction(_moduleFor(state, event), 'directions');
        unawaited(
          ref
              .read(externalLinkControllerProvider)
              .openExternal(directionsUriForCard(event)),
        );
      },
      onGroupChat: (event) {
        _logAction(_moduleFor(state, event), 'group_chat');
        context.pushNamed(
          Routes.eventChatScreen.name,
          pathParameters: {'eventId': event.eventId},
        );
      },
      onStayInTouch: (event) {
        _logAction('catch_window', 'open_catch_window');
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
      },
      onReview: (event) {
        _logAction(_moduleFor(state, event), 'write_review');
        showWriteReviewSheet(
          context: context,
          organizerId: event.organizerId,
          eventId: event.eventId,
          reviewer: user,
        );
      },
      onOpenEvent: (Event event) {
        _logAction('discover', 'view_event');
        context.pushNamed(
          Routes.eventDetailScreen.name,
          pathParameters: event.detailRouteParameters,
          extra: event,
        );
      },
      onOpenPlans: () {
        _logAction('header', 'plans');
        unawaited(YourPlansScreen.open(context, now: now));
      },
      onExplore: _openExplore,
      onRetryNearYou: () => ref.invalidate(discoverableEventsProvider),
      onRetryFollowing: () => ref.invalidate(exploreRecommendedEventsProvider),
      onResetCheckInError: () =>
          DashboardEventFocusController(ref: ref).resetSelfCheckInError(),
    );
  }

  void _openExplore() {
    _logAction('idle_cta', 'find_event');
    context.go(Routes.exploreScreen.path);
  }

  String _moduleFor(DashboardHomeScreenState state, GuestEventCard event) {
    final windows =
        state.viewModel?.windowedEvents ?? const <DashboardCatchWindow>[];
    return windows.any((window) => window.event.eventId == event.eventId)
        ? 'catch_window'
        : 'focus_rail';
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

  void _logHomeAnalytics(
    DashboardHomeScreenState state, {
    required DateTime now,
  }) {
    if (state.status == DashboardHomeScreenStatus.loading ||
        state.status == DashboardHomeScreenStatus.error) {
      return;
    }

    final analytics = ref.read(appAnalyticsProvider);
    final stateValue = dashboardHomeLiveStateFor(
      state,
      now: now,
    ).analyticsValue;
    if (_lastLoggedHomeState != stateValue) {
      _lastLoggedHomeState = stateValue;
      analytics.logEvent(
        AnalyticsEvents.homeOpened,
        parameters: {AnalyticsParameters.homeState: stateValue},
      );
    }

    for (final module in dashboardHomeModuleImpressionsFor(state)) {
      if (!_loggedModuleImpressions.add('$stateValue:$module')) continue;
      analytics.logEvent(
        AnalyticsEvents.homeModuleImpression,
        parameters: {AnalyticsParameters.homeModule: module},
      );
    }
    for (final window
        in state.viewModel?.windowedEvents ?? const <DashboardCatchWindow>[]) {
      if (!_loggedWindowImpressions.add(window.event.eventId)) continue;
      analytics.logEvent(
        AnalyticsEvents.catchWindowImpression,
        parameters: {
          AnalyticsParameters.surface: 'home',
          AnalyticsParameters.eventId: window.event.eventId,
        },
      );
    }
  }

  Future<void> _runCheckInFlow(UserProfile user, GuestEventCard card) async {
    final controller = DashboardEventFocusController(ref: ref);
    final venueSessionToken = await showEventVenueSessionScanner(
      context: context,
      eventId: card.eventId,
    );
    if (venueSessionToken == null || !mounted) return;
    try {
      await DashboardEventFocusController.selfCheckInMutation.run(ref, (
        tx,
      ) async {
        await controller.selfCheckIn(tx, card.eventId, venueSessionToken);
        if (!mounted) return;
        // The companion and the celebration need the whole event; read the
        // one event checked in to, not the list.
        final event = await controller.readCheckedInEvent(tx, card.eventId);
        if (event == null || !mounted) return;
        final launchResult = await launchEventSuccessCompanionIfAvailable(
          context: context,
          ref: ref,
          uid: user.uid,
          event: event,
        );
        if (!mounted ||
            launchResult != EventSuccessCompanionLaunchResult.unavailable) {
          return;
        }
        await _celebrate(event);
      });
    } catch (_) {
      // The mutation state owns the inline error under the buttons.
    }
  }

  Future<void> _celebrate(Event event) async {
    final router = GoRouter.of(context);
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (routeContext) => EventCheckInCelebrationScreen(
          event: event,
          onViewEvent: () {
            Navigator.of(routeContext).pop();
            router.goNamed(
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
            router.goNamed(Routes.dashboardScreen.name);
          },
        ),
      ),
    );
  }
}

/// The full body with the reads only it needs: the bookings' organizer
/// names and the check-in command's state.
class _HomeContent extends ConsumerWidget {
  const _HomeContent({
    required this.viewModel,
    required this.user,
    required this.followedOrganizerIds,
    required this.now,
    required this.actions,
  });

  final DashboardFullViewModel viewModel;
  final UserProfile user;
  final List<String> followedOrganizerIds;
  final DateTime now;
  final DashboardHomeActions actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final organizerIds = {
      for (final event in viewModel.upcomingEvents) event.organizerId,
    };
    final organizerNames = organizerIds.isEmpty
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(
              organizerNameLookupProvider(
                OrganizerNameLookupQuery(organizerIds),
              ),
            ),
          ).value;
    final checkInMutation = ref.watch(
      DashboardEventFocusController.selfCheckInMutation,
    );
    return DashboardHomeBody(
      viewModel: viewModel,
      now: now,
      actions: actions,
      organizerNames: organizerNames ?? const <String, String>{},
      checkIn: DashboardCheckInState(
        isPending: checkInMutation.isPending,
        error: checkInMutation.hasError
            ? (checkInMutation as MutationError).error
            : null,
      ),
    );
  }
}

/// The Activity bell with the unread count.
class _ActivityBell extends ConsumerWidget {
  const _ActivityBell({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notifications = catchAsyncStateFromAsyncValue(
      ref.watch(watchActivityNotificationsProvider(uid)),
    ).value;
    final unread =
        notifications?.where((notification) => notification.isUnread).length ??
        0;
    return CatchIconAction.counted(
      key: const ValueKey<String>('dashboard-home-activity'),
      icon: CatchIcons.notifications,
      count: unread,
      tooltip: unread == 0
          ? l10n.dashboardActivityScreenTitleActivity
          : l10n.dashboardHomeActivityUnread(count: unread),
      onPressed: () {
        ref
            .read(appAnalyticsProvider)
            .logEvent(
              AnalyticsEvents.homeActionTap,
              parameters: {
                AnalyticsParameters.homeModule: 'header',
                AnalyticsParameters.homeAction: 'notifications',
              },
            );
        context.pushNamed(Routes.notificationsScreen.name);
      },
    );
  }
}
