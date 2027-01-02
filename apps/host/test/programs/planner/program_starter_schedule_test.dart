import 'dart:async';

import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_fixtures.dart';

class _Workspace extends ProgramWorkspaceController {
  _Workspace(this.write);

  /// Writes the function with this name.
  final Future<void> Function(String name) write;

  @override
  Future<ProgramMutationResult> upsertFunction({
    required String programId,
    required String name,
    required DateTime startsAt,
    required DateTime endsAt,
    required String venueName,
    String? functionId,
    int? expectedRevision,
    String? venueNotes,
    String? status,
    ProgramFunctionDetails? details,
  }) async {
    await write(name);
    return ProgramMutationResult(
      entityId: name,
      revision: 1,
      alreadyApplied: false,
    );
  }
}

void main() {
  setUpAll(loadCatchTestFonts);

  final add = find.byKey(const ValueKey('host-programme-starter-add'));

  /// Opens the sheet, names the venue and presses Add. Answers what the page
  /// is told once the sheet has closed.
  Future<List<bool>> start(
    WidgetTester tester,
    Future<void> Function(String name) write,
  ) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final answers = <bool>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          programWorkspaceControllerProvider.overrideWith(
            () => _Workspace(write),
          ),
          errorLoggerProvider.overrideWithValue(ErrorLogger.silent()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: catchNoticeOverlayBuilder,
          home: CatchRoot(
            child: Builder(
              builder: (context) => CatchButton(
                label: 'Open',
                onPressed: () async => answers.add(
                  await addHostProgramStarterSchedule(
                    context,
                    program: plannerState.program!,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpFeatureUi(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-programme-starter-venue')),
        matching: find.byType(EditableText),
      ),
      'Lakeview Haveli',
    );
    await tester.pump();
    await tester.tap(add);
    await pumpFeatureUi(tester);
    return answers;
  }

  testWidgets('what was added is not added again after a failure', (
    tester,
  ) async {
    final written = <String>[];
    var offline = true;
    final answers = await start(tester, (name) async {
      if (offline && written.length == 2) throw StateError('offline');
      written.add(name);
    });
    expect(find.textContaining('2 of 5 functions were added.'), findsOneWidget);
    expect(find.text('Add 3 functions'), findsOneWidget);

    offline = false;
    await tester.tap(add);
    await pumpFeatureUi(tester);
    expect(written, hasLength(5));
    expect(written.toSet(), hasLength(5));
    expect(answers, [true]);
  });

  testWidgets('swiped away while it adds, the page hears about it only once '
      'all are in', (tester) async {
    final written = <String>[];
    final second = Completer<void>();
    final answers = await start(tester, (name) async {
      if (written.length == 1) await second.future;
      written.add(name);
    });
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await pumpFeatureUi(tester);
    expect(answers, isEmpty);

    second.complete();
    await pumpFeatureUi(tester);
    expect(written, hasLength(5));
    expect(answers, [true]);
  });
}
