import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_review_screen.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/persistence/command_journal_provider.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/persistence/on_device_storage_provider.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/phone_import_pile_store.dart';
import 'package:catch_programmes/data/phone_import_retry_store.dart';
import 'package:catch_programmes/data/program_read_snapshots.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_import_batch.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime.utc(2026, 10, 2);
final _expiry = _now.add(const Duration(days: 1));
const _labels = {
  PhoneImportFamilySide.partnerOne: 'Partner one family',
  PhoneImportFamilySide.partnerTwo: 'Partner two family',
  PhoneImportFamilySide.both: 'Both families',
};

PhoneImportEntry _guest({
  String id = 'guest_reference_01',
  String name = 'Synthetic guest',
  String phone = '+1 (202) 555-0100',
  String household = '',
  PhoneImportFamilySide side = PhoneImportFamilySide.unassigned,
}) => PhoneImportEntry(
  id: id,
  displayName: name,
  originalName: 'Synthetic original',
  numbers: [
    PhoneContactNumber(value: phone, label: 'chosen'),
    const PhoneContactNumber(value: '+12025550101', label: 'unselected'),
  ],
  selectedPhone: phone,
  household: household,
  familySide: side,
);

PhoneImportBatch _batch({
  String operation = 'operation_reference_01',
  List<PhoneImportEntry>? entries,
  String program = 'wedding',
  String account = 'client',
  String organizer = 'planner',
}) => PhoneImportBatch.fromReview(
  review: PhoneImportReview(
    reviewId: operation,
    entries: entries ?? [_guest()],
  ),
  accountId: account,
  programId: program,
  organizerId: organizer,
  familySideLabels: _labels,
);

Map<String, Object?> _duty({
  String duty = 'guestRelations',
  List<String> pickups = const [],
  List<String> hotels = const [],
  List<String> functions = const [],
  DateTime? expiry,
  bool omitDeadline = false,
}) => {
  'duty': duty,
  'pickupPointIds': pickups,
  'hotelIds': hotels,
  'functionIds': functions,
  'expiresAtMillis': omitDeadline
      ? null
      : (expiry ?? _expiry).millisecondsSinceEpoch,
};

Map<String, Object?> _access({
  String role = 'staff',
  String status = 'active',
  String kind = 'wedding',
  String program = 'wedding',
  String organizer = 'planner',
  List<Map<String, Object?>>? duties,
  DateTime? grantExpiry,
  bool omitGrant = false,
}) => {
  'programId': program,
  'organizerId': organizer,
  'title': 'Synthetic wedding',
  'kind': kind,
  'status': status,
  'timezone': 'Etc/UTC',
  'actorRole': role,
  'grantExpiresAtMillis': omitGrant
      ? null
      : (grantExpiry ?? _expiry).millisecondsSinceEpoch,
  'duties': duties ?? [_duty()],
  'capabilities': <String>[],
  'pickupPoints': <Object?>[],
  'functions': <Object?>[],
  'hotels': <Object?>[],
  'vehicleClasses': <Object?>[],
};

// These responses are consumed by the live adapter's wall clock. The fixed
// sample date above belongs only to page fixtures with an injected clock.
Map<String, Object?> _liveAccess({
  DateTime? now,
  List<String> functionIds = const [],
}) {
  final clock = now ?? DateTime.now();
  return _access(
    grantExpiry: clock.add(const Duration(days: 1)),
    duties: [
      _duty(
        functions: functionIds,
        expiry: clock.add(const Duration(hours: 1)),
      ),
    ],
  );
}

Future<void> _waitForCommit(Completer<void> started, Future<void> pending) =>
    Future.any<void>([
      started.future,
      pending.then<void>((_) {
        fail('Retry ended before the fixture received a commit.');
      }),
    ]);

