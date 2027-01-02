import 'dart:async';

import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_test_support/events_test_helpers.dart';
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

  testWidgets('asking for someone else while one is sent replaces them', (
    tester,
  ) async {
    final sent = <String>[];
    final first = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          child: Scaffold(
            body: WingmanRequestSection(
              candidates: [
                buildPublicProfile(uid: 'asha', name: 'Asha'),
                buildPublicProfile(uid: 'ravi', name: 'Ravi'),
              ],
              actionState: const WingmanRequestActionState(),
              onSaveRequest: (target, _) {
                sent.add(target.uid);
                return target.uid == 'asha' ? first.future : Future.value();
              },
              onWithdrawRequest: () async {},
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    Finder ask(String name) => find.descendant(
      of: find.widgetWithText(CatchPersonRow, name),
      matching: find.text('Ask'),
    );
    await tester.tap(ask('Asha'));
    await tester.pump();
    await tester.tap(ask('Ravi'));
    await tester.pump();
    expect(sent, ['asha']);

    first.complete();
    await pumpFeatureUi(tester);
    expect(sent, ['asha', 'ravi']);
  });

  testWidgets('a cancel that failed stands at who was asked', (tester) async {
    Future<void> pump(Object? error) => tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          child: Scaffold(
            body: WingmanRequestSection(
              candidates: [
                buildPublicProfile(uid: 'asha', name: 'Asha'),
                buildPublicProfile(uid: 'ravi', name: 'Ravi'),
              ],
              actionState: WingmanRequestActionState(error: error),
              onSaveRequest: (_, _) async {},
              onWithdrawRequest: () async => throw StateError('refused'),
            ),
          ),
        ),
      ),
    );
    await pump(null);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(CatchPersonRow, 'Asha'),
        matching: find.text('Ask'),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Cancel'));
    await pumpFeatureUi(tester);
    await pump(StateError('refused'));
    await pumpFeatureUi(tester);
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.companionRequestCancelFailed), findsOneWidget);
    expect(find.text(l10n.companionRequestFailed), findsNothing);
  });
}
