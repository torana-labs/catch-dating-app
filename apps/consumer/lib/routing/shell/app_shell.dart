import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_consumer_app/companion/event_success_companion_launcher.dart';
import 'package:catch_consumer_app/routing/shell/app_shell_active_tab.dart';
import 'package:catch_dating_app/contexts/bookings/data/event_participation_repository.dart';
import 'package:catch_dating_app/contexts/connections/data/match_repository.dart';
import 'package:catch_dating_app/pages/frame/notifications/foreground_notification_controller.dart';
import 'package:catch_dating_app/pages/frame/routing/shell/app_shell_keys.dart';
import 'package:catch_dating_app/pages/frame/routing/shell/shell_chrome.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

// Tab indices — kept in sync with branch order in consumer_router.dart
//   0  Home      (DashboardScreen)
//   1  Explore   (ExploreScreen)
//   2  Chats     (MatchesListScreen)
//   3  Profile   (ProfileScreen)

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uidState = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = uidState.value ?? '';
    final isAuthenticated = uid.isNotEmpty;
    // A signed-out guest sees the sign-in prompt once auth has settled.
    final showGuestAuthCta = !isAuthenticated && uidState.isSettledData;
    final unreadCount = isAuthenticated
        ? ref.watch(totalUnreadCountProvider(uid))
        : 0;
    final errorLogger = ref.read(errorLoggerProvider);
    final analytics = ref.read(appAnalyticsProvider);

    if (isAuthenticated) {
      final router = GoRouter.of(context);
      final fcmInitialization = appShellFcmInitializationProvider(uid, router);
      // FCM initialization is a background side effect; its value is not part
      // of the shell UI. Listening starts the provider and reports failures
      // without rebuilding the keyed StatefulNavigationShell when the future
      // completes.
      ref.listen(fcmInitialization, (previous, next) {
        if (!next.hasError) return;
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: next.error!,
            stack: next.stackTrace,
            library: 'catch_fcm',
            context: ErrorDescription('while initializing Firebase Messaging'),
          ),
        );
      });
      // Listens only to open bookings; a booking that leaves them is read
      // once by id, and launches the companion when it became attended.
      ref.listen(watchEventParticipationsForUserProvider(uid), (_, next) {
        final openBookings = next.asData?.value;
        if (openBookings == null) return;
        final registry = ref.read(eventSuccessCompanionLaunchRegistryProvider);
        final departed = registry.departedEventIdsForUser(
          uid: uid,
          openBookings: openBookings,
        );
        for (final eventId in departed) {
          unawaited(
            launchEventSuccessCompanionIfAttended(
              context: context,
              ref: ref,
              uid: uid,
              eventId: eventId,
            ),
          );
        }
      });
    }

    // Keep observability user IDs in sync with auth state. Also invalidate the
    // user profile stream on sign-out so the next user starts fresh.
    _syncObservabilityUserId(
      uid.isEmpty ? null : uid,
      errorLogger: errorLogger,
      analytics: analytics,
    );
    ref.listen(uidProvider, (prev, next) {
      final uid = next.asData?.value;
      _syncObservabilityUserId(
        uid,
        errorLogger: errorLogger,
        analytics: analytics,
      );
      if (uid != prev?.asData?.value) {
        // Clears the notice on screen too; the controller's own state ends
        // with the signed-in period.
        ref.read(foregroundNotificationControllerProvider.notifier).reset();
      }
      if (uid == null && prev?.asData?.value != null) {
        unawaited(ref.read(fcmServiceProvider).reset());
        ref.invalidate(watchUserProfileProvider);
      }
    });

    final selectedIndex = navigationShell.currentIndex;
    if (!isAuthenticated) {
      return CatchAppShell.withoutNavigation(
        dock: showGuestAuthCta
            ? CatchDock(
                key: AppShellKeys.guestAuthCta,
                primary: guestAuthCtaAction(context),
              )
            : null,
        child: navigationShell,
      );
    }
    // One tab bar that the shell places as a bottom bar, a rail or a sidebar
    // by size class. The app has no CatchRoot above the shell, so the auto
    // layout would always read compact: the shell resolves the window's size
    // class itself, as the Host shell does.
    return CatchAppShell(
      navigation: CatchTabBar<int>(
        key: AppShellKeys.navigationBar,
        layout: consumerShellPlacement(
          CatchWindowSize.fromWidth(MediaQuery.sizeOf(context).width),
        ),
        active: selectedIndex,
        onChanged: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == selectedIndex,
        ),
        items: consumerAppShellTabBarItems(
          context,
          items: consumerAppShellNavigationItems(),
          unreadCount: unreadCount,
        ),
      ),
      child: navigationShell,
    );
  }
}

