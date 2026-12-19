import 'package:catch_dating_app/pages/frame/notifications/foreground_notification_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'shell_chrome.g.dart';

// The chrome both apps' shells share: Firebase Messaging start-up for the
// signed-in person and the destination items. Each app's shell owns its own
// tab bar, destinations and route frame.

@riverpod
Future<void> appShellFcmInitialization(
  Ref ref,
  String uid,
  GoRouter router,
) async {
  final fcmService = ref.watch(fcmServiceProvider);
  if (!fcmService.isSupportedPlatform) return;

  await fcmService.initialize(
    uid: uid,
    router: router,
    // SDK delivery occurs outside provider construction. Do not use a delayed
    // build-time state mutation to establish the presentation session. The
    // controller lives for one signed-in period, so it is read on delivery,
    // and a delivery after this shell's session has gone is dropped.
    onForegroundMessage: (message) {
      if (!ref.mounted) return;
      ref.read(foregroundNotificationControllerProvider.notifier)
        ..startSession(uid)
        ..receive(uid, message);
    },
  );
}

class AppShellNavigationItem {
  const AppShellNavigationItem({
    required this.destination,
    required this.materialIcon,
    required this.materialSelectedIcon,
    required this.cupertinoIcon,
    required this.cupertinoSelectedIcon,
    this.branchIndex,
    this.showsUnreadBadge = false,
    this.iconBuilder,
    this.selectedIconBuilder,
    this.onLongPress,
    this.semanticValue,
    this.semanticHint,
  });

  final AppShellNavigationDestination destination;
  final int? branchIndex;
  final IconData materialIcon;
  final IconData materialSelectedIcon;
  final IconData cupertinoIcon;
  final IconData cupertinoSelectedIcon;
  final bool showsUnreadBadge;
  final WidgetBuilder? iconBuilder;
  final WidgetBuilder? selectedIconBuilder;
  final VoidCallback? onLongPress;
  final String? semanticValue;
  final String? semanticHint;
}

enum AppShellNavigationDestination {
  consumerHome,
  consumerExplore,
  consumerChats,
  consumerProfile,
  hostToday,
  hostEvents,
  hostAudience,
  hostInbox,
  hostOrganizer;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    AppShellNavigationDestination.consumerHome => l10n.consumerNavigationHome,
    AppShellNavigationDestination.consumerExplore =>
      l10n.consumerNavigationExplore,
    AppShellNavigationDestination.consumerChats => l10n.consumerNavigationChats,
    AppShellNavigationDestination.consumerProfile =>
      l10n.consumerNavigationProfile,
    AppShellNavigationDestination.hostToday => l10n.hostNavigationToday,
    AppShellNavigationDestination.hostEvents => l10n.hostNavigationEvents,
    AppShellNavigationDestination.hostAudience => l10n.hostNavigationAudience,
    AppShellNavigationDestination.hostInbox => l10n.hostNavigationInbox,
    AppShellNavigationDestination.hostOrganizer => l10n.hostNavigationOrganizer,
  };
}
