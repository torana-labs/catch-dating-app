import 'dart:async';

import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_import_detach_controller.dart';
import 'package:catch_host_app/programs/planner/program_import_screen.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _programId = 'program-1';

void main() {
  testWidgets('typed names are checked, then added in one tap', (tester) async {
    final functions = _Functions();
    await _pump(tester, functions);
    await _type(tester, 'Asha Mehra\nKabir Rao, +919876500001');
    await tester.tap(find.text('Add 2 guests'));
    await pumpFeatureUi(tester);
    expect(functions.modes, ['preview', 'commit']);
    expect(
      [for (final row in functions.rows) (row as Map)['displayName']],
      ['Asha Mehra', 'Kabir Rao'],
    );
    expect(find.text('Back to the guests'), findsOneWidget);
  });

  testWidgets('no name can be typed while guests are being added', (
    tester,
  ) async {
    final answer = Completer<void>();
    final functions = _Functions()..answer = answer.future;
    await _pump(tester, functions);
    await _type(tester, 'Asha Mehra');
    await tester.tap(find.text('Add 1 guest'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    // The keyboard is gone, a tap does not bring it back, and nothing fades.
    await tester.tap(_names, warnIfMissed: false);
    await tester.pump();
    expect(tester.testTextInput.hasAnyClients, isFalse);
    expect(tester.widget<TextField>(_names).enabled, isTrue);
    answer.complete();
    await pumpFeatureUi(tester);
    expect(find.text('Back to the guests'), findsOneWidget);
  });

  testWidgets('a line that needs a change stops the add and says why', (
    tester,
  ) async {
    final functions = _Functions();
    await _pump(tester, functions);
    await _type(tester, 'Asha Mehra\nKabir Rao, 98765 00001');
    expect(find.byKey(const ValueKey('host-program-line-2')), findsOneWidget);
    await tester.tap(find.text('Add guests').hitTestable().first);
    await pumpFeatureUi(tester);
    expect(functions.modes, isEmpty);
  });

  testWidgets('a name the server refuses is shown and nobody is added', (
    tester,
  ) async {
    final functions = _Functions()..refuse = true;
    await _pump(tester, functions);
    await _type(tester, 'Asha Mehra');
    await tester.tap(find.text('Add 1 guest'));
    await pumpFeatureUi(tester);
    expect(functions.modes, ['preview']);
    expect(find.byKey(const ValueKey('host-program-line-1')), findsOneWidget);
  });
}

final _names = find.descendant(
  of: find.byKey(const ValueKey('host-program-guest-names')),
  matching: find.byType(TextField),
);

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(_names, text);
  await pumpFeatureUi(tester);
}

Future<void> _pump(WidgetTester tester, _Functions functions) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      firebaseFunctionsProvider.overrideWithValue(functions),
      hostProgramControllerProvider(
        _programId,
      ).overrideWithValue(const HostProgramState.loading()),
      hostProgramImportCanDetachProvider(_programId).overrideWithValue(false),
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
}

class _Functions extends Fake implements FirebaseFunctions {
  bool refuse = false;

  /// Holds the answers back until it completes.
  Future<void>? answer;
  final modes = <Object?>[];
  List<Object?> rows = const [];

  @override
  HttpsCallable httpsCallable(String name, {HttpsCallableOptions? options}) =>
      _Callable((payload) async {
        await answer;
        expect(name, 'importProgramManifest');
        final sent = payload! as Map;
        modes.add(sent['mode']);
        rows = sent['rows'] as List<Object?>;
        return {
          'mode': sent['mode'],
          'totalRows': rows.length,
          'guestsCreated': refuse ? 0 : rows.length,
          'guestsUpdated': 0,
          'legsCreated': 0,
          'legsUpdated': 0,
          'householdsCreated': 0,
          'partiesCreated': 0,
          'groupsCreated': 0,
          'rowErrors': [
            if (refuse) {'index': 0, 'message': 'Already on the list.'},
          ],
          'alreadyApplied': false,
        };
      });
}

class _Callable extends Fake implements HttpsCallable {
  _Callable(this.respond);

  final Future<Map<String, Object?>> Function(Object? payload) respond;

  @override
  Future<HttpsCallableResult<T>> call<T>([Object? parameters]) async =>
      _Result<T>(await respond(parameters) as T);
}

class _Result<T> extends Fake implements HttpsCallableResult<T> {
  _Result(this.data);

  @override
  final T data;
}
