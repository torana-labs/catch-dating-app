import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/planner/lodging/program_lodging_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_programmes/data/program_lodging_providers.dart';
import 'package:catch_programmes/data/program_projection_lifetime.dart';
import 'package:catch_programmes/data/program_read_snapshots.dart';
import 'package:catch_programmes/domain/program_lodging_review.dart';
import 'package:catch_programmes/domain/program_lodging_setup.dart';
import 'package:catch_test_support/programs/program_lodging_test_fixtures.dart';
import 'package:catch_test_support/programs/program_operations_fixture.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester,
  FakeLodgingRepository repository, {
  DateTime Function()? clock,
  double textScale = 1,
  Size size = const Size(390, 2400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        if (clock != null)
          programProjectionClockProvider.overrideWithValue(clock),
        uidProvider.overrideWithValue(const AsyncData('actor')),
        programReadSnapshotStoreProvider.overrideWithValue(
          emptyProgramSnapshots(),
        ),
        programLodgingRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HostProgramLodgingScreen(programId: 'program'),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

Finder _key(String value) => find.byKey(ValueKey<String>(value));

CatchButton _button(WidgetTester tester, String label) =>
    tester.widget<CatchButton>(
      find.byWidgetPredicate((w) => w is CatchButton && w.label == label),
    );

/// Reading everything again is the link beside "Check this plan".
VoidCallback? _refresh(WidgetTester tester) => tester
    .widget<CatchSection>(
      find.ancestor(
        of: find.text('Refresh rooms'),
        matching: find.byType(CatchSection),
      ),
    )
    .action!
    .onPressed;

/// Presses a button, or a row that opens something, by its words.
Future<void> _tapButton(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await tester.ensureVisible(finder);
  await pumpFeatureUi(tester);
  await tester.tap(finder);
  await pumpFeatureUi(tester);
}

Future<void> _chooseGuest(WidgetTester tester, String name) async {
  await tester.tap(find.text('Guest name'));
  await pumpFeatureUi(tester);
  await tester.tap(
    find.descendant(
      of: find.byWidgetPredicate((widget) => widget is CatchMenuRow),
      matching: find.text(name),
    ),
  );
  await pumpFeatureUi(tester);
}

Future<void> _closeMode(WidgetTester tester) async {
  await tester.tap(findByTooltip('Cancel'));
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('the proposal shows its decisions and parties, writing nothing', (
    tester,
  ) async {
    final repository = FakeLodgingRepository();
    await _pump(tester, repository);
    expect(find.text('Plan the rooms'), findsOneWidget);
    expect(find.text('Publish rooms to guests'), findsOneWidget);
    expect(_key('host-programme-lodging-party-party'), findsOneWidget);
    await tester.tap(_key('host-programme-lodging-board'));
    await pumpFeatureUi(tester);
    expect(_key('host-programme-lodging-room-unit'), findsOneWidget);
    expect(repository.commands, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the proposal lays out at desktop width and text scale 2', (
    tester,
  ) async {
    await _pump(
      tester,
      FakeLodgingRepository(),
      size: const Size(1440, 1200),
      textScale: 2,
    );
    expect(find.text('Publish rooms to guests'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a missing setup offers setup and membership review only', (
    tester,
  ) async {
    final repository = FakeLodgingRepository()..hasSetup = false;
    await _pump(tester, repository);
    expect(find.textContaining('To start, add the dates'), findsOneWidget);
    expect(_key('host-programme-lodging-start-setup'), findsOneWidget);
    expect(_key('host-programme-lodging-start-membership'), findsOneWidget);
    expect(find.text('Publish rooms to guests'), findsNothing);
    expect(repository.commands, isEmpty);
  });

  testWidgets('an uncertain decision disables refresh but keeps its retry', (
    tester,
  ) async {
    final repository = FakeLodgingRepository()
      ..transitionFailure = TimeoutException('Uncertain transport');
    await _pump(tester, repository);
    await _tapButton(tester, 'Publish rooms to guests');
    expect(_refresh(tester), isNull);
    expect(_button(tester, 'Publish rooms to guests').onPressed, isNotNull);
    expect(find.text('Approve this plan'), findsNothing);
    expect(_key('host-programme-lodging-error'), findsOneWidget);
    expect(repository.commands, hasLength(1));
  });

  testWidgets('a hotel confirmation retries with its exact identity', (
    tester,
  ) async {
    final repository = FakeLodgingRepository()
      ..transitionFailure = TimeoutException('Uncertain confirmation');
    await _pump(tester, repository);
    await _tapButton(tester, 'Mark Hotel as confirmed');
    final first = Map.of(repository.commands.single);
    expect(first['action'], 'confirmHotel');
    expect(first['hotelId'], 'hotel');
    expect(_button(tester, 'Publish rooms to guests').onPressed, isNull);
    repository.transitionFailure = null;
    await _tapButton(tester, 'Mark Hotel as confirmed');
    expect(repository.commands.last, first);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a hotel shows confirmed only for the exact approved proposal', (
    tester,
  ) async {
    final repository = FakeLodgingRepository();
    final json = lodgingReviewJson();
    final context = json['context']! as Map<String, Object?>;
    final workflow = context['workflow']! as Map<String, Object?>;
    workflow['confirmedHotelIds'] = ['hotel'];
    repository.current = ProgramLodgingReview.fromCallableData(json);
    await _pump(tester, repository);
    expect(find.text('Confirmed'), findsOneWidget);
    expect(find.text('Mark Hotel as confirmed'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    workflow['approvedProposalId'] = List.filled(64, 'b').join();
    repository.current = ProgramLodgingReview.fromCallableData(json);
    await _pump(tester, repository);
    expect(find.text('Confirmed'), findsNothing);
    expect(find.text('Mark Hotel as confirmed'), findsNothing);
    expect(_button(tester, 'Approve this plan').onPressed, isNotNull);
    expect(find.text('Publish rooms to guests'), findsNothing);
  });

  testWidgets('membership review records explicit choices, then returns', (
    tester,
  ) async {
    final repository = FakeLodgingRepository();
    await _pump(tester, repository, textScale: 2);
    await _tapButton(tester, 'Check who is in which group');
    await _chooseGuest(tester, 'Local guest');
    expect(find.textContaining('We suggest it'), findsOneWidget);
    expect(find.textContaining('Family contributor list'), findsOneWidget);
    await _tapButton(tester, 'Friends');
    await _tapButton(tester, 'Save the groups');
    expect(repository.membershipSaves, 1);
    expect(repository.savedMembershipRevision, 7);
    expect(repository.savedMembershipGroups, ['friends']);
    expect(find.text('Publish rooms to guests'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('membership review can clear an existing inclusion', (
    tester,
  ) async {
    final json = lodgingMembershipJson();
    json['groupIds'] = ['friends'];
    final row = (json['evidence']! as List).single as Map;
    row['selected'] = true;
    row['sourceKind'] = 'manualEntry';
    row['sourceLabel'] = 'Host membership choice';
    final repository = FakeLodgingRepository()
      ..pendingMembershipRead = Future.value(
        ProgramLodgingMembership.fromMap(
          json,
          programId: 'program',
          guestId: 'guest',
        ),
      );
    await _pump(tester, repository);
    await _tapButton(tester, 'Check who is in which group');
    await _chooseGuest(tester, 'Guest');
    await _tapButton(tester, 'Friends');
    await _tapButton(tester, 'Save the groups');
    expect(repository.savedMembershipGroups, isEmpty);
    expect(repository.membershipSaves, 1);
  });

  testWidgets('closing membership review writes nothing', (tester) async {
    final repository = FakeLodgingRepository();
    await _pump(tester, repository);
    await _tapButton(tester, 'Check who is in which group');
    await _chooseGuest(tester, 'Local guest');
    await _closeMode(tester);
    expect(find.text('Publish rooms to guests'), findsOneWidget);
    expect(repository.membershipSaves, 0);
    expect(repository.commands, isEmpty);
  });

  testWidgets('an uncertain membership save offers a fresh read only', (
    tester,
  ) async {
    final repository = FakeLodgingRepository()
      ..membershipFailure = TimeoutException('Unknown result');
    await _pump(tester, repository);
    await _tapButton(tester, 'Check who is in which group');
    await _chooseGuest(tester, 'Guest');
    await _tapButton(tester, 'Save the groups');
    expect(find.text('Save the groups'), findsNothing);
    expect(find.byType(CatchErrorState), findsOneWidget);
    tester.widget<CatchErrorState>(find.byType(CatchErrorState)).onRetry!();
    await pumpFeatureUi(tester);
    expect(repository.membershipSaves, 1);
  });

  testWidgets('expired setup access hides the private membership chooser', (
    tester,
  ) async {
    var clock = DateTime.utc(2027);
    final repository = FakeLodgingRepository();
    await _pump(tester, repository, clock: () => clock);
    repository.setupAccessExpiresAt = clock.add(const Duration(minutes: 1));
    await _tapButton(tester, 'Check who is in which group');
    expect(find.text('Guest name'), findsOneWidget);
    clock = clock.add(const Duration(minutes: 2));
    await pumpFeatureUiFor(tester, const Duration(minutes: 2));
    await pumpFeatureUi(tester);
    expect(find.text('Guest name'), findsNothing);
    expect(_key('host-programme-lodging-expired'), findsOneWidget);
  });

  testWidgets('expired membership evidence hides the whole editor', (
    tester,
  ) async {
    var clock = DateTime.utc(2027);
    final repository = FakeLodgingRepository();
    await _pump(tester, repository, clock: () => clock);
    repository.setupAccessExpiresAt = clock.add(const Duration(minutes: 3));
    repository.membershipAccessExpiresAt = clock.add(
      const Duration(minutes: 1),
    );
    await _tapButton(tester, 'Check who is in which group');
    await _chooseGuest(tester, 'Local guest');
    expect(find.text('Save the groups'), findsOneWidget);
    clock = clock.add(const Duration(minutes: 2));
    await pumpFeatureUiFor(tester, const Duration(minutes: 2));
    await pumpFeatureUi(tester);
    expect(find.textContaining('Family contributor list'), findsNothing);
    expect(find.text('Save the groups'), findsNothing);
  });

  testWidgets('expired refresh keeps an uncertain publication fence', (
    tester,
  ) async {
    var clock = DateTime.utc(2027);
    final repository = FakeLodgingRepository();
    await _pump(tester, repository, clock: () => clock);
    repository.setupAccessExpiresAt = clock.add(const Duration(minutes: 1));
    await _tapButton(tester, 'Check who is in which group');
    await _closeMode(tester);
    repository.transitionFailure = TimeoutException('Uncertain publication');
    await _tapButton(tester, 'Publish rooms to guests');
    expect(repository.commands, hasLength(1));
    clock = clock.add(const Duration(minutes: 2));
    await pumpFeatureUiFor(tester, const Duration(minutes: 2));
    await pumpFeatureUi(tester);
    expect(_key('host-programme-lodging-expired'), findsOneWidget);
    expect(_button(tester, 'Refresh rooms').onPressed, isNull);
    expect(repository.commands, hasLength(1));
  });

  testWidgets('setup saves the reviewed revision without inventing sharing', (
    tester,
  ) async {
    final repository = FakeLodgingRepository();
    await _pump(tester, repository);
    await _tapButton(tester, 'Change dates, sharing and rooms');
    await _tapButton(tester, 'Save setup and plan rooms');
    expect(repository.setupSaves, 1);
    expect(repository.savedConfigurationRevision, 1);
    expect(
      ((repository.savedSetup!['parties']! as List).single
          as Map<Object?, Object?>)['guestIds'],
      ['guest'],
    );
    expect(find.text('Save setup and plan rooms'), findsNothing);
    expect(find.text('Publish rooms to guests'), findsOneWidget);
  });

  testWidgets('a failed reload after a saved setup hides the stale form', (
    tester,
  ) async {
    final repository = FakeLodgingRepository();
    await _pump(tester, repository);
    await _tapButton(tester, 'Change dates, sharing and rooms');
    repository.previewFailure = TimeoutException('Reload failed');
    await _tapButton(tester, 'Save setup and plan rooms');
    expect(repository.setupSaves, 1);
    expect(find.text('Save setup and plan rooms'), findsNothing);
    expect(find.byType(CatchErrorState), findsOneWidget);
    repository.previewFailure = null;
    tester.widget<CatchErrorState>(find.byType(CatchErrorState)).onRetry!();
    await pumpFeatureUi(tester);
    expect(repository.setupSaves, 1);
    expect(find.text('Publish rooms to guests'), findsOneWidget);
  });

  testWidgets('a stale setup rejection offers a fresh read, never a repeat', (
    tester,
  ) async {
    final repository = FakeLodgingRepository();
    await _pump(tester, repository);
    await _tapButton(tester, 'Change dates, sharing and rooms');
    repository.setupFailure = normalizeBackendError(
      FirebaseFunctionsException(
        code: 'aborted',
        message: 'Record changed since you loaded it. Reload and retry.',
      ),
      context: const BackendErrorContext(
        service: BackendService.functions,
        action: 'manage hotel rooms',
        resource: 'manageProgramLodging',
      ),
    );
    await _tapButton(tester, 'Save setup and plan rooms');
    expect(find.text('Save setup and plan rooms'), findsNothing);
    expect(find.byType(CatchErrorState), findsOneWidget);
    repository.setupFailure = null;
    tester.widget<CatchErrorState>(find.byType(CatchErrorState)).onRetry!();
    await pumpFeatureUi(tester);
    expect(repository.setupSaves, 1);
    expect(find.text('Change dates, sharing and rooms'), findsOneWidget);
  });

  testWidgets('a session change discards the private setup draft', (
    tester,
  ) async {
    final repository = FakeLodgingRepository();
    await _pump(tester, repository);
    await _tapButton(tester, 'Change dates, sharing and rooms');
    expect(find.text('Save setup and plan rooms'), findsOneWidget);
    repository.hasSetup = false;
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HostProgramLodgingScreen)),
    );
    container.updateOverrides([
      uidProvider.overrideWithValue(const AsyncData('other')),
      programReadSnapshotStoreProvider.overrideWithValue(
        emptyProgramSnapshots(),
      ),
      programLodgingRepositoryProvider.overrideWithValue(repository),
    ]);
    await pumpFeatureUi(tester);
    expect(find.text('Save setup and plan rooms'), findsNothing);
    expect(find.textContaining('To start, add the dates'), findsOneWidget);
    expect(repository.setupSaves, 0);
  });

  testWidgets('closing the setup form refreshes without saving', (
    tester,
  ) async {
    final repository = FakeLodgingRepository();
    await _pump(tester, repository);
    await _tapButton(tester, 'Change dates, sharing and rooms');
    await _closeMode(tester);
    expect(find.text('Publish rooms to guests'), findsOneWidget);
    expect(repository.setupSaves, 0);
  });

  testWidgets('a guest, who shares and a room are added in sheets', (
    tester,
  ) async {
    final repository = FakeLodgingRepository();
    await _pump(tester, repository);
    await _tapButton(tester, 'Change dates, sharing and rooms');
    await _tapButton(tester, 'Add a guest');
    await _chooseGuest(tester, 'Local guest');
    await _pickDay(tester, 'Arrival date', '1');
    await _pickDay(tester, 'Checkout date', '3');
    await _tapButton(tester, 'Save these dates');
    expect(
      _key('host-programme-lodging-demand-local').hitTestable(),
      findsOneWidget,
    );
    // Someone who shares with nobody yet holds the plan back.
    expect(_button(tester, 'Save setup and plan rooms').onPressed, isNull);

    await _tapButton(tester, 'Add who shares');
    expect(_key('lodging-party-guest-guest'), findsNothing);
    await tester.tap(_key('lodging-party-guest-local'));
    await tester.tap(_key('lodging-party-confirmed'));
    await pumpFeatureUi(tester);
    await _tapButton(tester, 'Save this group');

    await _tapButton(tester, 'Save setup and plan rooms');
    final saved = repository.savedSetup!;
    expect(
      [for (final row in saved['demand']! as List) (row as Map)['guestId']],
      ['guest', 'local'],
    );
    expect(
      [for (final row in saved['parties']! as List) (row as Map)['guestIds']],
      [
        ['guest'],
        ['local'],
      ],
    );
  });

  for (final (sheet, label, save) in [
    ('101', 'What the room has', 'Save this room'),
    ('Add a guest', 'What the room needs', 'Save these dates'),
  ]) {
    testWidgets('$label: a 31st word and one of 81 letters are not saved', (
      tester,
    ) async {
      await _pump(tester, FakeLodgingRepository());
      await _tapButton(tester, 'Change dates, sharing and rooms');
      await _tapButton(tester, sheet);
      if (sheet == 'Add a guest') {
        await _chooseGuest(tester, 'Local guest');
        await _pickDay(tester, 'Arrival date', '1');
        await _pickDay(tester, 'Checkout date', '3');
      }
      final features = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is CatchFieldInput && w.label == label,
        ),
        matching: find.byType(EditableText),
      );
      await tester.ensureVisible(features);

      for (final (text, error) in [
        ([for (var i = 1; i <= 30; i++) 'need $i'].join(', '), null),
        (
          [for (var i = 1; i <= 31; i++) 'need $i'].join(', '),
          'You can list up to 30.',
        ),
        ('step-free, ${'a' * 80}', null),
        ('step-free, ${'a' * 81}', 'Keep each one to 80 characters.'),
      ]) {
        await tester.enterText(features, text);
        await pumpFeatureUi(tester);
        expect(
          _button(tester, save).onPressed,
          error == null ? isNotNull : isNull,
        );
        if (error != null) {
          expect(find.textContaining(error, findRichText: true), findsWidgets);
        }
      }
    });
  }

  testWidgets('a room keeps what its sheet does not ask about', (tester) async {
    final repository = FakeLodgingRepository();
    await _pump(tester, repository);
    await _tapButton(tester, 'Change dates, sharing and rooms');
    final before = lodgingSetupConfigurationJson();
    await _tapButton(tester, '101');
    await _tapButton(tester, 'Save this room');
    await _tapButton(tester, 'Save setup and plan rooms');
    expect(repository.savedSetup!['rooms'], before['rooms']);
    expect(repository.savedSetup!['inventory'], before['inventory']);
  });

  testWidgets('a setup that is being saved takes no more changes', (
    tester,
  ) async {
    final saved = Completer<int>();
    final repository = FakeLodgingRepository()..pendingSetupSave = saved.future;
    await _pump(tester, repository);
    await _tapButton(tester, 'Change dates, sharing and rooms');
    await _tapButton(tester, 'Save setup and plan rooms');
    await tester.tapAt(tester.getCenter(find.text('101')));
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    expect(find.text('Save this room'), findsNothing);
    saved.complete(2);
    await pumpFeatureUi(tester);
    expect(find.text('Publish rooms to guests'), findsOneWidget);
  });

  testWidgets('an open sheet closes with access to the page', (tester) async {
    var clock = DateTime.utc(2027);
    final repository = FakeLodgingRepository()
      ..setupAccessExpiresAt = clock.add(const Duration(minutes: 5));
    await _pump(tester, repository, clock: () => clock);
    await _tapButton(tester, 'Change dates, sharing and rooms');
    await _tapButton(tester, '101');
    expect(find.text('Save this room'), findsOneWidget);
    clock = clock.add(const Duration(minutes: 6));
    await pumpFeatureUiFor(tester, const Duration(minutes: 6));
    await pumpFeatureUi(tester);
    expect(find.text('Save this room'), findsNothing);
    expect(_key('host-programme-lodging-expired'), findsOneWidget);
  });
}

Future<void> _pickDay(WidgetTester tester, String field, String day) async {
  await _tapButton(tester, field);
  await tester.tap(find.text(day).hitTestable());
  await pumpFeatureUi(tester);
  await _tapButton(tester, 'OK');
}
