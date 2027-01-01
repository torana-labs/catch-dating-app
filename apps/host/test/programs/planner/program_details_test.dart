import 'package:catch_host_app/programs/planner/program_details_body.dart';
import 'package:catch_host_app/programs/planner/program_details_screen.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_captures.dart';
import '../../support/programs/planner_fixtures.dart';

typedef _Sent = ({
  int revision,
  String? title,
  ({DateTime first, DateTime last, String timezone})? days,
  ({DateTime? day, String timezone})? replyBy,
  Map<String, Object?>? transport,
});

class _Workspace extends ProgramWorkspaceController {
  _Workspace(this.sent, this.failure);

  final List<_Sent> sent;
  final Object? Function() failure;

  @override
  Future<ProgramMutationResult> updateProgramSettings({
    required String programId,
    required int expectedRevision,
    String? title,
    ({DateTime first, DateTime last, String timezone})? days,
    ({DateTime? day, String timezone})? replyBy,
    Map<String, Object?>? transportSettings,
  }) async {
    sent.add((
      revision: expectedRevision,
      title: title,
      days: days,
      replyBy: replyBy,
      transport: transportSettings,
    ));
    if (failure() case final failure?) throw failure;
    return ProgramMutationResult(
      entityId: programId,
      revision: expectedRevision + 1,
      alreadyApplied: false,
    );
  }
}

void main() {
  setUpAll(loadCatchTestFonts);
  final title = find.descendant(
    of: find.byKey(const ValueKey('host-programme-details-title')),
    matching: find.byType(EditableText),
  );
  final save = find.byKey(const ValueKey('host-programme-details-save'));

  testWidgets('only what changed is saved, and a refusal keeps the draft', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <_Sent>[];
    Object? failure = FirebaseFunctionsException(
      code: 'aborted',
      message: 'Someone else changed this program.',
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/details'),
              child: const Text('Open details'),
            ),
          ),
        ),
        GoRoute(
          path: '/program/:programId',
          name: Routes.hostProgramWorkspaceScreen.name,
          builder: (_, _) => const SizedBox.shrink(),
        ),
        GoRoute(
          path: '/details',
          builder: (_, _) =>
              const HostProgramDetailsScreen(programId: plannerProgramId),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...plannerCaptureOverrides(),
          programWorkspaceControllerProvider.overrideWith(
            () => _Workspace(sent, () => failure),
          ),
          errorLoggerProvider.overrideWithValue(ErrorLogger.silent()),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.tap(find.text('Open details'));
    await pumpFeatureUi(tester);

    // Nothing has changed yet, so there is nothing to save.
    await tester.tap(save);
    await pumpFeatureUi(tester);
    expect(sent, isEmpty);

    await tester.enterText(title, 'Aditi weds Kabir');
    await pumpFeatureUi(tester);
    await tester.tap(save);
    await pumpFeatureUi(tester);
    expect(sent.single.title, 'Aditi weds Kabir');
    expect(sent.single.revision, plannerState.program!.revision);
    expect(sent.single.days, isNull);
    expect(sent.single.replyBy, isNull);
    expect(sent.single.transport, isNull);
    expect(find.text('Aditi weds Kabir'), findsOneWidget);

    // The reply-by date is cleared, then another is picked.
    CatchDateField replyBy() => tester.widget<CatchDateField>(
      find.byKey(const ValueKey('host-programme-details-reply')),
    );
    expect(replyBy().value, isNotNull);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('host-programme-details-reply')),
        matching: findByTooltip('Clear Reply by'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(replyBy().value, isNull);
    replyBy().onChanged!(
      DateTime(plannerNow.year, plannerNow.month, plannerNow.day),
    );
    await pumpFeatureUi(tester);

    failure = null;
    await tester.tap(save);
    await pumpUntilFound(tester, find.text('Open details'));
    expect(sent, hasLength(2));
    expect(sent.last.replyBy, (
      day: DateTime(plannerNow.year, plannerNow.month, plannerNow.day),
      timezone: plannerState.program!.timezone,
    ));
    expect(find.text('Open details'), findsOneWidget);
  });

  test('moving the first day past the last one takes it along', () {
    final draft = HostProgramDetailsDraft(
      title: 'Offsite',
      first: DateTime(2026, 12, 12),
      last: DateTime(2026, 12, 14),
      timezone: 'Asia/Kolkata',
      timing: null,
    );
    expect(draft.copyWith(first: DateTime(2026, 12, 13)).last.day, 14);
    // Seven in the evening in London is already the next day in India.
    expect(
      programLocalDay(DateTime.utc(2026, 12, 12, 19), 'Europe/London'),
      DateTime(2026, 12, 12),
    );
    final moved = draft.copyWith(first: DateTime(2026, 12, 20));
    expect(moved.last, DateTime(2026, 12, 20));
    expect(moved.sameAs(draft), isFalse);
    expect(draft.copyWith(title: ' Offsite ').sameAs(draft), isTrue);
    expect(draft.copyWith(title: ' ').titleReady, isFalse);

    // The reply-by date ends with the day where the program is.
    final asked = draft.withReplyBy(DateTime(2026, 11, 30));
    expect(asked.sameAs(draft), isFalse);
    expect(asked.copyWith(title: 'Retreat').replyBy, DateTime(2026, 11, 30));
    expect(asked.copyWith(timezone: 'Asia/Dubai').sameReplyBy(asked), isFalse);
    expect(draft.copyWith(timezone: 'Asia/Dubai').sameReplyBy(draft), isTrue);
    expect(asked.withReplyBy(null).sameAs(draft), isTrue);
  });
}
