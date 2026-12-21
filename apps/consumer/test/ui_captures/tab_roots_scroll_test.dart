import 'dart:io';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_consumer_app/routing/shell/consumer_tab_layout.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_test_support/design_fixtures/profile_surface_fixtures.dart';
import 'package:catch_test_support/ui_captures/shared/capture_viewer.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:catch_test_support/ui_captures/support/page_scroll_probe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;

import 'catalog/screen_capture_catalog.dart';
import 'catalog/shared/match_chat_fixtures.dart';

/// Every guest tab root, in the real shell on an iPhone, where the tab bar
/// floats over the page: the page scrolls once and ends clear of the bar
/// (docs/app_architecture.md, one page-scroll owner).
void main() {
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  final roots = <({String tab, String id, int index, String uid})>[
    (tab: 'Home', id: 'dashboard_home', index: 0, uid: captureViewerUid),
    (tab: 'Explore', id: 'explore_for_you', index: 1, uid: captureViewerUid),
    (
      tab: 'Chats',
      id: 'matches_list_context',
      index: 2,
      uid: matchChatViewerUid,
    ),
    (
      tab: 'Profile',
      id: 'profile_self_you',
      index: 3,
      uid: ProfileSurfaceFixtures.viewerUid,
    ),
  ];

  for (final root in roots) {
    testWidgets(
      'the ${root.tab} tab scrolls its page once, clear of the floating bar',
      (tester) async {
        final entry = findScreenCapture(root.id);
        final output = Directory.systemTemp.createTempSync('guest_tab_root_');
        addTearDown(() => output.deleteSync(recursive: true));
        await captureCatchWidget(
          tester,
          id: entry.id,
          builder: (context) => _GuestRoutedShell(
            activeIndex: root.index,
            child: entry.builder(context),
          ),
          providerOverrides: _withShell(entry, root.uid),
          precache: entry.precache,
          device: CaptureDevice.iphone17Pro,
          disableAnimations: true,
          themes: const [CaptureTheme.dark],
          outputDirectory: output,
          cleanup: entry.cleanup,
          drive: (tester) async {
            await entry.drive?.call(tester);
            await expectOnePageScrollOwner(tester);
          },
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }
}

/// The entry's overrides, then what the signed-in shell reads that the entry
/// leaves alone: a provider overridden twice is an error.
List<Object> _withShell(ScreenCaptureEntry entry, String uid) {
  final own = [...entry.providerOverrides.cast<Override>()];
  final origins = {for (final override in own) override.origin};
  final shell = <Override>[
    ...hostShellCaptureOverrides(uid).cast<Override>(),
    uidProvider.overrideWith((ref) => Stream.value(uid)),
    watchEventParticipationsForUserProvider(
      uid,
    ).overrideWith((ref) => const Stream.empty()),
  ];
  return [
    ...own,
    for (final override in shell)
      if (!origins.contains(override.origin)) override,
  ];
}

/// The guest app's tab shell with [child] on the [activeIndex] tab.
class _GuestRoutedShell extends StatefulWidget {
  const _GuestRoutedShell({required this.activeIndex, required this.child});

  final int activeIndex;
  final Widget child;

  @override
  State<_GuestRoutedShell> createState() => _GuestRoutedShellState();
}

class _GuestRoutedShellState extends State<_GuestRoutedShell> {
  static final _paths = [
    Routes.dashboardScreen.path,
    Routes.exploreScreen.path,
    Routes.matchesListScreen.path,
    Routes.profileScreen.path,
  ];

  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    AppConfig.configureEntrypointRole(AppRole.consumer);
    _router = GoRouter(
      initialLocation: _paths[widget.activeIndex],
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              ConsumerTabLayout(navigationShell: navigationShell),
          branches: [
            for (final (index, path) in _paths.indexed)
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: path,
                    builder: (context, state) => index == widget.activeIndex
                        ? widget.child
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    debugShowCheckedModeBanner: false,
    theme: Theme.of(context),
    routerConfig: _router,
    builder: MaterialSdkBridge.builder(),
  );
}
