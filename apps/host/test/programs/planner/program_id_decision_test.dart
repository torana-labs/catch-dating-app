import 'dart:async';

import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/domain/program_id_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_captures.dart';
import '../../support/programs/planner_fixtures.dart';

// A decision about a guest's ID takes a moment, and the host may open somebody
// else meanwhile: its spinner and its failure stay with the guest it is about.

void main() {
  setUpAll(loadCatchTestFonts);

  CatchButtonStatus statusOf(WidgetTester tester, String key) =>
      tester.widget<CatchButton>(find.byKey(ValueKey<String>(key))).status;

  testWidgets('a decision that fails is said about its own guest', (
    tester,
  ) async {
    final commands = _Commands();
    tester.view.physicalSize = plannerDesktopSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...plannerCaptureOverrides(),
          hostProgramPlannerCommandsProvider.overrideWith(() => commands),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: plannerIdTrackerCapture(),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    const accept = ValueKey<String>('host-programme-id-accept');
    const failed = ValueKey<String>('host-programme-id-failed');
    const failedInList = ValueKey<String>('host-programme-id-failed-kamla');
    await tester.tap(find.byKey(accept));
    await tester.pump();
    expect(
      statusOf(tester, 'host-programme-id-accept'),
      CatchButtonStatus.loading,
    );
    expect(statusOf(tester, 'host-programme-id-ask'), CatchButtonStatus.idle);
    await tester.tap(find.byKey(const ValueKey('host-programme-id-ask')));
    expect(commands.decided, [('kamla', ProgramGuestIdDecision.accept)]);

    // Somebody else's page knows nothing about it.
    final other = find.byKey(const ValueKey('host-programme-id-james'));
    await tester.ensureVisible(other);
    await tester.tap(other);
    await tester.pump();
    expect(
      statusOf(tester, 'host-programme-id-accept'),
      CatchButtonStatus.idle,
    );
    commands.answer.completeError(StateError('refused'));
    await pumpFeatureUi(tester);
    expect(find.byKey(failed), findsNothing);
    expect(find.byKey(failedInList), findsOneWidget);

    // Back with the guest, it stands above the two buttons, which work again.
    final row = find.byKey(const ValueKey('host-programme-id-kamla'));
    await tester.ensureVisible(row);
    await tester.tap(row);
    await pumpFeatureUi(tester);
    expect(find.byKey(failedInList), findsNothing);
    expect(find.byKey(failed), findsOneWidget);
    commands.answer = Completer()..complete();
    await tester.tap(find.byKey(accept));
    await pumpFeatureUi(tester);
    expect(find.byKey(failed), findsNothing);
    expect(commands.decided, hasLength(2));
  });
}

class _Commands extends HostProgramPlannerCommands {
  final decided = <(String, ProgramGuestIdDecision)>[];
  var answer = Completer<void>();

  @override
  Future<ProgramGuestIdResult> decideGuestId({
    required String programId,
    required ProgramIdTrackerRow row,
    required ProgramGuestIdDecision decision,
    required String requestId,
  }) async {
    decided.add((row.guestId, decision));
    await answer.future;
    return const ProgramGuestIdResult(
      status: ProgramGuestIdStatus.accepted,
      revision: 3,
    );
  }
}
