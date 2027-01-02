import 'dart:async';

import 'package:catch_host_app/programs/planner/program_guest_commands.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_answers_sheet.dart';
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

import '../../support/programs/planner_fixtures.dart';

class _Workspace extends ProgramWorkspaceController {
  _Workspace(this.sent, this.first);

  final List<String> sent;
  final Completer<void> first;

  @override
  Future<ProgramMutationResult> recordFunctionRsvp({
    required String programId,
    required String functionId,
    required String guestId,
    required String rsvpStatus,
    int? partySize,
    bool allowUninvited = false,
  }) async {
    sent.add(rsvpStatus);
    if (sent.length == 1) await first.future;
    return const ProgramMutationResult(
      entityId: 'sangeet',
      revision: 2,
      alreadyApplied: false,
    );
  }
}

void main() {
  testWidgets('an answer that waited goes out after its sheet and page '
      'are closed', (tester) async {
    final sent = <String>[];
    final first = Completer<void>();
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          programWorkspaceControllerProvider.overrideWith(
            () => _Workspace(sent, first),
          ),
          errorLoggerProvider.overrideWithValue(ErrorLogger.silent()),
        ],
        child: ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, open, _) => !open
              ? const SizedBox.shrink()
              : MaterialApp(
                  theme: AppTheme.light,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: CatchRoot(
                    child: Builder(
                      builder: (context) => Center(
                        child: CatchButton(
                          label: 'Open',
                          onPressed: () => unawaited(
                            editHostProgramAnswers(
                              context,
                              programId: plannerProgramId,
                              guest: const ProgramGuestRow(
                                guestId: 'guest-1',
                                displayName: 'Kamla Mehra',
                                groupIds: [],
                                invitationStatus: 'invited',
                                rsvpStatus: 'pending',
                                revision: 1,
                              ),
                              answers: const [
                                HostProgramAnswer(
                                  functionId: 'sangeet',
                                  name: 'Sangeet',
                                  reply: HostProgramReply.noReply,
                                ),
                              ],
                            ),
                          ),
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
    for (final answer in ['coming', 'maybe']) {
      await tester.tap(
        find.byKey(ValueKey('host-programme-answer-sangeet-$answer')),
      );
      await tester.pump();
    }
    expect(sent, ['attending']);

    shown.value = false;
    await tester.pump();
    first.complete();
    await pumpFeatureUi(tester);
    expect(sent, ['attending', 'maybe']);
    expect(tester.takeException(), isNull);
  });
}
