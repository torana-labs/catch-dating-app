import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_captures.dart';
import '../../support/programs/planner_fixtures.dart';

void main() {
  testWidgets('the starter schedule saves every function, not just the first', (
    tester,
  ) async {
    final server = _Server();
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        ...plannerCaptureOverrides(),
        programSetupRepositoryProvider.overrideWithValue(server),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CatchRoot(
            child: Builder(
              builder: (context) => CatchScreen(
                body: CatchButton(
                  label: 'Open',
                  onPressed: () => addHostProgramStarterSchedule(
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
    await tester.tap(find.byKey(const ValueKey('host-programme-starter-add')));
    await pumpFeatureUi(tester);

    expect(server.saved, [
      'Mehendi',
      'Sangeet',
      'Haldi',
      'Ceremony',
      'Reception',
    ]);
  });
}

class _Server extends Fake implements ProgramSetupRepository {
  final saved = <String>[];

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
    // A real save takes a moment, which is when the controller used to go.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    saved.add(name);
    return ProgramMutationResult(
      entityId: name,
      revision: 1,
      alreadyApplied: false,
    );
  }
}
