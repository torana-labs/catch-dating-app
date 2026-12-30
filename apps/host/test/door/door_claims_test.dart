import 'package:catch_events/domain/event_runtime_claim_request.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../ui_captures/shared/door_capture.dart';

void main() {
  testWidgets('a failed read of who is waiting says so and can be retried', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var reads = 0;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...doorCaptureOverrides(
            claims: () {
              reads++;
              return reads == 1
                  ? Stream<List<EventRuntimeClaimRequest>>.error(
                      StateError('offline'),
                    )
                  : Stream.value(const []);
            },
          ).cast(),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: doorCapture(),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    final failed = find.byKey(const ValueKey<String>('door-claims-error'));
    expect(failed, findsOneWidget);
    expect(find.text('We couldn’t load who is waiting'), findsOneWidget);

    await tester.tap(
      find.descendant(of: failed, matching: find.text('Try again')),
    );
    await pumpFeatureUi(tester);
    expect(reads, 2);
    expect(failed, findsNothing);
  });
}
