import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/organizer/settings_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_profile_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/analytics/host_analytics_choice.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Sharing how the app is used is the host's choice: off by default, explained
// before it starts, and switched off at once.

final _switch = find.byKey(const ValueKey<String>('settings-share-usage'));

/// What the device keeps, and whether it can save.
class _Device {
  String? stored;
  bool canSave = true;
}

Future<AppAnalytics> _pump(WidgetTester tester, _Device device) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final analytics = AppAnalytics(
    reporter: const NoOpAnalyticsReporter(),
    shouldCollect: false,
    hostRole: true,
    hostChoiceStore: HostAnalyticsChoiceStore(
      read: () async => device.stored,
      write: (value) async {
        if (device.canSave) device.stored = value;
        return device.canSave;
      },
    ),
  );
  await analytics.initialize();
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const OrganizerSettingsScreen()),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appAnalyticsProvider.overrideWithValue(analytics),
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        hostOperableOrganizersProvider(
          'host-1',
        ).overrideWithValue(const AsyncData(<Organizer>[])),
        watchUserProfileProvider.overrideWith((ref) => Stream.value(null)),
        watchHostProfileProvider(
          'host-1',
        ).overrideWith((ref) => Stream.value(null)),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (_, child) => CatchNoticeOverlay(child: child!),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return analytics;
}

bool _isOn(WidgetTester tester) =>
    tester.widget<CatchSettingRow>(_switch).value!;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('usage sharing is off until the host agrees to what is shared', (
    tester,
  ) async {
    final device = _Device();
    final analytics = await _pump(tester, device);
    expect(_isOn(tester), isFalse);

    await _tap(tester, _switch);
    expect(
      find.textContaining('Names, contact details, guest data'),
      findsOneWidget,
    );
    expect(device.stored, isNull);
    await _tap(tester, find.text('Keep analytics off'));
    expect(device.stored, isNull);
    expect(_isOn(tester), isFalse);

    await _tap(tester, _switch);
    await _tap(tester, find.text('Allow analytics'));
    expect(analytics.hostAnalyticsChoiceGranted, isTrue);
    expect(_isOn(tester), isTrue);
  });

  testWidgets('turning usage sharing off asks nothing and saves at once', (
    tester,
  ) async {
    final device = _Device();
    final analytics = await _pump(tester, device);
    await _tap(tester, _switch);
    await _tap(tester, find.text('Allow analytics'));

    await _tap(tester, _switch);
    expect(find.text('Keep analytics off'), findsNothing);
    expect(analytics.hostAnalyticsChoiceGranted, isFalse);
    expect(device.stored, contains('"analytics":false'));
    expect(_isOn(tester), isFalse);
  });

  testWidgets('a choice the device cannot save leaves sharing off', (
    tester,
  ) async {
    final device = _Device()..canSave = false;
    final analytics = await _pump(tester, device);
    await _tap(tester, _switch);
    await _tap(tester, find.text('Allow analytics'));
    expect(analytics.hostAnalyticsChoiceGranted, isFalse);
    expect(_isOn(tester), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
