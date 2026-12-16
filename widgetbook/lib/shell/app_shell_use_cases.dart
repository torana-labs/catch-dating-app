import 'package:catch_consumer_app/routing/shell/adaptive_tab_scaffold.dart';
import 'package:catch_consumer_app/routing/shell/app_shell.dart';
import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/connections/data/match_repository.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizers_repository.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/contexts/profiles/data/user_profile_repository.dart';
import 'package:catch_dating_app/routing/shell/host_shell_screen.dart';
import 'package:catch_dating_app/routing/shell/shell_chrome.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;
import 'package:widgetbook_workspace/support/contract_preview.dart';

import '../preview_layout_contracts.dart';
import '../support/widgetbook_frame.dart';

@widgetbook.UseCase(name: 'Guest shell', type: AppShell, path: '[App shell]')
Widget appShellGuestState(BuildContext context) {
  return const _ShellCatalog(
    title: 'AppShell',
    contractId: 'app.shell.consumer',
    child: _DeviceFrame(child: _ShellRouteScope()),
  );
}

@widgetbook.UseCase(
  name: 'Bottom navigation',
  type: AdaptiveTabScaffold,
  path: '[App shell]',
)
Widget adaptiveTabScaffoldState(BuildContext context) {
  return _ShellCatalog(
    title: 'AdaptiveTabScaffold',
    contractId: 'app.shell.adaptive_tab_scaffold',
    child: _DeviceFrame(
      child: AdaptiveTabScaffold(
        activeIndex: 0,
        body: Center(
          child: CatchMetadataText(
            'Explore tab body',
            color: CatchTokens.of(context).ink2,
          ),
        ),
        navigationBar: CatchTabBar<String>(
          items: widgetbookContractTabItems,
          active: 'explore',
          onChanged: widgetbookIgnoreString,
        ),
      ),
    ),
  );
}

@widgetbook.UseCase(
  name: 'Host shell · phone',
  type: HostShellScreen,
  path: '[App shell]',
)
Widget hostAppShellPhoneState(BuildContext context) {
  return const _ShellCatalog(
    title: 'HostShellScreen',
    contractId: 'app.shell.host',
    child: _DeviceFrame(
      width: WidgetbookPreviewLayout.phoneChromeWidth,
      height: WidgetbookPreviewLayout.celebrationViewportHeight,
      child: _ShellRouteScope(host: true),
    ),
  );
}

@widgetbook.UseCase(
  name: 'Host shell · tablet',
  type: HostShellScreen,
  path: '[App shell]',
)
Widget hostAppShellTabletState(BuildContext context) {
  return const _ShellCatalog(
    title: 'HostShellScreen · tablet rail',
    contractId: 'app.shell.host',
    maxWidth: WidgetbookPreviewLayout.tabletChromeWidth,
    child: _DeviceFrame(
      width: WidgetbookPreviewLayout.tabletChromeWidth,
      height: WidgetbookPreviewLayout.tabletChromeHeight,
      child: _ShellRouteScope(host: true),
    ),
  );
}

@widgetbook.UseCase(
  name: 'Host shell · desktop',
  type: HostShellScreen,
  path: '[App shell]',
)
Widget hostAppShellDesktopState(BuildContext context) {
  return const _ShellCatalog(
    title: 'HostShellScreen · desktop sidebar',
    contractId: 'app.shell.host',
    maxWidth: WidgetbookPreviewLayout.desktopChromeWidth,
    child: _DeviceFrame(
      width: WidgetbookPreviewLayout.desktopChromeWidth,
      height: WidgetbookPreviewLayout.desktopChromeHeight,
      child: _ShellRouteScope(host: true),
    ),
  );
}

@widgetbook.UseCase(
  name: 'Guest CTA',
  type: GuestAuthCtaBar,
  path: '[App shell]',
)
Widget guestAuthCtaBarState(BuildContext context) {
  return const _ShellCatalog(
    title: 'GuestAuthCtaBar',
    contractId: 'component.app_shell.guest_auth_cta',
    child: GuestAuthCtaBar(),
  );
}

@widgetbook.UseCase(
  name: 'Navigation bar',
  type: AppShellNavigationBar,
  path: '[App shell]',
)
Widget appShellNavigationBarState(BuildContext context) {
  return _ShellCatalog(
    title: 'AppShellNavigationBar',
    contractId: 'component.app_shell.navigation_bar',
    child: AppShellNavigationBar(
      currentIndex: 2,
      unreadCount: 12,
      items: consumerAppShellNavigationItems(),
      onDestinationSelected: (_) {},
    ),
  );
}

@widgetbook.UseCase(
  name: 'Labelled rail',
  type: AppShellSideNavigation,
  path: '[App shell]',
)
Widget appShellSideNavigationState(BuildContext context) {
  return _ShellCatalog(
    title: 'AppShellSideNavigation',
    contractId: 'component.app_shell.side_navigation',
    child: SizedBox(
      height: WidgetbookPreviewLayout.routeViewportHeight,
      child: AppShellSideNavigation(
        active: 1,
        items: _hostNavigationPreviewItems,
        onChanged: (_) {},
      ),
    ),
  );
}

@widgetbook.UseCase(
  name: 'Selected destination',
  type: CatchNavigationButton,
  path: '[App shell]',
)
Widget appShellNavigationRailButtonState(BuildContext context) {
  return _ShellCatalog(
    title: 'CatchNavigationButton',
    contractId: 'catch.tab_bar.button',
    child: CatchNavigationButton<int>.rail(
      item: _hostNavigationPreviewItems.first,
      selected: true,
      expanded: true,
      onTap: () {},
    ),
  );
}

