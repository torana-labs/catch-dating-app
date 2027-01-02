import 'package:catch_pages/frame/force_update/update_required_keys.dart';
import 'package:catch_pages/frame/force_update/update_required_screen.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('UpdateRequiredBody renders copy and delegates CTA', (
    tester,
  ) async {
    var taps = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: UpdateRequiredBody(onUpdateNow: () => taps++),
      ),
    );

    expect(find.text('Update required'), findsOneWidget);
    expect(find.textContaining('Update to keep using'), findsOneWidget);
    expect(find.byKey(UpdateRequiredKeys.updateNowButton), findsOneWidget);

    await tester.tap(find.byKey(UpdateRequiredKeys.updateNowButton));
    await tester.pump();

    expect(taps, 1);
  });

  testWidgets('a store that does not open says so over the button', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: UpdateRequiredBody(
          onUpdateNow: () {},
          error: const ExternalActionException('The store did not open.'),
        ),
      ),
    );
    expect(
      tester.getBottomLeft(find.byType(CatchNotice)).dy,
      lessThan(
        tester.getTopLeft(find.byKey(UpdateRequiredKeys.updateNowButton)).dy,
      ),
    );
  });
}
