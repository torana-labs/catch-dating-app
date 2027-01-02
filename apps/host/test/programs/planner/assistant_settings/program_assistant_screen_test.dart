import 'dart:async';

import 'package:catch_host_app/programs/planner/assistant_settings/program_assistant_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_read_snapshots.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/programs/planner_captures.dart';
import '../../../support/programs/planner_fixtures.dart';

typedef _Save = ({Map<Object?, Object?> sent, Completer<Object?> answer});

void main() {
  setUpAll(loadCatchTestFonts);

  Finder topic(String name) =>
      find.byKey(ValueKey<String>('host-programme-assistant-topic-$name'));
  bool on(WidgetTester tester, String name) =>
      tester.widget<CatchSettingRow>(topic(name)).value!;

  Future<List<_Save>> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final saves = <_Save>[];
    final commands = ProgramWorkRepository(
      _Functions((payload) {
        final save = (
          sent: payload! as Map<Object?, Object?>,
          answer: Completer<Object?>(),
        );
        saves.add(save);
        return save.answer.future;
      }),
      SharedPreferencesProgramReadSnapshotStore(),
      () => 'meher',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...plannerCaptureOverrides(),
          programInboxCommandsProvider.overrideWithValue(commands),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HostProgramAssistantScreen(programId: plannerProgramId),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    return saves;
  }

  Map<String, Object?> answer(int revision) => {
    'programId': plannerProgramId,
    'enabled': true,
    'languages': ['en', 'hi'],
    'replyWithin': 'sameDay',
    'escalationStaffUids': <String>[],
    'neverDoes': <String>[],
    'answerTopics': <String>[],
    'attachmentReads': <String>[],
    'staff': <Object?>[],
    'tone': 'warm',
    'dailyTokenBudget': 200000,
    'revision': revision,
  };

  testWidgets('quick taps all count, one save after another', (tester) async {
    final saves = await open(tester);
    await tester.tap(topic('rsvp'));
    await tester.pump();
    await tester.tap(topic('venues'));
    await tester.pump();
    expect(on(tester, 'rsvp'), isTrue);
    expect(on(tester, 'venues'), isTrue);
    expect(saves, hasLength(1));
    expect(saves.single.sent['expectedRevision'], 4);

    saves.single.answer.complete(answer(5));
    await pumpFeatureUi(tester);
    expect(saves, hasLength(2));
    expect(saves.last.sent['expectedRevision'], 5);
    expect(
      saves.last.sent['answerTopics'],
      containsAll(<String>['rsvp', 'venues']),
    );
    saves.last.answer.complete(answer(6));
    await pumpFeatureUi(tester);
    // The read has not caught up yet, and the switches stay where they are.
    expect(on(tester, 'rsvp'), isTrue);
    expect(on(tester, 'venues'), isTrue);
  });

  testWidgets('a change that fails goes back and says so', (tester) async {
    final saves = await open(tester);
    await tester.tap(topic('rsvp'));
    await tester.pump();
    saves.single.answer.completeError(
      FirebaseFunctionsException(code: 'unavailable', message: 'offline'),
    );
    await pumpFeatureUi(tester);
    expect(on(tester, 'rsvp'), isFalse);
    expect(find.text('That setting wasn’t saved. Try again.'), findsOneWidget);
  });
}

class _Functions extends Fake implements FirebaseFunctions {
  _Functions(this.respond);

  final Future<Object?> Function(Object? payload) respond;

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Callable(respond);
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