Map<String, Object?> _result(
  Map<String, Object?> payload, {
  bool replay = false,
  List<Map<String, Object?>> errors = const [],
}) => {
  'mode': payload['mode'],
  'totalRows': (payload['rows']! as List).length,
  'guestsCreated': 1,
  'guestsUpdated': 0,
  'legsCreated': 0,
  'legsUpdated': 0,
  'householdsCreated': 0,
  'partiesCreated': 0,
  'groupsCreated': 0,
  'rowErrors': errors,
  'alreadyApplied': replay,
};

class _User extends Fake implements User {
  _User(this.uid);
  @override
  final String uid;
}

class _Auth extends Fake implements FirebaseAuth {
  String? account = 'client';
  final events = StreamController<User?>.broadcast();
  @override
  User? get currentUser => account == null ? null : _User(account!);
  @override
  Stream<User?> authStateChanges() async* {
    yield currentUser;
    yield* events.stream;
  }

  void switchAccount(String? value) {
    account = value;
    events.add(currentUser);
  }
}

class _Assignments implements HostWorkRepository {
  String planner = 'planner';
  int calls = 0;
  @override
  Stream<HostWorkAssignments> watchAssignments(String uid) async* {
    calls++;
    yield HostWorkAssignments(
      shellEntry: HostWorkShellEntry.workShell,
      assignments: [
        HostWorkAssignment(
          kind: HostWorkScopeKind.program,
          scopeId: 'wedding',
          organizerId: planner,
          title: 'Synthetic wedding',
          subtitle: 'Wedding',
          organizerName: 'Synthetic planner',
          duties: const [],
          grantExpiresAt: DateTime.now().add(const Duration(days: 1)),
        ),
      ],
    );
  }
}

class _Fixture {
  final functions = _Functions();
  final auth = _Auth();
  final assignments = _Assignments();
  final db = MemoryCommandJournalStorage();
  final kept = MemoryCommandJournalStorage();
  late final piles = PhoneImportPileStore(storage: () async => kept);
  late final snapshots = SharedPreferencesProgramReadSnapshotStore();
  late final work = ProgramWorkRepository(
    functions,
    snapshots,
    () => auth.account,
  );
  late final setup = ProgramSetupRepository(functions);
  late final retryStore = PhoneImportRetryStore(
    storage: () async => db,
    currentAccountId: () => auth.account,
  );
  _Fixture() {
    functions.respond = (name, payload) async =>
        name == 'getProgramWorkAccess' ? _liveAccess() : _result(payload);
  }
  Future<void> mount(WidgetTester tester, {String program = 'wedding'}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(AuthRepository(auth)),
          programWorkRepositoryProvider.overrideWithValue(work),
          programSetupRepositoryProvider.overrideWithValue(setup),
          hostWorkRepositoryProvider.overrideWithValue(assignments),
          commandJournalStorageProvider.overrideWithValue(() async => db),
          onDeviceStorageProvider.overrideWithValue(() async => kept),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PhoneImportScreen(programId: program),
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await auth.events.close();
    await db.close();
  }
}

Iterable<Map<String, Object?>> _commits(_Fixture f) => [
  for (final call in f.functions.calls)
    if (call.payload['mode'] == 'commit') call.payload,
];

/// What the phone's own picker hands over: an id, a name and its numbers.
void _contacts(List<(String, String, List<String>)> people) =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('catch/phone_contacts'),
          (_) async => {
            'status': 'selected',
            'contacts': [
              for (final (id, name, numbers) in people)
                {
                  'id': id,
                  'name': name,
                  'phones': [
                    for (final number in numbers)
                      {'value': number, 'label': 'Mobile'},
                  ],
                },
            ],
          },
        );

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await pumpFeatureUi(tester);
}

Future<void> _tap(WidgetTester tester, String key) async {
  final f = find.byKey(ValueKey(key));
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await pumpFeatureUi(tester);
}

