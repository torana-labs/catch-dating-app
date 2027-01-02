import 'package:catch_events/domain/event_runtime_claim_request.dart';
import 'package:catch_host_app/door/door_body.dart';
import 'package:catch_host_app/events/roster/host_runtime_claim_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/door/door_fixtures.dart';

void main() {
  testWidgets('a web guest asking to be matched shows above the guests', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime(2026, 11, 20, 19);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          theme: CatchThemeMode.night,
          child: CatchScreen.fixed(
            body: DoorBody(
              state: doorBoardState(),
              onFilter: (_) {},
              onSearch: (_) {},
              onGuestAction: (_) {},
              onScan: () {},
              onRetrySync: () {},
              onDiscardRefused: () {},
              claims: HostRuntimeClaimSection(
                claims: [
                  EventRuntimeClaimRequest(
                    id: 'claim-1',
                    eventId: 'event-1',
                    organizerId: 'club-1',
                    uid: 'web-guest-1',
                    displayName: 'Rhea K',
                    phoneLastFour: '4321',
                    status: EventRuntimeClaimStatus.pending,
                    createdAt: now,
                    updatedAt: now,
                  ),
                ],
                attendees: const [],
                pendingUids: const {},
                onApprove: (_, _) {},
                onReject: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Rhea K'), findsOneWidget);
    // Under the search, above the guests still to come.
    final claim = tester.getTopLeft(find.text('Rhea K')).dy;
    expect(
      claim,
      greaterThan(
        tester.getTopLeft(find.byKey(const ValueKey('door-search'))).dy,
      ),
    );
    expect(claim, lessThan(tester.getTopLeft(find.text('Dev Patel')).dy));
  });

  Future<List<String>> answers(
    WidgetTester tester, {
    required List<String> candidates,
    String? pendingUid,
    required Future<void> Function() act,
  }) async {
    final now = DateTime(2026, 11, 20, 19);
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: CatchRoot(
          child: Scaffold(
            body: HostRuntimeClaimSection(
              claims: [
                EventRuntimeClaimRequest(
                  id: 'claim-1',
                  eventId: 'event-1',
                  organizerId: 'club-1',
                  uid: 'web-guest-1',
                  displayName: 'Rhea K',
                  phoneLastFour: '4321',
                  candidateAttendeeIds: candidates,
                  status: EventRuntimeClaimStatus.pending,
                  createdAt: now,
                  updatedAt: now,
                ),
              ],
              attendees: const [],
              pendingUids: {?pendingUid},
              onApprove: (_, id) => calls.add('approve $id'),
              onReject: (_) => calls.add('reject'),
            ),
          ),
        ),
      ),
    );
    await act();
    await pumpFeatureUi(tester);
    return calls;
  }

  testWidgets('one name on the list is approved from the row', (tester) async {
    Future<void> approve() => tester.tap(find.text('Approve'));
    expect(await answers(tester, candidates: ['a'], act: approve), [
      'approve a',
    ]);
    expect(
      await answers(
        tester,
        candidates: ['a'],
        pendingUid: 'web-guest-2',
        act: approve,
      ),
      ['approve a'],
      reason: 'another guest’s answer on its way holds nobody up',
    );
  });

  testWidgets('several names are chosen from, and a guest can be turned down', (
    tester,
  ) async {
    expect(
      await answers(
        tester,
        candidates: ['a', 'b'],
        act: () async {
          await tester.tap(find.text('Answer'));
          await pumpFeatureUi(tester);
          // Nothing is chosen yet.
          await tester.tap(find.text('Approve'));
          await pumpFeatureUi(tester);
          await tester.tap(find.text('b'));
          await pumpFeatureUi(tester);
          await tester.tap(find.text('Approve'));
        },
      ),
      ['approve b'],
    );
    expect(
      await answers(
        tester,
        candidates: const [],
        act: () async {
          await tester.tap(find.text('Rhea K'));
          await pumpFeatureUi(tester);
          expect(find.text('Approve'), findsNothing);
          await tester.tap(find.text('Reject'));
        },
      ),
      ['reject'],
    );
  });
}
