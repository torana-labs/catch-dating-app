import 'package:catch_host_app/live/live_step_dock.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/live/formats_captures.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget board) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: hostFormatsCaptureOverrides(),
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: board,
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  testWidgets('a crawl moves its guests’ phones to the next step', (
    tester,
  ) async {
    await pump(tester, hostFormatsCrawlCapture());
    expect(
      find.descendant(
        of: find.byType(HostLiveStepDock),
        matching: find.textContaining('Next: '),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a run on its last step checks who is back before it finishes', (
    tester,
  ) async {
    await pump(tester, hostFormatsRunCapture());
    await tester.tap(find.text('Finish the event'));
    await pumpFeatureUi(tester);
    expect(find.text('Is everyone back?'), findsOneWidget);
  });
}
