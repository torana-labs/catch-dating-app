import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_steps_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_operation_change.dart';
import 'package:catch_live/domain/event_rehearsal_operations.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_steps_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final rehearsal = practiceStepsRehearsal();

  Future<_Repository> pump(WidgetTester tester) async {
    // A phone, where a field opens its list as a sheet.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _Repository(rehearsal);
    // A phone, where a choice opens its list in a sheet.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          eventRehearsalRepositoryProvider.overrideWith((ref) => repository),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CatchRoot(
            child: CatchScreen(
              body: CatchPageBody(
                child: EventRehearsalStepsSection(rehearsal: rehearsal),
              ),
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    return repository;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final target = find.byKey(ValueKey<String>(key));
    await tester.ensureVisible(target);
    await tester.tap(target);
    await pumpFeatureUi(tester);
  }

  testWidgets('each step sends the rehearsal its own command', (tester) async {
    final repository = await pump(tester);

    await tap(tester, 'rehearsal-list-confirm');
    expect(repository.changes.removeLast(), isA<RehearsalRosterChange>());

    await tap(tester, 'rehearsal-ask-actor-01');
    final asked = repository.changes.removeLast();
    expect((asked as RehearsalRequiredDataChange).fields, {
      RehearsalRuntimeField.dietaryAndSeatingNotes,
    });

    await tap(tester, 'rehearsal-move-actor-01');
    await tap(tester, 'rehearsal-to');
    await tester.tap(find.byKey(const ValueKey<Object?>('table-2')));
    await pumpFeatureUi(tester);
    await tap(tester, 'rehearsal-suggest-change');
    final suggested = repository.changes.removeLast();
    expect(suggested.command['attendeeIds'], ['actor-01']);
    expect(suggested.command['targetUnitId'], 'table-2');

    await tap(tester, 'rehearsal-publish-proposal-1');
    expect(repository.changes.removeLast().command['proposalId'], 'proposal-1');
  });

  testWidgets('an unconfirmed step says so and resends the same command', (
    tester,
  ) async {
    final repository = await pump(tester)
      ..offline = true;
    await tap(tester, 'rehearsal-list-confirm');
    expect(find.byKey(const ValueKey('rehearsal-step-failed')), findsOneWidget);
    repository.offline = false;
    await tester.ensureVisible(find.text('Try again'));
    await tester.pump();
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(repository.changes, hasLength(2));
    expect(repository.changes.last, same(repository.changes.first));
    expect(find.byKey(const ValueKey('rehearsal-step-failed')), findsNothing);
  });
}

final class _Repository extends Fake implements EventRehearsalRepository {
  _Repository(this.rehearsal);

  final EventRehearsalBootstrap rehearsal;
  final changes = <RehearsalOperationChange>[];
  bool offline = false;

  @override
  Future<EventRehearsalBootstrap> applyOperation(
    RehearsalOperationChange change,
  ) async {
    changes.add(change);
    if (offline) throw const NetworkException('unavailable', 'Offline');
    return rehearsal;
  }
}
