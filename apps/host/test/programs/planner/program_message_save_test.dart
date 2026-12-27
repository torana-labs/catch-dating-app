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

/// Hands out a new id each time it is asked, and refuses every save.
class _Refusing extends HostProgramPlannerCommands {
  _Refusing(this.saved);

  final List<String> saved;
  var _ids = 0;

  @override
  String newMessageId() => 'message-${++_ids}';

  @override
  Future<String> saveMessage({
    required String programId,
    required String senderConnectionId,
    required ProgramMessageDraft draft,
    required String momentId,
    bool approve = false,
  }) async {
    saved.add(momentId);
    throw StateError('saved, then not approved');
  }
}

Future<void> _pump(
  WidgetTester tester,
  List<String> saved, {
  String? momentId,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        ...plannerCaptureOverrides(),
        hostProgramPlannerCommandsProvider.overrideWith(() => _Refusing(saved)),
        errorLoggerProvider.overrideWithValue(ErrorLogger.silent()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: HostProgramMessageScreen(
          programId: plannerProgramId,
          momentId: momentId,
          functionId: 'sangeet',
          template: ProgramMessageTemplate.functionStarting,
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

Future<List<String>> _saveTwice(WidgetTester tester, {String? momentId}) async {
  final saved = <String>[];
  await _pump(tester, saved, momentId: momentId);
  for (var tries = 0; tries < 2; tries++) {
    await tester.tap(find.text('Approve and schedule'));
    await pumpFeatureUi(tester);
  }
  return saved;
}

void main() {
  testWidgets('trying again finishes the same new message', (tester) async {
    expect(await _saveTwice(tester), ['message-1', 'message-1']);
  });

  testWidgets('an existing message keeps its own id', (tester) async {
    expect(await _saveTwice(tester, momentId: 'sangeet-reminder'), [
      'sangeet-reminder',
      'sangeet-reminder',
    ]);
  });

  testWidgets('a message this program does not have cannot be saved', (
    tester,
  ) async {
    await _pump(tester, <String>[], momentId: 'elsewhere');
    expect(find.text('Message not found'), findsOneWidget);
    expect(find.text('Approve and schedule'), findsNothing);
    expect(find.text('Save draft'), findsNothing);
  });
}
