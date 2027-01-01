import 'dart:async';
import 'dart:convert';

import 'package:catch_account/data/force_update_provider.dart';
import 'package:catch_host_app/organizer/help_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

void _useProdLegalUrlDefines() {
  final defines =
      jsonDecode(repoFile('tool/env/dart_defines/prod.json').readAsStringSync())
          as Map<String, dynamic>;
  AppConfig.overrideLegalUrlDefinesForTesting(defines.cast<String, String>());
  addTearDown(AppConfig.resetLegalUrlDefinesOverrideForTesting);
}

Future<void> _pump(
  WidgetTester tester, {
  ExternalUrlLauncher? launcher,
  bool version = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appPackageInfoProvider.overrideWith(
          (ref) => version
              ? Future.value((version: '4.0.1', buildNumber: '401'))
              : Future.error(StateError('no package info in tests')),
        ),
        if (launcher != null)
          externalUrlLauncherProvider.overrideWithValue(launcher),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const OrganizerHelpScreen(),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

void main() {
  for (final (label, expected) in [
    ('Privacy', '${Brand.webOrigin}/privacy/'),
    ('Terms', '${Brand.webOrigin}/terms/'),
    ('Guides', '${Brand.webOrigin}/help/'),
  ]) {
    testWidgets('$label opens outside the app', (tester) async {
      _useProdLegalUrlDefines();
      Uri? launched;
      LaunchMode? launchMode;
      await _pump(
        tester,
        launcher: (uri, {mode = LaunchMode.platformDefault}) async {
          launched = uri;
          launchMode = mode;
          return true;
        },
      );
      await tester.tap(find.text(label));
      await pumpFeatureUi(tester);
      expect(launched, Uri.parse(expected));
      expect(launchMode, LaunchMode.externalApplication);
    });
  }

  testWidgets('the version shows once it is known', (tester) async {
    _useProdLegalUrlDefines();
    await _pump(tester);
    expect(find.textContaining('Version'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await _pump(tester, version: true);
    expect(find.text('Version 4.0.1'), findsOneWidget);
  });

  testWidgets('links that are not set up are hidden, and an empty screen '
      'says so', (tester) async {
    AppConfig.overrideLegalUrlDefinesForTesting(const {});
    addTearDown(AppConfig.resetLegalUrlDefinesOverrideForTesting);
    await _pump(tester);
    expect(find.text('Privacy'), findsNothing);
    expect(find.text('Terms'), findsNothing);
    expect(find.text('Guides'), findsNothing);
    expect(find.text('Nothing to read here yet'), findsOneWidget);
  });

  testWidgets('one link opens at a time, and one that will not open says so', (
    tester,
  ) async {
    _useProdLegalUrlDefines();
    final launch = Completer<bool>();
    var launches = 0;
    await _pump(
      tester,
      launcher: (uri, {mode = LaunchMode.platformDefault}) {
        launches++;
        return launch.future;
      },
    );
    await tester.tap(find.text('Terms'));
    await tester.pump();
    await tester.tap(find.text('Privacy'));
    await tester.pump();
    expect(launches, 1);

    launch.complete(false);
    await pumpFeatureUi(tester);
    final failure = find.text('That link didn’t open. Try again.');
    expect(failure, findsOneWidget);
    expect(
      tester.getTopLeft(failure).dy,
      allOf(
        greaterThan(tester.getTopLeft(find.text('Guides')).dy),
        lessThan(tester.getTopLeft(find.text('Terms')).dy),
      ),
      reason: 'over the row that was tapped',
    );
  });
}
