import 'dart:async';

import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_screen.dart';
import 'package:catch_host_app/programs/planner/programs_home_screen.dart';
import 'package:catch_host_app/programs/programs/presentation/program_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_entitlement_repository.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/hosts/programs/planner_captures.dart';
import '../../../support/hosts/programs/planner_fixtures.dart';

// Restoring an archived program from the planner home, and canceling a
// staff invite from the notice that says it was sent.

OrganizerProgramListRow _archived(
  String id,
  String title, {
  bool mine = true,
  int daysLeft = 20,
}) => OrganizerProgramListRow(
  programId: id,
  title: title,
  kind: 'wedding',
  status: 'archived',
  timezone: 'Asia/Kolkata',
  revision: 7,
  startsAt: DateTime(2026, 9, 12),
  endsAt: DateTime(2026, 9, 14),
  canUnarchive: mine,
  archivedAt: plannerNow.subtract(const Duration(days: 40)),
  anonymizeAt: plannerNow.add(Duration(days: daysLeft)),
);

class _Writes {
  Completer<void>? gate;
  Object? failure;
  var inviteUsed = false;
  final restored = <(String, int)>[];
  final canceled = <(String, String)>[];

  Future<ProgramMutationResult> answer(
    String id, {
    bool already = false,
  }) async {
    if (gate case final gate?) await gate.future;
    if (failure case final failure?) throw failure;
    return ProgramMutationResult(
      entityId: id,
      revision: 8,
      alreadyApplied: already,
    );
  }
}

class _Workspace extends ProgramWorkspaceController {
  _Workspace(this.writes);

  final _Writes writes;

  @override
  Future<ProgramMutationResult> unarchiveProgram({
    required String programId,
    required int expectedRevision,
  }) {
    writes.restored.add((programId, expectedRevision));
    return writes.answer(programId);
  }

  @override
  Future<ProgramMutationResult> inviteStaff({
    required String programId,
    required String phoneNumber,
    required String displayName,
    required List<ProgramDutyAssignment> duties,
    required DateTime expiresAt,
  }) async => const ProgramMutationResult(
    entityId: 'invite-1',
    revision: 1,
    alreadyApplied: false,
  );

  @override
  Future<ProgramMutationResult> cancelStaffInvite({
    required String programId,
    required String inviteId,
  }) {
    writes.canceled.add((programId, inviteId));
    return writes.answer(inviteId, already: writes.inviteUsed);
  }
}

Future<_Writes> _pump(
  WidgetTester tester,
  Widget home, {
  List<OrganizerProgramListRow>? rows,
  Size size = const Size(390, 2400),
  double textScale = 1,
}) async {
  final writes = _Writes();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        ...plannerCaptureOverrides(),
        if (rows != null)
          organizerProgramRowsStreamProvider(
            'restore-organizer',
          ).overrideWith((ref) => Stream.value(rows)),
        organizerEntitlementProvider(
          'restore-organizer',
        ).overrideWithValue(const AsyncLoading()),
        programWorkspaceControllerProvider.overrideWith(
          () => _Workspace(writes),
        ),
        errorLoggerProvider.overrideWithValue(ErrorLogger.silent()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: catchNoticeOverlayBuilder,
        home: home,
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return writes;
}

Future<_Writes> _pumpHome(
  WidgetTester tester,
  List<OrganizerProgramListRow> rows, {
  Size size = const Size(390, 2400),
  double textScale = 1,
}) => _pump(
  tester,
  const HostProgramsHomeScreen(organizerId: 'restore-organizer'),
  rows: rows,
  size: size,
  textScale: textScale,
);

/// Sends one invite from the team view and leaves its notice showing.
Future<_Writes> _invite(WidgetTester tester) async {
  final writes = await _pump(
    tester,
    const HostProgramScreen(
      programId: plannerProgramId,
      view: HostProgramView.team,
    ),
    size: const Size(390, 1200),
  );
  await tester.tap(find.byKey(const ValueKey('host-programme-team-invite')));
  await pumpFeatureUi(tester);
  for (final (key, text) in [
    ('host-programme-invite-name', 'Dev Patel'),
    ('host-programme-invite-phone', '+919800000003'),
  ]) {
    await tester.enterText(
      find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(EditableText),
      ),
      text,
    );
  }
  await tester.pump();
  await tester.tap(find.byKey(const ValueKey('host-programme-invite-send')));
  await pumpFeatureUi(tester);
  expect(find.text('Dev Patel is invited'), findsOneWidget);
  return writes;
}

Future<void> _tapTwice(WidgetTester tester, Finder button) async {
  final at = tester.getCenter(button);
  await tester.tapAt(at);
  await tester.tapAt(at);
  await tester.pump();
  await tester.tapAt(at);
  await tester.pump();
}

