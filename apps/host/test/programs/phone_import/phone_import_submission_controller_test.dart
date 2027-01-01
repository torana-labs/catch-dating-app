import 'dart:async';
import 'dart:convert';

import 'package:catch_host_app/programs/phone_import/phone_import_controller.dart';
import 'package:catch_host_app/programs/phone_import/phone_import_submission_controller.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_programmes/data/phone_contact_picker.dart';
import 'package:catch_programmes/data/phone_import_adapter.dart';
import 'package:catch_programmes/data/phone_import_retry_store.dart';
import 'package:catch_programmes/data/program_read_snapshots.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/phone_contact.dart';
import 'package:catch_programmes/domain/phone_import_batch.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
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

class _Picker implements PhoneContactPicker {
  _Picker(this.people);
  final int people;
  @override
  Future<PhoneContactPickerResult> pickContacts() async =>
      PhoneContactPickerResult(PhoneContactPickerStatus.selected, [
        for (var n = 0; n < people; n++)
          PhoneContact(
            localId: 'synthetic-local-$n',
            displayName: 'Guest $n',
            numbers: [PhoneContactNumber(value: '+1202555${1000 + n}')],
          ),
      ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Functions functions;
  late MemoryCommandJournalStorage db;
  late PhoneImportRetryStore store;
  late PhoneImportController review;
  late PhoneImportSubmissionController submission;
  late int pileSaves;
  String? account;
  String? program;

  PhoneImportSubmissionController create() {
    review = PhoneImportController(
      picker: _Picker(3),
      contactReferenceId: (local) => 'reference-$local',
    );
    return PhoneImportSubmissionController(
      review: review,
      adapter: PhoneImportAdapter(
        workRepository: ProgramWorkRepository(
          functions,
          SharedPreferencesProgramReadSnapshotStore(),
          () => account,
        ),
        setupRepository: ProgramSetupRepository(functions),
        currentAccountId: () => account,
        currentProgramId: () => program,
        now: () => _now,
      ),
      retryStore: store,
      accountId: 'client',
      programId: 'wedding',
      organizerId: 'planner',
      familySideLabels: _labels,
      savePile: () async => pileSaves++,
    );
  }

  Future<void> pick() async {
    await submission.initialize();
    await review.pickContacts();
    expect(submission.canAdd, isTrue);
  }

  List<Map<String, Object?>> sent(String mode) => [
    for (final call in functions.calls)
      if (call.payload['mode'] == mode) call.payload,
  ];
  List<String> rowNames(Map<String, Object?> payload) => [
    for (final row in payload['rows']! as List)
      (row as Map)['displayName'] as String,
  ];
  List<String> left() => [for (final e in review.entries) e.displayName];

  /// Answers every call; [refuse] gives the rows a mode refuses by name.
  void answer({
    Map<String, String> Function(String mode)? refuse,
    bool replay = false,
  }) => functions.respond = (name, payload) async {
    if (name == 'getProgramWorkAccess') return _access();
    final refused = refuse?.call(payload['mode']! as String) ?? const {};
    final names = rowNames(payload);
    return _result(
      payload,
      replay: replay,
      errors: [
        for (final (index, guest) in names.indexed)
          if (refused[guest] case final message?)
            {'index': index, 'message': message},
      ],
    );
  };

  void loseCommits() => functions.respond = (name, payload) async {
    if (name == 'getProgramWorkAccess') return _access();
    if (payload['mode'] == 'preview') return _result(payload);
    throw FirebaseFunctionsException(
      code: 'unavailable',
      message: 'Synthetic response lost',
    );
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    account = 'client';
    program = 'wedding';
    pileSaves = 0;
    functions = _Functions();
    answer();
    db = MemoryCommandJournalStorage();
    store = PhoneImportRetryStore(
      storage: () async => db,
      currentAccountId: () => account,
    );
    submission = create();
  });
  tearDown(() {
    submission.dispose();
    review.dispose();
  });

  test('only ready people go, and each leaves the pile', () async {
    await pick();
    review.rename(review.entries[1].id, '');
    expect(await submission.add(), 2);
    expect(rowNames(sent('commit').single), ['Guest 0', 'Guest 2']);
    expect(left(), ['']);
    expect(review.added, 2);
    expect(submission.phase, PhoneImportSubmissionPhase.review);
    expect(review.interactionLocked, isFalse);
  });

  test('one person can go alone', () async {
    await pick();
    expect(await submission.add(review.entries[1].id), 1);
    expect(rowNames(sent('commit').single), ['Guest 1']);
    expect(left(), ['Guest 0', 'Guest 2']);
  });

  test('a refusal at the check holds back only that person', () async {
    await pick();
    answer(refuse: (_) => {'Guest 1': 'Synthetic conflict'});
    expect(await submission.add(), 2);
    expect(sent('preview'), hasLength(2));
    expect(rowNames(sent('commit').single), ['Guest 0', 'Guest 2']);
    expect(review.toFix.single.issue, 'Synthetic conflict');
    expect(submission.error, isNull);
  });

  test(
    'a refusal at the last moment does too, and the lot is done with',
    () async {
      await pick();
      answer(
        refuse: (mode) => mode == 'commit' ? {'Guest 0': 'Synthetic race'} : {},
      );
      expect(await submission.add(), 2);
      expect(review.toFix.single.displayName, 'Guest 0');
      expect(submission.phase, PhoneImportSubmissionPhase.review);
      expect(await store.load('client', 'wedding'), isNull);
    },
  );

  test(
    'a lot is saved before it goes, and the pile before it is forgotten',
    () async {
      await pick();
      functions.respond = (name, payload) async {
        if (name == 'getProgramWorkAccess') return _access();
        if (payload['mode'] == 'commit') {
          final saved = await store.load('client', 'wedding');
          expect(jsonEncode(saved!.rows), jsonEncode(payload['rows']));
          expect(saved.operationId, payload['clientOperationId']);
          expect(pileSaves, 0);
        }
        return _result(payload);
      };
      await submission.add();
      expect(pileSaves, 1);
      expect(await store.load('client', 'wedding'), isNull);
    },
  );

  test('more than 100 go in lots of 100', () async {
    await submission.initialize();
    for (var n = 0; n < 130; n++) {
      review.addHouseholdMember(name: 'Synthetic member $n');
    }
    expect(await submission.add(), 130);
    expect([for (final lot in sent('commit')) rowNames(lot).length], [100, 30]);
    expect(review.entries, isEmpty);
  });

  test('a check that fails sends nobody and leaves the pile', () async {
    await pick();
    functions.respond = (_, _) async => _access(duties: []);
    expect(await submission.add(), 0);
    expect(submission.error, isA<PermissionException>());
    expect(submission.phase, PhoneImportSubmissionPhase.review);
    expect(sent('commit'), isEmpty);
    expect(left(), hasLength(3));
  });

  test('nobody goes when the lot cannot be saved first', () async {
    await pick();
    await store.save(_batch(operation: 'other_pending_operation'));
    expect(await submission.add(), 0);
    expect(submission.error, isNotNull);
    expect(sent('commit'), isEmpty);
    expect(
      (await store.load('client', 'wedding'))!.operationId,
      'other_pending_operation',
    );
  });

  test(
    'a lost answer survives a restart and is only asked again by hand',
    () async {
      await pick();
      loseCommits();
      expect(await submission.add(), 0);
      expect(submission.canRetry, isTrue);
      expect(left(), hasLength(3));
      submission.dispose();
      review.dispose();

      final calls = functions.calls.length;
      submission = create();
      await submission.initialize();
      await review.pickContacts();
      expect(functions.calls.length, calls);
      expect(submission.canRetry, isTrue);
      answer(replay: true);
      expect(await submission.retry(), 3);
      final commits = sent('commit');
      expect(jsonEncode(commits.first), jsonEncode(commits.last));
      expect(review.added, 3);
      expect(await store.load('client', 'wedding'), isNull);
    },
  );

  test('a saved lot that is refused now goes back to the pile', () async {
    await pick();
    loseCommits();
    await submission.add();
    answer(refuse: (_) => {'Guest 2': 'Synthetic conflict'});
    expect(await submission.retry(), 0);
    expect(submission.phase, PhoneImportSubmissionPhase.review);
    expect(await store.load('client', 'wedding'), isNull);
    answer();
    expect(await submission.add(), 2);
  });

  test('leaving a lost answer keeps everyone in the pile', () async {
    await pick();
    loseCommits();
    await submission.add();
    await submission.dismissPending();
    expect(submission.canAdd, isTrue);
    expect(left(), hasLength(3));
    expect(await store.load('client', 'wedding'), isNull);
    answer();
    expect(await submission.add(), 3);
  });

  test('losing access keeps a lost lot and sends nothing', () async {
    await store.save(_batch());
    await submission.initialize();
    functions.respond = (_, _) async => _access(duties: []);
    expect(await submission.retry(), 0);
    expect(submission.canRetry, isTrue);
    expect(submission.error, isA<PermissionException>());
    expect(sent('commit'), isEmpty);
    expect(await store.load('client', 'wedding'), isNotNull);
  });

  test('another planner’s saved lot is not opened', () async {
    await store.save(_batch(organizer: 'other-planner'));
    await submission.initialize();
    expect(submission.phase, PhoneImportSubmissionPhase.recovery);
    expect(submission.canAdd, isFalse);
  });

  test('who is on the way stays as they are and nobody goes twice', () async {
    await pick();
    final started = Completer<void>();
    final response = Completer<Object?>();
    late Map<String, Object?> payload;
    functions.respond = (name, call) async {
      if (name == 'getProgramWorkAccess') return _access();
      if (call['mode'] == 'preview') return _result(call);
      payload = call;
      started.complete();
      return response.future;
    };
    final pending = submission.add();
    await started.future;
    review
      ..rename(review.entries.first.id, 'Ignored edit')
      ..remove(review.entries.last.id)
      ..discard({for (final entry in review.entries) entry.id});
    expect(await submission.add(), 0);
    expect(await submission.retry(), 0);
    expect(left(), ['Guest 0', 'Guest 1', 'Guest 2']);
    expect(sent('commit'), hasLength(1));
    response.complete(_result(payload));
    expect(await pending, 3);
  });

  test('someone added while others are on the way goes after them', () async {
    await pick();
    final [first, second, third] = [...review.entries];
    final commits = <Completer<void>>[Completer(), Completer()];
    var sentLots = 0;
    functions.respond = (name, call) async {
      if (name == 'getProgramWorkAccess') return _access();
      if (call['mode'] == 'commit') await commits[sentLots++].future;
      return _result(call);
    };
    final one = submission.add(first.id);
    final two = submission.add(second.id);
    await pumpEventQueue();
    expect(sent('commit'), hasLength(1));
    expect(review.sending(first) && review.sending(second), isTrue);
    expect(submission.addingAll, isFalse);
    // Everyone else can still be changed, and new people can come.
    review
      ..rename(third.id, 'Guest 2, renamed')
      ..rename(second.id, 'Ignored edit')
      ..addHouseholdMember(name: '');
    commits.first.complete();
    expect(await one, 1);
    await pumpEventQueue();
    expect(rowNames(sent('commit').last), ['Guest 1']);
    commits.last.complete();
    expect(await two, 1);
    expect(left(), ['Guest 2, renamed', '']);
    expect(review.here, hasLength(2));
  });

  for (final check in [true, false]) {
    test('who was pressed behind a lost answer goes once it is '
        '${check ? 'checked' : 'left alone'}', () async {
      await pick();
      final [first, second, third] = [...review.entries];
      loseCommits();
      expect(await submission.add(first.id), 0);
      final behind = submission.add(second.id);
      review
        ..rename(first.id, 'Ignored edit')
        ..rename(third.id, 'Guest 2, renamed');
      expect(left(), ['Guest 0', 'Guest 1', 'Guest 2, renamed']);
      expect(submission.canRetry, isTrue);
      answer();
      if (check) {
        expect(await submission.retry(), 1);
      } else {
        await submission.dismissPending();
      }
      expect(await behind, 1);
      expect(rowNames(sent('commit').last), ['Guest 1']);
      expect(left(), [if (!check) 'Guest 0', 'Guest 2, renamed']);
      expect(review.here, hasLength(left().length));
      expect(submission.phase, PhoneImportSubmissionPhase.review);
    });
  }

  test('the lots behind a lost one go once it is settled', () async {
    await submission.initialize();
    for (var n = 0; n < 130; n++) {
      review.addHouseholdMember(name: 'Synthetic member $n');
    }
    loseCommits();
    final all = submission.add();
    await pumpEventQueue();
    expect(submission.canRetry, isTrue);
    expect(sent('commit'), hasLength(1));
    answer();
    expect(await submission.retry(), 100);
    expect(await all, 30);
    expect(review.entries, isEmpty);
  });

  test('someone refused can be changed while the rest still go', () async {
    await pick();
    final commit = Completer<void>();
    functions.respond = (name, call) async {
      if (name == 'getProgramWorkAccess') return _access();
      if (call['mode'] == 'commit') await commit.future;
      return _result(
        call,
        errors: [
          if (rowNames(call).indexOf('Guest 1') case final index
              when index >= 0)
            {'index': index, 'message': 'Synthetic conflict'},
        ],
      );
    };
    final all = submission.add();
    await pumpEventQueue();
    expect(review.here.single.issue, 'Synthetic conflict');
    review.rename(review.here.single.id, 'Guest 1, renamed');
    commit.complete();
    expect(await all, 2);
    expect(left(), ['Guest 1, renamed']);
  });

  test('a failure stays while the next person is added', () async {
    await pick();
    final [first, second, _] = [...review.entries];
    functions.respond = (name, call) async {
      if (name == 'getProgramWorkAccess') return _access();
      if (rowNames(call).contains('Guest 0')) {
        throw FirebaseFunctionsException(
          code: 'unavailable',
          message: 'Synthetic offline',
        );
      }
      return _result(call);
    };
    final one = submission.add(first.id);
    final two = submission.add(second.id);
    expect([await one, await two], [0, 1]);
    expect(submission.error, isNotNull);
    answer();
    expect(await submission.add(first.id), 1);
    expect(submission.error, isNull);
  });

  test(
    'an answer after leaving changes nothing here and keeps the lot',
    () async {
      await pick();
      final started = Completer<void>();
      final response = Completer<Object?>();
      late Map<String, Object?> payload;
      functions.respond = (name, call) async {
        if (name == 'getProgramWorkAccess') return _access();
        if (call['mode'] == 'preview') return _result(call);
        payload = call;
        started.complete();
        return response.future;
      };
      final pending = submission.add();
      await started.future;
      submission.dispose();
      response.complete(_result(payload));
      expect(await pending, 0);
      expect(left(), hasLength(3));
      expect(await store.load('client', 'wedding'), isNotNull);
      // Replace the already-disposed instance for normal teardown.
      review.dispose();
      submission = create();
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
