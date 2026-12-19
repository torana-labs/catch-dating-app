import 'package:catch_consumer_app/routing/shell/consumer_tab_layout.dart';
import 'package:catch_dating_app/pages/frame/routing/shell/app_shell_keys.dart';
import 'package:catch_dating_app/pages/frame/routing/shell/shell_chrome.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('connectivityResultsAreOffline', () {
    test('treats empty and none-only results as offline', () {
      expect(connectivityResultsAreOffline(const []), isTrue);
      expect(
        connectivityResultsAreOffline(const [ConnectivityResult.none]),
        isTrue,
      );
    });

    test('treats any real transport as online', () {
      expect(
        connectivityResultsAreOffline(const [
          ConnectivityResult.none,
          ConnectivityResult.wifi,
        ]),
        isFalse,
      );
    });
  });

  testWidgets('chat navigation badge stays inside its icon box', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Center(
          child: SizedBox(
            width: CatchLayout.appShellNavigationBadgeWidth,
            height: CatchLayout.appShellNavigationBadgeHeight,
            child: CatchCountBadge(
              count: 3,
              offset: const Offset(-1, 2),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Icon(CatchIcons.chat),
              ),
            ),
          ),
        ),
      ),
    );

    final badgeBox = find.byWidgetPredicate(
      (widget) =>
          widget is SizedBox &&
          widget.width == CatchLayout.appShellNavigationBadgeWidth &&
          widget.height == CatchLayout.appShellNavigationBadgeHeight,
    );
    final boxRect = tester.getRect(badgeBox);
    final labelRect = tester.getRect(find.text('3'));

    expect(labelRect.top, greaterThanOrEqualTo(boxRect.top));
    expect(labelRect.right, lessThanOrEqualTo(boxRect.right));
  });

  testWidgets('iOS navigation bar uses floating adaptive chrome', (
    tester,
  ) async {
    final previousPlatformOverride = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    try {
      int? tappedIndex;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light.copyWith(platform: TargetPlatform.iOS),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(bottom: 34),
              viewPadding: EdgeInsets.only(bottom: 34),
              textScaler: TextScaler.linear(1.6),
            ),
            child: Scaffold(
              body: const SizedBox.expand(),
              bottomNavigationBar: _ConsumerTabBar(
                active: 0,
                unreadCount: 3,
                items: consumerAppShellNavigationItems(),
                onChanged: (index) => tappedIndex = index,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(CatchTabBar<int>), findsOneWidget);
      expect(
        find.byKey(const ValueKey('catch_tab_bar.floating_chrome')),
        findsOneWidget,
      );
      final floatingChrome = tester.widget<ClipRRect>(
        find.byKey(const ValueKey('catch_tab_bar.floating_chrome')),
      );
      expect(
        floatingChrome.borderRadius,
        BorderRadius.circular(CatchRadius.pill),
      );
      expect(find.byType(CupertinoTabBar), findsNothing);
      // Every destination is labelled under its icon.
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Explore'), findsOneWidget);
      expect(find.bySemanticsLabel('Home'), findsOneWidget);
      expect(find.bySemanticsLabel('Explore'), findsOneWidget);
      expect(find.bySemanticsLabel('Catches'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Chats')), findsOneWidget);
      expect(find.bySemanticsLabel('You'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Explore'));
      expect(tappedIndex, 1);
    } finally {
      debugDefaultTargetPlatformOverride = previousPlatformOverride;
    }
  });

  testWidgets('large-text navigation keeps its labels inside floating chrome', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light.copyWith(platform: TargetPlatform.iOS),
        home: const MediaQuery(
          data: MediaQueryData(
            size: Size(393, 852),
            padding: EdgeInsets.only(bottom: 34),
            viewPadding: EdgeInsets.only(bottom: 34),
            textScaler: TextScaler.linear(1.6),
          ),
          child: Scaffold(
            body: SizedBox.expand(),
            bottomNavigationBar: CatchTabBar<int>(
              active: 1,
              items: [
                CatchTabBarItem(
                  id: 0,
                  icon: Icons.confirmation_num,
                  label: 'Events',
                ),
                CatchTabBarItem(id: 1, icon: Icons.people, label: 'Customers'),
                CatchTabBarItem(
                  id: 2,
                  icon: Icons.chat_bubble,
                  label: 'Messaging',
                ),
                CatchTabBarItem(id: 3, icon: Icons.person, label: 'Organizer'),
              ],
            ),
          ),
        ),
      ),
    );

    for (final label in const [
      'Events',
      'Customers',
      'Messaging',
      'Organizer',
    ]) {
      expect(find.text(label), findsOneWidget);
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }

    final indicatorRect = tester.getRect(
      find.byKey(const ValueKey('catch_tab_bar.indicator')),
    );
    final chromeRect = tester.getRect(
      find.byKey(const ValueKey('catch_tab_bar.floating_chrome')),
    );
    expect(indicatorRect.left, greaterThanOrEqualTo(chromeRect.left));
    expect(indicatorRect.right, lessThanOrEqualTo(chromeRect.right));
  });

  testWidgets('iOS floating navigation keeps selected end tab close to edge', (
    tester,
  ) async {
    final previousPlatformOverride = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light.copyWith(platform: TargetPlatform.iOS),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(bottom: 34),
              viewPadding: EdgeInsets.only(bottom: 34),
            ),
            child: Scaffold(
              body: const SizedBox.expand(),
              bottomNavigationBar: _ConsumerTabBar(
                active: 3,
                unreadCount: 0,
                items: consumerAppShellNavigationItems(),
                onChanged: _noopTabSelection,
              ),
            ),
          ),
        ),
      );

      final chromeRect = tester.getRect(
        find.byKey(const ValueKey('catch_tab_bar.floating_chrome')),
      );
      final selectedRect = tester.getRect(find.bySemanticsLabel('You'));

      expect(
        chromeRect.right - selectedRect.right,
        closeTo(CatchLayout.tabBarFloatingContentHorizontalPadding, 0.5),
      );
    } finally {
      debugDefaultTargetPlatformOverride = previousPlatformOverride;
    }
  });

  testWidgets('navigation bar accepts host destination sets', (tester) async {
    int? tappedIndex;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: _ConsumerTabBar(
            active: 1,
            unreadCount: 4,
            items: [
              AppShellNavigationItem(
                destination: AppShellNavigationDestination.hostEvents,
                materialIcon: CatchIcons.ticket,
                materialSelectedIcon: CatchIcons.ticket,
                cupertinoIcon: CatchIcons.ticket,
                cupertinoSelectedIcon: CatchIcons.ticket,
              ),
              AppShellNavigationItem(
                destination: AppShellNavigationDestination.hostInbox,
                materialIcon: CatchIcons.chat,
                materialSelectedIcon: CatchIcons.chat,
                cupertinoIcon: CupertinoIcons.chat_bubble_2,
                cupertinoSelectedIcon: CupertinoIcons.chat_bubble_2_fill,
                showsUnreadBadge: true,
              ),
              AppShellNavigationItem(
                destination: AppShellNavigationDestination.hostOrganizer,
                materialIcon: CatchIcons.organizer,
                materialSelectedIcon: CatchIcons.organizer,
                cupertinoIcon: CatchIcons.organizer,
                cupertinoSelectedIcon: CatchIcons.organizer,
              ),
            ],
            onChanged: (index) => tappedIndex = index,
          ),
        ),
      ),
    );

    expect(find.byType(CatchTabBar<int>), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('HOME'), findsNothing);
    expect(find.text('Today'), findsNothing);
    expect(find.text('Events'), findsOneWidget);
    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('Organizer'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Organizer'));
    expect(tappedIndex, 2);
  });

  testWidgets('navigation bar selection fires haptic feedback', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: _ConsumerTabBar(
            active: 0,
            unreadCount: 0,
            items: consumerAppShellNavigationItems(),
            onChanged: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Explore'));

    expect(
      calls,
      contains(
        isA<MethodCall>()
            .having((call) => call.method, 'method', 'HapticFeedback.vibrate')
            .having(
              (call) => call.arguments,
              'arguments',
              'HapticFeedbackType.selectionClick',
            ),
      ),
    );
  });

  test('app notice controller dedupes notices by key', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final controller = container.read(catchNoticeControllerProvider.notifier);
    controller.show(
      const CatchNoticeData(
        id: 'match.first',
        title: 'First match',
        dedupeKey: 'match',
      ),
    );
    controller.show(
      const CatchNoticeData(
        id: 'match.second',
        title: 'Second match',
        dedupeKey: 'match',
      ),
    );

    final notices = container.read(catchNoticeControllerProvider).notices;
    expect(notices, hasLength(1));
    expect(notices.single.title, 'Second match');
  });

  testWidgets('queued app notices render below the safe area', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              padding: EdgeInsets.only(top: 59),
            ),
            child: Builder(
              builder: (context) => const Scaffold(
                body: CatchNoticeOverlay(child: SizedBox.expand()),
              ),
            ),
          ),
        ),
      ),
    );

    ProviderScope.containerOf(tester.element(find.byType(CatchNoticeOverlay)))
        .read(catchNoticeControllerProvider.notifier)
        .show(const CatchNoticeData(id: 'message', title: 'New message'));
    await pumpFeatureUi(tester);

    final notice = find.byKey(const ValueKey('app_notice.message'));
    expect(notice, findsOneWidget);
    expect(tester.getTopLeft(notice).dy, greaterThanOrEqualTo(59 + 12));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('ephemeral app notices dismiss after their duration', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: CatchNoticeOverlay(child: SizedBox.expand()),
          ),
        ),
      ),
    );

    final context = tester.element(find.byType(CatchNoticeOverlay));
    ProviderScope.containerOf(context)
        .read(catchNoticeControllerProvider.notifier)
        .show(
          const CatchNoticeData(
            id: 'match.created',
            title: 'New connection',
            message: 'You matched with Ananya.',
            tone: CatchNoticeTone.event,
            duration: Duration(milliseconds: 20),
          ),
        );

    await tester.pump();
    expect(find.text('New connection'), findsOneWidget);

    final autoDismissDelay = const Duration(milliseconds: 25);
    await tester.pump(autoDismissDelay);
    await tester.pump();
    expect(find.text('New connection'), findsNothing);
  });
}

void _noopTabSelection(int _) {}

/// The tab bar the guest shell builds from its destinations.
class _ConsumerTabBar extends StatelessWidget {
  const _ConsumerTabBar({
    required this.active,
    required this.unreadCount,
    required this.items,
    required this.onChanged,
  });

  final int active;
  final int unreadCount;
  final List<AppShellNavigationItem> items;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => CatchTabBar<int>(
    key: AppShellKeys.navigationBar,
    active: active,
    onChanged: onChanged,
    items: consumerAppShellTabBarItems(
      context,
      items: items,
      unreadCount: unreadCount,
    ),
  );
}
