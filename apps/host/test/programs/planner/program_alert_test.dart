import 'package:catch_host_app/programs/planner/program_alert_screen.dart';
import 'package:catch_host_app/programs/planner/program_message_screen.dart';
import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_captures.dart';
import '../../support/programs/planner_fixtures.dart';

typedef _Saved = ({String id, ProgramStaffAlert alert, bool turnOn});

/// Records each save and refuses it, so the page stays open.
class _Refusing extends HostProgramPlannerCommands {
  _Refusing(this.saved);

  final List<_Saved> saved;

  @override
  String newMessageId() => 'alert-1';

  @override
  Future<String> saveAlert({
    required String programId,
    required String momentId,
    required String name,
    required ProgramStaffAlert alert,
    required bool turnOn,
  }) async {
    saved.add((id: momentId, alert: alert, turnOn: turnOn));
    throw StateError('not saved');
  }
}

final _on = ProgramPlannedMessages(
  messages: [
    ProgramPlannedMessage(
      momentId: 'late',
      name: 'Late arrivals',
      revision: 1,
      anchorKind: ProgramMessageAnchorKind.date,
      anchorId: null,
      state: ProgramMessageState.on,
      sentCount: 0,
      nextRunAt: null,
      scheduledAt: null,
      offsetMinutes: null,
      audience: null,
      audienceFunctionId: null,
      template: null,
      alert: ProgramStaffAlert.lateArrival(title: 'A guest is here'),
    ),
  ],
);

Future<List<_Saved>> _pump(WidgetTester tester, Widget home) async {
  final saved = <_Saved>[];
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        ...plannerCaptureOverrides(messages: _on),
        hostProgramPlannerCommandsProvider.overrideWith(() => _Refusing(saved)),
        errorLoggerProvider.overrideWithValue(ErrorLogger.silent()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return saved;
}

void main() {
  testWidgets('the ready-made alert starts as a warning to the door', (
    tester,
  ) async {
    final saved = await _pump(
      tester,
      const HostProgramAlertScreen(programId: plannerProgramId),
    );
    expect(find.textContaining('Staff: Door'), findsOneWidget);
    expect(find.text('Turn off'), findsNothing);
    await tester.tap(find.text('Turn on'));
    await pumpFeatureUi(tester);
    expect(saved.single.id, 'alert-1');
    expect(saved.single.turnOn, isTrue);
    expect(saved.single.alert.level, ProgramAlertLevel.warning);
    expect(saved.single.alert.duty, 'functionCheckIn');
    expect(find.text('The alert wasn’t saved. Try again.'), findsOneWidget);
  });

  testWidgets('an alert that is on can be changed or turned off', (
    tester,
  ) async {
    final saved = await _pump(
      tester,
      const HostProgramAlertScreen(
        programId: plannerProgramId,
        momentId: 'late',
      ),
    );
    await tester.tap(find.text('Urgent'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Save'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Turn off'));
    await pumpFeatureUi(tester);
    expect(saved.map((save) => (save.id, save.turnOn)), [
      ('late', true),
      ('late', false),
    ]);
    expect(saved.first.alert.level, ProgramAlertLevel.urgent);
  });

  testWidgets('an alert this program does not have cannot be saved', (
    tester,
  ) async {
    await _pump(
      tester,
      const HostProgramAlertScreen(
        programId: plannerProgramId,
        momentId: 'elsewhere',
      ),
    );
    expect(find.text('Alert not found'), findsOneWidget);
    expect(find.text('Turn on'), findsNothing);
  });

  testWidgets('an alert never opens as a message to guests', (tester) async {
    await _pump(
      tester,
      const HostProgramMessageScreen(
        programId: plannerProgramId,
        momentId: 'late',
      ),
    );
    expect(find.text('Message not found'), findsOneWidget);
    expect(find.text('Approve and schedule'), findsNothing);
  });
}
