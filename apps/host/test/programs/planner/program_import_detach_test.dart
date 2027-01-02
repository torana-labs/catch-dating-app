import 'dart:convert';
import 'dart:typed_data';

import 'package:catch_audience/data/host_roster_file_service.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_import_detach_controller.dart';
import 'package:catch_host_app/programs/planner/program_import_screen.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_access_repository.dart';
import 'package:catch_programmes/domain/program_access_view.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _programId = 'program-1';
const _blocked = 'Remove this journey from its old party before moving it.';

void main() {
  group('who may detach', () {
    final now = DateTime(2030, 1, 10, 9);

    ProgramAccessView view({
      ProgramActorRole role = ProgramActorRole.staff,
      Map<String, DateTime> duties = const {},
    }) => ProgramAccessView(
      programId: _programId,
      uid: 'planner-1',
      role: role,
      isActive: true,
      activeFrom: DateTime(2030),
      expiresAt: null,
      revision: 1,
      duties: duties,
    );

    Future<bool> canDetach(ProgramAccessView? access) async {
      final container = ProviderContainer(
        overrides: [
          programAccessStateProvider(_programId).overrideWith(
            (ref) => Stream.value(
              ProgramAccessState(
                programId: _programId,
                view: access,
                epoch: 1,
                evaluatedAt: now,
                liveKeys: const {},
                denial: null,
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        hostProgramImportCanDetachProvider(_programId),
        (_, _) {},
      );
      addTearDown(subscription.close);
      await container.read(programAccessStateProvider(_programId).future);
      return container.read(hostProgramImportCanDetachProvider(_programId));
    }

    test(
      'the coordinator and the owner may; guest relations may not',
      () async {
        final later = DateTime(2030, 2);
        expect(
          await canDetach(view(duties: {'programCoordinator': later})),
          isTrue,
        );
        expect(await canDetach(view(role: ProgramActorRole.manager)), isTrue);
        expect(
          await canDetach(view(duties: {'guestRelations': later})),
          isFalse,
        );
        expect(await canDetach(null), isFalse);
      },
    );
  });

  group('guest list check', () {
    testWidgets('a party-blocked row detaches after confirming, then the '
        'list is checked again', (tester) async {
      final functions = _Functions();
      await _pumpScreen(tester, functions, canDetach: true);
      await _check(tester);

      expect(find.text(_blocked), findsOneWidget);
      expect(find.text('Guest name is required.'), findsOneWidget);
      // Only the party-blocked row offers the action.
      expect(find.text('Take out of their group'), findsOneWidget);

      await tester.tap(find.text('Take out of their group'));
      await pumpFeatureUi(tester);
      expect(find.text('Take them out of their group?'), findsOneWidget);
      expect(find.text('Take out of their group'), findsNothing);

      await tester.tap(find.text('Keep together'));
      await pumpFeatureUi(tester);
      expect(find.text('Take them out of their group?'), findsNothing);
      expect(functions.detachPayloads, isEmpty);

      await tester.tap(find.text('Take out of their group'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Take them out'));
      await pumpFeatureUi(tester);

      expect(functions.detachPayloads, [
        {'programId': _programId, 'legId': 'leg-1', 'expectedRevision': 4},
      ]);
      expect(functions.previews, 2);
      expect(find.text(_blocked), findsNothing);
      expect(find.text('Take them out of their group?'), findsNothing);
    });

    testWidgets('a failed detach shows the error and keeps the question', (
      tester,
    ) async {
      final functions = _Functions()..detachFails = true;
      final container = await _pumpScreen(tester, functions, canDetach: true);
      await _check(tester);
      await tester.tap(find.text('Take out of their group'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Take them out'));
      await pumpFeatureUi(tester);

      expect(functions.detachPayloads, hasLength(1));
      expect(functions.previews, 1);
      expect(find.text('Take them out of their group?'), findsOneWidget);
      await pumpFeatureUiFor(tester, const Duration(seconds: 20));
      expect(_danger, findsOneWidget);
      expect(container.read(catchNoticeControllerProvider).notices, isEmpty);
    });

    testWidgets('without the coordinator duty the row only explains', (
      tester,
    ) async {
      final functions = _Functions();
      await _pumpScreen(tester, functions, canDetach: false);
      await _check(tester);
      expect(find.text(_blocked), findsOneWidget);
      expect(find.text('Take out of their group'), findsNothing);
    });
  });

  group('guests another list described differently', () {
    testWidgets('one answer settles the guest and the section goes', (
      tester,
    ) async {
      final functions = _Functions()..differing = true;
      await _pumpScreen(tester, functions, canDetach: true);
      expect(find.text('1 guest needs your answer'), findsOneWidget);
      expect(find.text('Phone'), findsOneWidget);

      await tester.tap(find.text('Rohan Mehta'));
      await pumpFeatureUi(tester);
      expect(find.text('+91 99000 01111'), findsOneWidget);
      expect(find.textContaining('In use · Typed in'), findsOneWidget);
      await tester.tap(find.text('+91 99000 02222'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await pumpFeatureUi(tester);

      expect(functions.settled, [
        {
          'programId': _programId,
          'guestId': 'guest-1',
          'expectedRevision': 3,
          'displayName': 'Rohan Mehta',
          'fieldChoices': {'phoneE164': 'fact-list'},
        },
      ]);
      expect(find.text('Which details are right?'), findsNothing);
      expect(find.text('1 guest needs your answer'), findsNothing);
    });

    testWidgets('answers that did not save stay open to try again', (
      tester,
    ) async {
      final functions = _Functions()
        ..differing = true
        ..settleFails = true;
      final container = await _pumpScreen(tester, functions, canDetach: true);
      await tester.tap(find.text('Rohan Mehta'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('+91 99000 02222'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await pumpFeatureUi(tester);

      expect(find.text('+91 99000 02222'), findsOneWidget);
      await pumpFeatureUiFor(tester, const Duration(seconds: 20));
      expect(_danger, findsOneWidget);
      expect(container.read(catchNoticeControllerProvider).notices, isEmpty);

      functions.settleFails = false;
      await tester.tap(find.text('Save'));
      await pumpFeatureUi(tester);
      expect(functions.settled, hasLength(2));
      expect(functions.settled.toSet().toString(), contains('fact-list'));
      expect(find.text('1 guest needs your answer'), findsNothing);
    });

    testWidgets('while a file is being matched its own rows come first', (
      tester,
    ) async {
      final functions = _Functions()..differing = true;
      await _pumpScreen(tester, functions, canDetach: true);
      await _check(tester);
      expect(find.text('1 guest needs your answer'), findsNothing);
    });

    testWidgets('someone who cannot settle them is not asked', (tester) async {
      final functions = _Functions()..differing = true;
      await _pumpScreen(tester, functions, canDetach: false);
      expect(find.text('1 guest needs your answer'), findsNothing);
      expect(functions.differenceReads, 0);
    });
  });
}

Future<ProviderContainer> _pumpScreen(
  WidgetTester tester,
  _Functions functions, {
  required bool canDetach,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      firebaseFunctionsProvider.overrideWithValue(functions),
      hostRosterFileServiceProvider.overrideWithValue(_RosterFile()),
      hostProgramControllerProvider(
        _programId,
      ).overrideWithValue(const HostProgramState.loading()),
      hostProgramImportCanDetachProvider(
        _programId,
      ).overrideWithValue(canDetach),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HostProgramImportScreen(programId: _programId),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return container;
}

/// Picks the file and runs the check.
Future<void> _check(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('host-programme-import-file')));
  await pumpFeatureUi(tester);
  await tester.tap(find.text('Check the list'));
  await pumpFeatureUi(tester);
}

class _RosterFile implements HostRosterFileService {
  @override
  Future<PickedHostRosterFile?> pickRosterFile() async => PickedHostRosterFile(
    name: 'guests.csv',
    bytes: Uint8List.fromList(
      utf8.encode('Name,Phone\nRohan Mehta,+919900001111\n,+919900002222\n'),
    ),
  );
}

/// What went wrong, on the page or in its sheet.
final _danger = find.byWidgetPredicate(
  (widget) =>
      widget is CatchNotice && widget.notice.tone == CatchNoticeTone.danger,
);

/// The callables the screen runs: the guest list check, blocked by a party
/// until the journey is detached, the detach itself, and the guests whose
/// details differ with the save that settles them.
class _Functions extends Fake implements FirebaseFunctions {
  bool detachFails = false;
  bool detached = false;
  int previews = 0;
  final detachPayloads = <Object?>[];
  bool differing = false;
  int differenceReads = 0;
  bool settleFails = false;
  final settled = <Object?>[];

  @override
  HttpsCallable httpsCallable(
    String name, {
    HttpsCallableOptions? options,
  }) => _Callable((payload) {
    if (name == 'detachProgramTravelLeg') {
      detachPayloads.add(payload);
      if (detachFails) {
        throw FirebaseFunctionsException(
          code: 'aborted',
          message: 'Record changed since you loaded it.',
        );
      }
      detached = true;
      return {'entityId': 'leg-1', 'revision': 5, 'alreadyApplied': false};
    }
    if (name == 'listProgramGuestDifferences') {
      differenceReads += 1;
      Map<String, Object?> option(String id, String phone, bool current) => {
        'assertionId': id,
        'value': phone,
        'source': current ? 'manualEntry' : 'manifestRow',
        'observedAtMillis': 1000,
        'current': current,
      };
      return {
        'programId': _programId,
        'guests': [
          if (differing)
            {
              'guestId': 'guest-1',
              'displayName': 'Rohan Mehta',
              'revision': 3,
              'fields': [
                {
                  'fieldKey': 'phoneE164',
                  'options': [
                    option('fact-typed', '+919900001111', true),
                    option('fact-list', '+919900002222', false),
                  ],
                },
              ],
            },
        ],
        'truncated': false,
      };
    }
    if (name == 'upsertProgramGuest') {
      settled.add(payload);
      if (settleFails) {
        throw FirebaseFunctionsException(
          code: 'aborted',
          message: 'Record changed since you loaded it.',
        );
      }
      differing = false;
      return {'entityId': 'guest-1', 'revision': 4, 'alreadyApplied': false};
    }
    expect(name, 'importProgramManifest');
    previews += 1;
    return {
      'mode': 'preview',
      'totalRows': 2,
      'guestsCreated': 0,
      'guestsUpdated': 1,
      'legsCreated': 0,
      'legsUpdated': 0,
      'householdsCreated': 0,
      'partiesCreated': 0,
      'groupsCreated': 0,
      'rowErrors': [
        if (!detached)
          {
            'index': 0,
            'message': _blocked,
            'partyJourney': {'legId': 'leg-1', 'revision': 4},
          },
        {'index': 1, 'message': 'Guest name is required.'},
      ],
      'alreadyApplied': false,
    };
  });
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.respond);

  final Object? Function(Object?) respond;

  @override
  Future<HttpsCallableResult<T>> call<T>([dynamic parameters]) async =>
      _Result(respond(parameters) as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}