final _hostNavigationPreviewItems = <CatchTabBarItem<int>>[
  CatchTabBarItem(
    id: 0,
    icon: CatchIcons.ticket,
    activeIcon: CatchIcons.ticket,
    label: 'Events',
  ),
  CatchTabBarItem(
    id: 1,
    icon: CatchIcons.people,
    activeIcon: CatchIcons.people,
    label: 'Customers',
  ),
  CatchTabBarItem(
    id: 2,
    icon: CatchIcons.chat,
    activeIcon: CatchIcons.chat,
    label: 'Inbox',
    badgeCount: 7,
  ),
  CatchTabBarItem(
    id: 3,
    icon: CatchIcons.organizer,
    activeIcon: CatchIcons.organizer,
    label: 'Organizer',
  ),
];

class _ShellRouteScope extends StatefulWidget {
  const _ShellRouteScope({this.host = false});

  final bool host;

  @override
  State<_ShellRouteScope> createState() => _ShellRouteScopeState();
}

class _ShellRouteScopeState extends State<_ShellRouteScope> {
  static const _hostUid = 'widgetbook-host';

  late final GoRouter _router = GoRouter(
    initialLocation: widget.host ? '/host/events' : Routes.exploreScreen.path,
    routes: [
      GoRoute(
        path: Routes.authScreen.path,
        builder: (_, state) => Scaffold(
          body: Center(
            child: Text(
              'Auth ${state.uri.queryParameters['from'] ?? ''}',
              style: CatchTextStyles.bodyM(context),
            ),
          ),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) => widget.host
            ? HostShellScreen(navigationShell: navigationShell)
            : AppShell(navigationShell: navigationShell),
        branches: widget.host
            ? [
                _branch('/host/today', 'Today'),
                _branch('/host/events', 'Events'),
                _branch('/host/audience', 'People', inboxPath: '/host/inbox'),
                _branch('/host/organizer', 'Organizer'),
              ]
            : [
                _branch(Routes.dashboardScreen.path, 'Home'),
                _branch(Routes.exploreScreen.path, 'Explore'),
                _branch(Routes.matchesListScreen.path, 'Chats'),
                _branch(Routes.profileScreen.path, 'Profile'),
              ],
      ),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        uidProvider.overrideWith(
          (ref) => Stream<String?>.value(widget.host ? _hostUid : null),
        ),
        if (widget.host) ...[
          hostOperableOrganizersProvider(_hostUid).overrideWithValue(
            AsyncData([
              Organizer(
                id: 'widgetbook-organizer',
                name: 'Neemwood Run Club',
                location: 'Delhi',
                area: 'Saket',
                description: '',
                createdAt: DateTime(2026),
              ),
            ]),
          ),
          totalUnreadCountProvider(_hostUid).overrideWithValue(7),
          appShellFcmInitializationProvider(
            _hostUid,
            _router,
          ).overrideWith((ref) async {}),
        ],
        watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
        appConnectivityProvider.overrideWith((ref) => Stream.value(const [])),
        appAnalyticsProvider.overrideWithValue(
          AppAnalytics(
            reporter: _NoOpAnalyticsReporter(),
            shouldCollect: false,
          ),
        ),
        errorLoggerProvider.overrideWithValue(
          ErrorLogger(crashReporter: null, shouldReportErrors: false),
        ),
      ],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: _router),
    );
  }
}

StatefulShellBranch _branch(String path, String label, {String? inboxPath}) {
  GoRoute route(String path, String label) => GoRoute(
    path: path,
    builder: (context, _) => Scaffold(
      body: Center(child: Text(label, style: CatchTextStyles.titleL(context))),
    ),
  );
  return StatefulShellBranch(
    routes: [
      route(path, label),
      if (inboxPath != null) route(inboxPath, 'Inbox'),
    ],
  );
}

class _ShellCatalog extends StatelessWidget {
  const _ShellCatalog({
    required this.title,
    required this.contractId,
    required this.child,
    this.maxWidth = 760,
  });

  final String title;
  final String contractId;
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return ColoredBox(
      color: t.bg,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(CatchSpacing.s5),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: CatchTextStyles.headline(context)),
                gapH4,
                Text(
                  contractId,
                  style: CatchTextStyles.supporting(context, color: t.ink3),
                ),
                gapH20,
                WidgetbookFrame(
                  padding: CatchSurfacePadding.none,
                  child: child,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeviceFrame extends StatelessWidget {
  const _DeviceFrame({
    this.width = WidgetbookPreviewLayout.phoneChromeWidth,
    this.height = WidgetbookPreviewLayout.celebrationViewportHeight,
    required this.child,
  });

  final double width;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The shell sizes its navigation from the window; the frame is the
    // window here.
    return ClipRRect(
      borderRadius: BorderRadius.circular(CatchRadius.lg),
      child: SizedBox(
        width: width,
        height: height,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(size: Size(width, height)),
          child: child,
        ),
      ),
    );
  }
}

final class _NoOpAnalyticsReporter implements AnalyticsReporter {
  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {}

  @override
  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
  }) async {}

  @override
  Future<void> setCollectionEnabled(bool enabled) async {}

  @override
  Future<void> setUserId(String? userId) async {}
}
