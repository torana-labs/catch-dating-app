import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('says nobody has checked in only once that is known', (
    tester,
  ) async {
    Future<void> pump({required bool loading, bool others = false}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: CatchRoot(
            child: Scaffold(
              body: WingmanRequestSection(
                candidates: const <PublicProfile>[],
                loading: loading,
                othersHere: others,
                actionState: const WingmanRequestActionState(),
                onSaveRequest: (_, _) async {},
                onWithdrawRequest: () async {},
              ),
            ),
          ),
        ),
      );
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
    }

    await pump(loading: true);
    expect(find.text('Nobody else has checked in yet.'), findsNothing);
    expect(find.byType(CatchPersonRow), findsOneWidget);

    await pump(loading: false, others: true);
    expect(find.text('Nobody else has checked in yet.'), findsNothing);
    expect(
      find.text('Nobody who’s here matches who you’d like to meet.'),
      findsOneWidget,
    );

    await pump(loading: false);
    expect(find.text('Nobody else has checked in yet.'), findsOneWidget);
    expect(find.byType(CatchPersonRow), findsNothing);
  });
}