void main() {
  setUpAll(loadCatchTestFonts);

  group('Restore', () {
    final mine = _archived('asha-vir', 'Asha and Vir’s wedding');
    final restore = find.text('Restore');

    testWidgets('brings back an archived program, once', (tester) async {
      final writes = await _pumpHome(tester, [mine]);
      expect(find.text('Archived'), findsOneWidget);
      expect(find.textContaining('Restore by '), findsOneWidget);

      writes.gate = Completer();
      await _tapTwice(tester, restore);
      expect(writes.restored, [('asha-vir', 7)]);
      writes.gate!.complete();
      await pumpFeatureUi(tester);
      expect(find.text('Asha and Vir’s wedding is restored'), findsOneWidget);
    });

    testWidgets('a refusal says so and Restore can be tried again', (
      tester,
    ) async {
      final writes = await _pumpHome(tester, [mine]);
      writes.failure = FirebaseFunctionsException(
        code: 'failed-precondition',
        message: 'This program can no longer be restored.',
      );
      await tester.tap(restore);
      await pumpFeatureUi(tester);
      expect(
        find.text('This program can no longer be restored.'),
        findsOneWidget,
      );
      await tester.tap(restore);
      await pumpFeatureUi(tester);
      expect(writes.restored, hasLength(2));
    });

    testWidgets('only its creator sees Restore, and only while it can work', (
      tester,
    ) async {
      await _pumpHome(tester, [
        _archived('theirs', 'Mira and Jay’s wedding', mine: false),
        _archived('late', 'Tara and Om’s wedding', daysLeft: -1),
      ]);
      expect(find.text('Mira and Jay’s wedding'), findsOneWidget);
      expect(find.text('Tara and Om’s wedding'), findsOneWidget);
      expect(restore, findsNothing);
      expect(find.textContaining('Restore by '), findsNothing);
    });

    testWidgets('fits 320 wide at twice the text size', (tester) async {
      final writes = await _pumpHome(
        tester,
        [mine],
        size: const Size(320, 2400),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(restore);
      await pumpFeatureUi(tester);
      expect(writes.restored, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  });

  group('Cancel invite', () {
    final cancel = find.text('Cancel invite');

    testWidgets('cancels the invite just sent, once', (tester) async {
      final writes = await _invite(tester);
      writes.gate = Completer();
      await _tapTwice(tester, cancel);
      expect(cancel, findsNothing);
      writes.gate!.complete();
      await pumpFeatureUi(tester);
      expect(writes.canceled, [(plannerProgramId, 'invite-1')]);
      expect(find.text('Dev Patel’s invite is canceled'), findsOneWidget);
    });

    testWidgets('an invite already accepted is not called canceled', (
      tester,
    ) async {
      final writes = await _invite(tester);
      writes.inviteUsed = true;
      await tester.tap(cancel);
      await pumpFeatureUi(tester);
      expect(
        find.text('Dev Patel’s invite was already used or canceled'),
        findsOneWidget,
      );
    });

    testWidgets('a refusal says so', (tester) async {
      final writes = await _invite(tester);
      writes.failure = FirebaseFunctionsException(
        code: 'permission-denied',
        message: 'denied',
      );
      await tester.tap(cancel);
      await pumpFeatureUi(tester);
      expect(writes.canceled, hasLength(1));
      expect(find.text('Dev Patel’s invite is canceled'), findsNothing);
      // The reason shows now, not once the invited notice has timed out.
      expect(find.text('Dev Patel is invited'), findsNothing);
      expect(find.byType(CatchNotice), findsOneWidget);
    });

    testWidgets('can be tried again after a refusal, from another page, 320 '
        'wide at twice the text size', (tester) async {
      final writes = await _invite(tester);
      writes.failure = StateError('offline');
      await tester.tap(cancel);
      await pumpFeatureUi(tester);
      writes.failure = null;

      Navigator.of(
        tester.element(find.byType(HostProgramScreen)),
      ).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const SizedBox()),
        (_) => false,
      );
      await pumpFeatureUi(tester);
      tester.view.physicalSize = const Size(320, 1200);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await pumpFeatureUi(tester);
      // The refusal goes first; the invite and its button come back.
      for (var wait = 0; wait < 20 && cancel.evaluate().isEmpty; wait++) {
        await pumpFeatureUiFor(tester, const Duration(seconds: 1));
      }
      await pumpFeatureUi(tester);
      expect(find.byType(HostProgramScreen), findsNothing);
      expect(cancel, findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(cancel);
      await pumpFeatureUi(tester);
      expect(writes.canceled, hasLength(2));
      expect(find.text('Dev Patel’s invite is canceled'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
