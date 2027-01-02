
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('notice preserves explicit recovery for permission errors', (
    tester,
  ) async {
    var recovered = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: CatchTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CatchNoticeOverlay(
            child: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showCatchNoticeError(
                    context,
                    const PermissionException('Raw permission diagnostic.'),
                    onRetry: () => recovered++,
                  ),
                  child: const Text('Show failure'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Show failure'));
    await pumpFeatureUi(tester);
    expect(find.text('Raw permission diagnostic.'), findsNothing);
    await tester.tap(find.text('Try again'));
    expect(recovered, 1);
  });
}