/// Where the navigation sits for a window size class: a bottom bar on phones,
/// a rail on tablets and a sidebar on wide windows.
CatchTabBarPlacement consumerShellPlacement(CatchWindowSize size) =>
    switch (size) {
      CatchWindowSize.compact => CatchTabBarPlacement.bottom,
      CatchWindowSize.medium => CatchTabBarPlacement.rail,
      CatchWindowSize.expanded => CatchTabBarPlacement.sidebar,
    };

/// The guest app's destinations as tab bar items, in branch order, with the
/// unread count on Chats.
List<CatchTabBarItem<int>> consumerAppShellTabBarItems(
  BuildContext context, {
  required List<AppShellNavigationItem> items,
  required int unreadCount,
}) {
  final l10n = context.l10n;
  final cupertino = prefersCupertinoControls();
  return [
    for (final (fallbackIndex, item) in items.indexed)
      CatchTabBarItem(
        id: item.branchIndex ?? fallbackIndex,
        icon: cupertino ? item.cupertinoIcon : item.materialIcon,
        activeIcon: cupertino
            ? item.cupertinoSelectedIcon
            : item.materialSelectedIcon,
        iconWidget: item.iconBuilder?.call(context),
        activeIconWidget:
            item.selectedIconBuilder?.call(context) ??
            item.iconBuilder?.call(context),
        label: item.destination.localizedLabel(l10n),
        badgeCount: item.showsUnreadBadge ? unreadCount : 0,
        onLongPress: item.onLongPress,
        semanticValue: item.semanticValue,
        semanticHint: item.semanticHint,
      ),
  ];
}

void _syncObservabilityUserId(
  String? uid, {
  required ErrorLogger errorLogger,
  required AppAnalytics analytics,
}) {
  final normalizedUid = uid == null || uid.isEmpty ? null : uid;
  errorLogger.setUserId(normalizedUid);
  analytics.setUserId(normalizedUid);
}

/// What a guest who has not signed in is offered across the bottom instead
/// of the tabs: continue with a phone number, then come back here.
CatchDockAction guestAuthCtaAction(BuildContext context) => CatchDockAction(
  label: context.l10n.consumerAuthContinueWithPhone,
  onPressed: () => context.go(_guestAuthLocation(context)),
);

String _guestAuthLocation(BuildContext context) {
  final from = GoRouterState.of(context).uri.toString();
  return Uri(
    path: Routes.authScreen.path,
    queryParameters: {'from': from.isEmpty ? Routes.exploreScreen.path : from},
  ).toString();
}

/// The guest app's four destinations, in branch order.
List<AppShellNavigationItem> consumerAppShellNavigationItems() => [
  AppShellNavigationItem(
    destination: AppShellNavigationDestination.consumerHome,
    branchIndex: appShellHomeTabIndex,
    materialIcon: CatchIcons.home,
    materialSelectedIcon: CatchIcons.home,
    cupertinoIcon: CupertinoIcons.house,
    cupertinoSelectedIcon: CupertinoIcons.house_fill,
  ),
  AppShellNavigationItem(
    destination: AppShellNavigationDestination.consumerExplore,
    branchIndex: appShellOrganizersTabIndex,
    materialIcon: CatchIcons.explore,
    materialSelectedIcon: CatchIcons.explore,
    cupertinoIcon: CupertinoIcons.person_2,
    cupertinoSelectedIcon: CupertinoIcons.person_2_fill,
  ),
  AppShellNavigationItem(
    destination: AppShellNavigationDestination.consumerChats,
    branchIndex: appShellChatsTabIndex,
    materialIcon: CatchIcons.chat,
    materialSelectedIcon: CatchIcons.chat,
    cupertinoIcon: CupertinoIcons.chat_bubble_2,
    cupertinoSelectedIcon: CupertinoIcons.chat_bubble_2_fill,
    showsUnreadBadge: true,
  ),
  AppShellNavigationItem(
    destination: AppShellNavigationDestination.consumerProfile,
    branchIndex: appShellProfileTabIndex,
    materialIcon: CatchIcons.person,
    materialSelectedIcon: CatchIcons.person,
    cupertinoIcon: CupertinoIcons.person,
    cupertinoSelectedIcon: CupertinoIcons.person_fill,
  ),
];
