import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/events/rehearsal_late_join_message_section.dart';
import 'package:catch_host_app/events/rehearsal_late_join_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_assistance_fixtures.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_movement_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/rehearsal_late_join_fixtures.dart';

void main() {
  Future<_Repository> pump(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 3200);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final repository = _Repository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          eventRehearsalRepositoryProvider.overrideWith((ref) => repository),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const CatchRoot(
            child: Scaffold(
              body: HostRehearsalLateJoinSheet(
                sessionId: 'session-1',
                actorId: 'actor-01',
              ),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    return repository;
  }

  HostRehearsalLateJoinReportsSection reports(WidgetTester tester) =>
      tester.widget(find.byType(HostRehearsalLateJoinReportsSection));

  testWidgets('a practice send names the message and shows its attempt', (
    tester,
  ) async {
    final repository = await pump(tester);
    expect(reports(tester).attempts, hasLength(1));

    final send = find.byKey(const ValueKey('host-rehearsal-late-join-send'));
    await tester.ensureVisible(send);
    await tester.tap(send);
    await _settle(tester);

    final command =
        repository.changes.single.command as RehearsalDispatchMessage;
    expect(command.messageId, practiceMessageId);
    expect(command.outcome.toJson(), {'kind': 'delivered'});
    expect(reports(tester).attempts, hasLength(2));
    expect(
      find.byKey(const ValueKey('host-rehearsal-late-join-held')),
      findsNothing,
    );
  });

  testWidgets('a send the rules hold back says nothing was sent', (
    tester,
  ) async {
    final repository = await pump(tester)
      ..holds = true;
    final send = find.byKey(const ValueKey('host-rehearsal-late-join-send'));
    await tester.ensureVisible(send);
    await tester.tap(send);
    await _settle(tester);
    expect(repository.changes, hasLength(1));
    expect(
      find.byKey(const ValueKey('host-rehearsal-late-join-held')),
      findsOneWidget,
    );
  });

  testWidgets('a command pressed while another is on its way goes after it', (
    tester,
  ) async {
    final repository = await pump(tester)
      ..gate = Completer<void>();
    final send = find.byKey(const ValueKey('host-rehearsal-late-join-send'));
    await tester.ensureVisible(send);
    await tester.tap(send);
    await _settle(tester);
    reports(tester).onReport!(
      'attempt-1',
      const RehearsalDeliveryFailed(RehearsalDeliveryFailure.technical),
    );
    await _settle(tester);
    expect(repository.changes, hasLength(1));
    repository.gate!.complete();
    await _settle(tester);
    expect(
      [for (final change in repository.changes) change.command.runtimeType],
      [RehearsalDispatchMessage, RehearsalRecordReceipt],
    );
  });

  testWidgets('a later report names its own attempt', (tester) async {
    final repository = await pump(tester);
    reports(tester).onReport!(
      'attempt-1',
      const RehearsalDeliveryFailed(RehearsalDeliveryFailure.technical),
    );
    await _settle(tester);
    final command = repository.changes.single.command as RehearsalRecordReceipt;
    expect(command.attemptId, 'attempt-1');
    expect(command.messageId, practiceMessageId);
    expect(command.outcome.toJson(), {
      'kind': 'failed',
      'classification': 'technical',
    });
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 50));
  }
}

/// A rehearsal whose first guest has directions and one accepted attempt;
/// a send adds a second attempt unless the delivery rules hold it.
class _Repository extends Fake implements EventRehearsalRepository {
  final changes = <RehearsalAssistanceChange>[];
  bool holds = false;

  /// Holds a command until the test lets it go.
  Completer<void>? gate;

  EventRehearsalBootstrap _snapshot() {
    final raw = lateJoinBootstrap('departed');
    final guest = practiceActor(withAssistance: true);
    final actor = (raw['actors']! as List).first as Map;
    for (final key in [
      'assistance',
      'assistanceMessage',
      'assistanceDelivery',
    ]) {
      actor[key] = guest[key];
    }
    final sent =
        changes.isNotEmpty &&
        changes.last.command is RehearsalDispatchMessage &&
        !holds;
    if (sent) {
      ((actor['assistanceDelivery']! as Map)['attempts']! as List).add({
        'attemptId': 'attempt-2',
        'routeId': 'catchEventSms',
        'status': 'delivered',
      });
    }
    if (changes.isNotEmpty) {
      final session = raw['session']! as Map<String, Object?>;
      final before = changes.last.session;
      session['runtimeRevision'] = before.runtimeRevision + 1;
      session['actionCount'] = before.actionCount + 1;
      for (final review in ['settingsReview', 'movementReview']) {
        (raw[review]! as Map)['runtimeRevision'] = session['runtimeRevision'];
      }
      raw['actions'] = [practiceReceipt(changes.last)];
    }
    return EventRehearsalBootstrap.fromCallableData(raw);
  }

  @override
  Future<EventRehearsalBootstrap> fetch(String sessionId) async => _snapshot();

  @override
  Future<RehearsalMovementReview> fetchMovement({
    required EventRehearsalBootstrap snapshot,
    required RehearsalMovementSelection selection,
    required String actorUid,
  }) async => RehearsalMovementReview.fromJson(
    {
      ...movementSample('departed')['review']! as Map<String, Object?>,
      'runtimeRevision': snapshot.session.runtimeRevision,
    },
    session: snapshot.session,
    actors: snapshot.actors,
    selection: selection,
    expectedActorUid: actorUid,
  );

  @override
  Future<EventRehearsalBootstrap> applyAssistance(
    RehearsalAssistanceChange change,
  ) async {
    changes.add(change);
    await gate?.future;
    final result = _snapshot();
    change.requireResult(result);
    return result;
  }
}
