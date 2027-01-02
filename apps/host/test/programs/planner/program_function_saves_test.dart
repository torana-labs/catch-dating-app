import 'dart:async';

import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_captures.dart';

class _Workspace extends ProgramWorkspaceController {
  _Workspace(this.sent, this.answers);

  final List<(String, int)> sent;
  final List<Completer<void>> answers;

  Future<ProgramMutationResult> _write(String what, int revision) async {
    sent.add((what, revision));
    final answer = Completer<void>();
    answers.add(answer);
    await answer.future;
    return ProgramMutationResult(
      entityId: 'sangeet',
      revision: revision + 1,
      alreadyApplied: false,
    );
  }

  @override
  Future<ProgramMutationResult> applyFunctionInvitations({
    required String programId,
    required String functionId,
    required int expectedRevision,
    required String invitationMode,
    List<String>? selectedGuestIds,
  }) => _write(invitationMode, expectedRevision);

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
  }) => _write(status!, expectedRevision!);
}

void main() {
  testWidgets('each change to a function goes after the one before it, from '
      'what that one left', (tester) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <(String, int)>[];
    final answers = <Completer<void>>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...plannerCaptureOverrides(),
          programWorkspaceControllerProvider.overrideWith(
            () => _Workspace(sent, answers),
          ),
          errorLoggerProvider.overrideWithValue(ErrorLogger.silent()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: plannerFunctionCapture(),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    Finder row(String name) =>
        find.byKey(ValueKey<String>('host-programme-invitation-$name'));
    bool picked(String name) =>
        tester.widget<CatchChoiceRow>(row(name)).selected;
    final first = picked('everyone') ? 'handPicked' : 'everyone';
    final second = first == 'everyone' ? 'handPicked' : 'everyone';

    await tester.tap(row(first));
    await tester.pump();
    expect(picked(first), isTrue);
    await tester.tap(row(second));
    await tester.pump();
    expect(picked(second), isTrue);
    expect(sent, hasLength(1), reason: 'one save at a time');

    answers[0].complete();
    await pumpFeatureUi(tester);
    expect(sent, hasLength(2));
    expect(sent[1].$2, sent[0].$2 + 1);

    await tester.tap(
      find.byKey(const ValueKey('host-programme-function-cancel')),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Cancel it'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    expect(sent, hasLength(2), reason: 'canceling waits its turn');
    answers[1].complete();
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    expect(sent.last, ('cancelled', sent[0].$2 + 2));
    answers[2].complete();
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
  });
}
