import 'dart:convert';

import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_consumer_app/settings/settings_keys.dart';
import 'package:catch_consumer_app/settings/settings_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Configures AppConfig with the release define file the consumer app ships
/// with.
void _useProdLegalUrlDefines() {
  final defines =
      jsonDecode(repoFile('tool/env/dart_defines/prod.json').readAsStringSync())
          as Map<String, dynamic>;
  AppConfig.overrideLegalUrlDefinesForTesting(defines.cast<String, String>());
  addTearDown(AppConfig.resetLegalUrlDefinesOverrideForTesting);
}

Future<void> _pumpSettings(
  WidgetTester tester, {
  required ExternalUrlLauncher launcher,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(390, 1400);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appPackageInfoProvider.overrideWith(
          (ref) async => (version: '1.0.1', buildNumber: '3'),
        ),
        watchUserProfileProvider.overrideWith(
          (ref) => Stream.value(buildUser()),
        ),
        watchBlockedUsersProvider.overrideWith(
          (ref) => Stream.value(const <BlockedUser>[]),
        ),
        externalUrlLauncherProvider.overrideWithValue(launcher),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: catchNoticeOverlayBuilder,
        home: const SettingsScreen(),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

void main() {
  for (final (rowKey, expected) in [
    (SettingsKeys.privacyPolicyRow, '${Brand.webOrigin}/privacy/'),
    (SettingsKeys.helpSupportRow, '${Brand.webOrigin}/help/'),
    (SettingsKeys.termsRow, '${Brand.webOrigin}/terms/'),
  ]) {
    testWidgets('consumer Settings opens $expected externally', (tester) async {
      _useProdLegalUrlDefines();
      Uri? launchedUri;
      LaunchMode? launchMode;
      await _pumpSettings(
        tester,
        launcher: (uri, {mode = LaunchMode.platformDefault}) async {
          launchedUri = uri;
          launchMode = mode;
          return true;
        },
      );

      for (final key in [
        SettingsKeys.privacyPolicyRow,
        SettingsKeys.helpSupportRow,
        SettingsKeys.termsRow,
      ]) {
        expect(find.byKey(key), findsOneWidget);
      }
      await tester.scrollUntilVisible(find.byKey(rowKey), 300);
      await tester.pump();
      await tester.tap(find.byKey(rowKey));
      await pumpFeatureUi(tester);

      expect(launchedUri, Uri.parse(expected));
      expect(launchMode, LaunchMode.externalApplication);
    });
  }

  testWidgets('consumer Settings hides unconfigured legal rows', (
    tester,
  ) async {
    AppConfig.overrideLegalUrlDefinesForTesting(const {});
    addTearDown(AppConfig.resetLegalUrlDefinesOverrideForTesting);
    await _pumpSettings(
      tester,
      launcher: (uri, {mode = LaunchMode.platformDefault}) async => true,
    );

    expect(find.byKey(SettingsKeys.privacyPolicyRow), findsNothing);
    expect(find.byKey(SettingsKeys.helpSupportRow), findsNothing);
    expect(find.byKey(SettingsKeys.termsRow), findsNothing);
    expect(find.text('Help'), findsNothing);
    expect(find.byKey(SettingsKeys.deleteAccountRow), findsOneWidget);
  });

  testWidgets('consumer legal link launch failure is visible', (tester) async {
    _useProdLegalUrlDefines();
    await _pumpSettings(
      tester,
      launcher: (uri, {mode = LaunchMode.platformDefault}) async => false,
    );
    await tester.scrollUntilVisible(
      find.byKey(SettingsKeys.privacyPolicyRow),
      300,
    );
    await tester.pump();
    await tester.tap(find.byKey(SettingsKeys.privacyPolicyRow));
    await pumpFeatureUi(tester);

    expect(
      tester
          .widget<CatchLinkRow>(find.byKey(SettingsKeys.privacyPolicyRow))
          .onTap,
      isNotNull,
    );
    expect(
      find.text('Could not open that link. Please try again.'),
      findsOneWidget,
    );
  });
}