Future<void> _edit(WidgetTester tester, String key, String value) async {
  final f = find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(TextField),
  );
  await tester.ensureVisible(f);
  await tester.enterText(f, value);
  await pumpFeatureUi(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('catch/phone_contacts'),
          null,
        );
  });
  test(
    'live fixture deadlines follow the caller clock beyond the sample date',
    () {
      final clock = DateTime.utc(2030, 6, 17);
      final access = ProgramWorkAccess.fromCallableData(
        _liveAccess(now: clock),
      );
      expect(
        access.grantExpiresAt!.toUtc(),
        clock.add(const Duration(days: 1)),
      );
      expect(
        access.duties.single.expiresAt!.toUtc(),
        clock.add(const Duration(hours: 1)),
      );
    },
  );
  test(
    'commit wait fails when retry ends before reaching the fixture',
    () async {
      await expectLater(
        _waitForCommit(Completer<void>(), Future<void>.value()),
        throwsA(isA<TestFailure>()),
      );
    },
  );
  testWidgets('someone typed by hand is added after one yes to who sees them', (
    tester,
  ) async {
    final f = _Fixture();
    addTearDown(() => f.close(tester));
    await f.mount(tester);
    expect(find.text('Synthetic wedding'), findsOneWidget);
    expect(find.text('Nobody picked yet'), findsOneWidget);
    await _tap(tester, 'phone-import-add-member');
    await _edit(tester, 'phone-import-name', 'Synthetic child');
    await _tap(tester, 'phone-import-person-add');
    // Asked once for the wedding; saying no adds nobody.
    expect(find.textContaining('Synthetic wedding?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await pumpFeatureUi(tester);
    expect(_commits(f), isEmpty);
    await _tap(tester, 'phone-import-add-ready');
    await tester.tap(find.text('Add to guest list'));
    await pumpFeatureUi(tester);
    final row = (_commits(f).single['rows']! as List).single as Map;
    expect(row, {
      'displayName': 'Synthetic child',
      'externalReference': row['externalReference'],
    });
    expect(row['externalReference'], startsWith('phone-household:'));
    expect(find.text('Everyone is on the guest list'), findsOneWidget);
    expect(await f.retryStore.load('client', 'wedding'), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a pile is there on the next visit, people leave it as they are '
      'added, and only the chosen number goes', (tester) async {
    final f = _Fixture();
    addTearDown(() => f.close(tester));
    _contacts([
      ('synthetic-one', 'Asha', ['+1 (202) 555-0100']),
      ('synthetic-many', 'Dad', ['202-555-0101', '+12025550102']),
    ]);
    await f.mount(tester);
    await _tap(tester, 'phone-import-pick');
    expect(find.text('2 left to check'), findsOneWidget);
    expect(find.text('2 numbers'), findsOneWidget);
    await _leave(tester);

    await f.mount(tester);
    expect(find.text('2 left to check'), findsOneWidget);
    await _tap(tester, 'phone-import-add-ready');
    await tester.tap(find.text('Add to guest list'));
    await pumpFeatureUi(tester);
    expect(find.text('1 left to check'), findsOneWidget);
    expect(find.text('1 of 2 on the guest list'), findsOneWidget);
    expect(find.text('Asha'), findsNothing);
    await _leave(tester);

    await f.mount(tester);
    expect(find.text('1 of 2 on the guest list'), findsOneWidget);
    await _tap(tester, 'phone-import-pick');
    expect(find.text('Asha'), findsNothing);
    final pile = tester
        .widget<PhoneImportReviewScreen>(find.byType(PhoneImportReviewScreen))
        .controller;
    final dad = pile.entries.single;
    pile.tickPhone(dad.id, '+12025550102');
    await pumpFeatureUi(tester);
    await _tap(tester, 'phone-import-add-${dad.id}');
    // Agreed on the first visit, so nothing is asked again.
    expect((_commits(f).last['rows']! as List).single, {
      'displayName': 'Dad',
      'externalReference': 'phone-picker:${dad.id}',
      'phoneE164': '+12025550102',
    });
    expect(find.text('Everyone is on the guest list'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('only what was pressed shows that it is saving, and a second '
      'person can be added meanwhile', (tester) async {
    final f = _Fixture();
    addTearDown(() => f.close(tester));
    _contacts([
      ('synthetic-one', 'Asha', ['+12025550100']),
      ('synthetic-two', 'Dad', ['+12025550101']),
      ('synthetic-three', 'Priya', ['+12025550102']),
    ]);
    await f.mount(tester);
    await _tap(tester, 'phone-import-pick');
    final pile = tester
        .widget<PhoneImportReviewScreen>(find.byType(PhoneImportReviewScreen))
        .controller;
    final [asha, dad, _] = pile.entries;
    final answers = [Completer<void>(), Completer<void>()];
    var lots = 0;
    f.functions.respond = (name, payload) async {
      if (name == 'getProgramWorkAccess') return _liveAccess();
      if (payload['mode'] == 'commit') await answers[lots++].future;
      return _result(payload);
    };
    await _tap(tester, 'phone-import-add-${asha.id}');
    await tester.tap(find.text('Add to guest list'));
    await pumpFeatureUi(tester);
    expect(find.byType(CatchLoadingIndicator), findsOneWidget);
    await _tap(tester, 'phone-import-add-${dad.id}');
    expect(find.byType(CatchLoadingIndicator), findsNWidgets(2));
    expect(find.text('Add 1 ready guest'), findsOneWidget);
    for (final answer in answers) {
      answer.complete();
      await pumpFeatureUi(tester);
    }
    expect(_commits(f), hasLength(2));
    expect(find.text('2 of 3 on the guest list'), findsOneWidget);
    expect(find.text('Priya'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a lost answer stays on its page while it is checked, and says '
      'when that failed too', (tester) async {
    final f = _Fixture();
    addTearDown(() => f.close(tester));
    await f.retryStore.save(_batch());
    await f.mount(tester);
    expect(find.text('Synthetic guest'), findsOneWidget);
    final gate = Completer<void>();
    f.functions.respond = (name, payload) async {
      await gate.future;
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'Synthetic offline',
      );
    };
    await _tap(tester, 'phone-import-retry');
    expect(find.text('We didn’t hear back'), findsOneWidget);
    expect(find.byKey(const ValueKey('phone-import-error')), findsNothing);
    gate.complete();
    await pumpFeatureUi(tester);
    expect(find.byKey(const ValueKey('phone-import-error')), findsOneWidget);
    await _tap(tester, 'phone-import-dismiss');
    expect(find.text('We didn’t hear back'), findsNothing);
    expect(await f.retryStore.load('client', 'wedding'), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failure behind an open dialog or sheet loses nothing', (
    tester,
  ) async {
    final f = _Fixture();
    addTearDown(() => f.close(tester));
    _contacts([
      ('synthetic-one', 'Asha', ['+12025550100']),
      ('synthetic-two', 'Dad', ['+12025550101']),
    ]);
    await f.mount(tester);
    await _tap(tester, 'phone-import-pick');
    final pile = tester
        .widget<PhoneImportReviewScreen>(find.byType(PhoneImportReviewScreen))
        .controller;
    final asha = pile.entries.first.id;
    final works = f.functions.respond;
    var gate = Completer<void>();
    // The check fails: nobody was sent.
    f.functions.respond = (name, payload) async {
      await gate.future;
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'Synthetic offline',
      );
    };
    await _tap(tester, 'phone-import-add-$asha');
    await tester.tap(find.text('Add to guest list'));
    await pumpFeatureUi(tester);
    // The button counts who is not on the way yet.
    expect(find.text('Add 1 ready guest'), findsOneWidget);
    await _tap(tester, 'phone-import-discard');
    expect(find.text('Remove 1 person from this phone?'), findsOneWidget);
    gate.complete();
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Remove'));
    await pumpFeatureUi(tester);
    expect(pile.entries.single.displayName, 'Asha');
    expect(find.byKey(const ValueKey('phone-import-error')), findsOneWidget);

    // The answer is lost while someone else is open.
    await _tap(tester, 'phone-import-add-member');
    await _edit(tester, 'phone-import-name', 'Mira');
    Navigator.of(
      tester.element(find.byKey(const ValueKey('phone-import-person-sheet'))),
    ).pop();
    await pumpFeatureUi(tester);
    gate = Completer<void>();
    f.functions.respond = (name, payload) async {
      if (payload['mode'] != 'commit') return works(name, payload);
      await gate.future;
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'Synthetic response lost',
      );
    };
    await _tap(tester, 'phone-import-add-$asha');
    await tester.ensureVisible(find.text('Mira'));
    await tester.tap(find.text('Mira'));
    await pumpFeatureUi(tester);
    gate.complete();
    await pumpFeatureUi(tester);
    await _edit(tester, 'phone-import-name', 'Mira Sen');
    await _tap(tester, 'phone-import-person-add');
    expect(find.text('We didn’t hear back'), findsOneWidget);
    expect(find.byKey(const ValueKey('phone-import-pick')), findsNothing);
    f.functions.respond = works;
    await _tap(tester, 'phone-import-retry');
    expect((_commits(f).last['rows']! as List).single, {
      'displayName': 'Mira Sen',
      'externalReference': isA<String>(),
    });
    expect(find.text('Everyone is on the guest list'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('someone refused says why and can be added again as they are', (
    tester,
  ) async {
    final f = _Fixture();
    addTearDown(() => f.close(tester));
    _contacts([
      ('synthetic-one', 'Asha', ['+12025550100']),
    ]);
    await f.mount(tester);
    await _tap(tester, 'phone-import-pick');
    final answer = f.functions.respond;
    f.functions.respond = (name, payload) async =>
        name == 'getProgramWorkAccess'
        ? _liveAccess()
        : _result(
            payload,
            errors: [
              {'index': 0, 'message': 'Synthetic conflict'},
            ],
          );
    await _tap(tester, 'phone-import-add-ready');
    await tester.tap(find.text('Add to guest list'));
    await pumpFeatureUi(tester);
    expect(_commits(f), isEmpty);
    f.functions.respond = answer;
    await tester.tap(find.text('Asha'));
    await pumpFeatureUi(tester);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('phone-import-person-sheet')),
        matching: find.text('Synthetic conflict'),
      ),
      findsOneWidget,
    );
    await _tap(tester, 'phone-import-person-add');
    expect(_commits(f), hasLength(1));
    expect(find.text('Everyone is on the guest list'), findsOneWidget);
  });

  testWidgets('losing the wedding drops what was picked for it', (
    tester,
  ) async {
    final f = _Fixture();
    addTearDown(() => f.close(tester));
    _contacts([
      ('synthetic-one', 'Asha', ['+12025550100']),
    ]);
    await f.mount(tester);
    await _tap(tester, 'phone-import-pick');
    await _leave(tester);
    expect(
      (await f.piles.loadAll('client')).single.weddingName,
      'Synthetic wedding',
    );
    f.functions.respond = (_, _) async => throw FirebaseFunctionsException(
      code: 'permission-denied',
      message: 'Synthetic revoked access',
    );
    await f.mount(tester);
    expect(find.byType(PhoneImportReviewScreen), findsNothing);
    expect(await f.piles.loadAll('client'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cached access cannot open import when live read is unavailable',
    (tester) async {
      final f = _Fixture();
      addTearDown(() => f.close(tester));
      await f.snapshots.save('client', 'work:wedding', _liveAccess());
      f.functions.respond = (name, payload) async =>
          throw FirebaseFunctionsException(
            code: 'unavailable',
            message: 'Synthetic offline',
          );
      await f.mount(tester);
      expect(find.byType(PhoneImportReviewScreen), findsNothing);
      expect(f.assignments.calls, 0);
      expect(f.functions.calls.single.name, 'getProgramWorkAccess');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('changed organizer or restricted guest scope fails closed', (
    tester,
  ) async {
    for (final mismatch in [true, false]) {
      final f = _Fixture();
      if (mismatch) {
        var reads = 0;
        f.functions.respond = (_, _) async => {
          ..._liveAccess(),
          if (++reads > 1) 'organizerId': 'other-planner',
        };
      } else {
        f.functions.respond = (name, payload) async =>
            _liveAccess(functionIds: ['one-function']);
      }
      await f.mount(tester);
      expect(find.byType(PhoneImportReviewScreen), findsNothing);
      expect(find.byKey(const ValueKey('phone-import-pick')), findsNothing);
      expect(tester.takeException(), isNull);
      await f.close(tester);
    }
  });
  testWidgets(
    'wedding route change disposes pending write even after returning',
    (tester) async {
      final f = _Fixture();
      addTearDown(() => f.close(tester));
      await f.retryStore.save(_batch());
      await f.mount(tester);
      final old = tester
          .widget<PhoneImportReviewScreen>(find.byType(PhoneImportReviewScreen))
          .submission!;
      final started = Completer<void>();
      final response = Completer<Object?>();
      Map<String, Object?>? sent;
      f.functions.respond = (name, payload) async {
        if (name == 'getProgramWorkAccess') return _liveAccess();
        if (payload['mode'] == 'preview') return _result(payload);
        sent = payload;
        started.complete();
        return response.future;
      };
      final pending = old.retry();
      await _waitForCommit(started, pending);
      await f.mount(tester, program: 'other-wedding');
      expect(find.byType(PhoneImportReviewScreen), findsNothing);
      await f.mount(tester);
      response.complete(_result(sent!));
      await pending;
      await pumpFeatureUi(tester);
      expect(find.text('We didn’t hear back'), findsOneWidget);
      expect(find.text('Everyone is on the guest list'), findsNothing);
      expect(await f.retryStore.load('client', 'wedding'), isNotNull);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'auth switch disposes an in-flight review; late receipt stays private',
    (tester) async {
      final f = _Fixture();
      addTearDown(() => f.close(tester));
      await f.retryStore.save(_batch());
      await f.mount(tester);
      final old = tester
          .widget<PhoneImportReviewScreen>(find.byType(PhoneImportReviewScreen))
          .submission!;
      final started = Completer<void>();
      final response = Completer<Object?>();
      Map<String, Object?>? sent;
      f.functions.respond = (name, payload) async {
        if (name == 'getProgramWorkAccess') return _liveAccess();
        if (payload['mode'] == 'preview') return _result(payload);
        sent = payload;
        started.complete();
        return response.future;
      };
      final pending = old.retry();
      await _waitForCommit(started, pending);
      f.auth.switchAccount(null);
      await pumpFeatureUi(tester);
      expect(find.byType(PhoneImportReviewScreen), findsNothing);
      response.complete(_result(sent!));
      await pending;
      f.auth.switchAccount('client');
      await pumpFeatureUi(tester);
      expect(find.text('We didn’t hear back'), findsOneWidget);
      expect(find.text('Everyone is on the guest list'), findsNothing);
      expect(await f.retryStore.load('client', 'wedding'), isNotNull);
      expect(tester.takeException(), isNull);
    },
  );
}

class _Functions extends Fake implements FirebaseFunctions {
  late Future<Object?> Function(String, Map<String, Object?>) respond;
  final calls = <({String name, Map<String, Object?> payload})>[];
  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Callable((parameters) {
        final payload = Map<String, Object?>.from(parameters! as Map);
        calls.add((name: name, payload: payload));
        return respond(name, payload);
      });
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.respond);
  final Future<Object?> Function(Object?) respond;
  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _Result(await respond(parameters) as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);
  @override
  final T data;
}
