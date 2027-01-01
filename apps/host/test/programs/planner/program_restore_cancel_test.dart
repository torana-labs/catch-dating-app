import 'dart:async';

import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_reports_state.dart';
import 'package:catch_host_app/programs/planner/program_routes.dart';
import 'package:catch_host_app/programs/planner/program_screen.dart';
import 'package:catch_host_app/programs/planner/program_team_controller.dart';
import 'package:catch_host_app/programs/planner/programs_home_screen.dart';
import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_entitlement_repository.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/data/program_staff_views_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/planner_captures.dart';
import '../../support/programs/planner_fixtures.dart';
import '../../support/programs/staff_invite_fixtures.dart';

// Restoring an archived program from the planner home, and canceling a
// staff invite nobody has used yet from the team.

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
  final invited = <ProgramStaffDuty>[];
  final shared = <String>[];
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
  }) async {
    writes.invited.addAll([for (final duty in duties) duty.duty]);
    return const ProgramMutationResult(
      entityId: 'invite-1',
      revision: 1,
      alreadyApplied: false,
    );
  }

  @override
  Future<ProgramMutationResult> cancelStaffInvite({
    required String programId,
    required String inviteId,
  }) {
    writes.canceled.add((programId, inviteId));
    return writes.answer(inviteId, already: writes.inviteUsed);
  }
}

final _pending = ProgramStaffInvite(
  id: 'invite-1',
  programId: plannerProgramId,
  programTitle: 'Aditi and Kabir’s wedding',
  organizerName: 'Lakeside Weddings',
  phone: '+919800000003',
  name: 'Dev Patel',
  duties: const [ProgramStaffDuty.functionCheckIn],
  expiresAt: plannerNow.add(const Duration(days: 14)),
);

Future<_Writes> _pump(
  WidgetTester tester,
  Widget home, {
  List<OrganizerProgramListRow>? rows,
  List<ProgramStaffInvite>? invites = const [],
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
        hostProgramTeamControllerProvider(plannerProgramId).overrideWithValue(
          HostProgramReport(
            program: plannerState,
            value: (
              staff: const ProgramStaffList(
                programId: plannerProgramId,
                members: [],
              ),
              invites: invites,
            ),
          ),
        ),
        externalShareLauncherProvider.overrideWithValue((params) async {
          if (writes.failure case final failure?) throw failure;
          writes.shared.add(params.text!);
        }),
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

/// The team view, with [invites] waiting.
Future<_Writes> _pumpTeam(
  WidgetTester tester, {
  List<ProgramStaffInvite>? invites = const [],
  Size size = const Size(390, 1200),
  double textScale = 1,
}) => _pump(
  tester,
  const HostProgramScreen(
    programId: plannerProgramId,
    view: HostProgramView.team,
  ),
  invites: invites,
  size: size,
  textScale: textScale,
);

Future<_Writes> _openInvite(
  WidgetTester tester, {
  Size size = const Size(390, 1200),
  double textScale = 1,
}) async {
  final writes = await _pumpTeam(
    tester,
    invites: [_pending],
    size: size,
    textScale: textScale,
  );
  final row = find.text('Dev Patel');
  await tester.ensureVisible(row);
  await pumpFeatureUi(tester);
  await tester.tap(row);
  await pumpFeatureUi(tester);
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

    testWidgets('two restored one after the other both come back', (
      tester,
    ) async {
      final writes = await _pumpHome(tester, [
        mine,
        _archived('mira-jay', 'Mira and Jay’s wedding'),
      ]);
      writes.gate = Completer();
      await tester.tap(restore.first);
      await tester.pump();
      await tester.tap(restore.last);
      await tester.pump();
      expect(writes.restored.map((sent) => sent.$1), ['asha-vir', 'mira-jay']);
      writes.gate!.complete();
      await pumpFeatureUi(tester);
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

  group('Invite', () {
    final cancel = find.text('Cancel invite');
    final send = find.byKey(const ValueKey('host-programme-invite-send'));

    testWidgets('asks for a job, saves it and opens the share sheet', (
      tester,
    ) async {
      final writes = await _pumpTeam(tester);
      await tester.tap(
        find.byKey(const ValueKey('host-programme-team-invite')),
      );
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
      // No job is assumed: Send waits for one.
      await tester.tap(send);
      await pumpFeatureUi(tester);
      expect(writes.invited, isEmpty);
      await tester.tap(find.text('Choose a job'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Hotel desk'));
      await pumpFeatureUi(tester);
      await tester.tap(send);
      await pumpFeatureUi(tester);
      expect(writes.invited, [ProgramStaffDuty.hotelDesk]);
      expect(writes.shared.single, contains('+919800000003'));
      expect(writes.shared.single, contains(plannerState.program!.title));
      expect(find.text('Dev Patel is invited'), findsOneWidget);
    });

    testWidgets('invites that fail to load keep the team and say so', (
      tester,
    ) async {
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          hostProgramControllerProvider(
            plannerProgramId,
          ).overrideWithValue(plannerState),
          programStaffStreamProvider(
            plannerProgramId,
          ).overrideWithValue(AsyncData(plannerStaff)),
          programStaffInvitesProvider(plannerProgramId).overrideWithValue(
            AsyncError(StateError('denied'), StackTrace.empty),
          ),
        ],
      );
      addTearDown(container.dispose);
      final team = container.read(
        hostProgramTeamControllerProvider(plannerProgramId),
      );
      expect(team.value?.staff.members, hasLength(2));
      expect(team.value?.invites, isNull);

      await _pumpTeam(tester, invites: null);
      expect(find.text('Couldn’t check for invites'), findsOneWidget);
      // How many people and invites there are is not known then.
      expect(find.text('—'), findsNWidgets(2));
    });

    testWidgets('someone who has not joined shows as invited', (tester) async {
      final writes = await _openInvite(tester);
      expect(find.textContaining('+91 98000 00003'), findsOneWidget);
      await tester.tap(find.text('Share the invite'));
      await pumpFeatureUi(tester);
      expect(writes.shared, hasLength(1));
      expect(writes.canceled, isEmpty);
    });

    testWidgets('a share that fails says how to try again', (tester) async {
      final writes = await _openInvite(tester);
      writes.failure = StateError('no share sheet');
      await tester.tap(find.text('Share the invite'));
      await pumpFeatureUi(tester);
      expect(
        find.text(
          'Couldn’t open sharing. Tap their name under Team to try again.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('cancels an invite, once', (tester) async {
      final writes = await _openInvite(tester);
      await _tapTwice(tester, cancel);
      await pumpFeatureUi(tester);
      expect(writes.canceled, [(plannerProgramId, 'invite-1')]);
      expect(find.text('Dev Patel’s invite is canceled'), findsOneWidget);
    });

    testWidgets('an invite already accepted is not called canceled', (
      tester,
    ) async {
      final writes = await _openInvite(tester);
      writes.inviteUsed = true;
      await tester.tap(cancel);
      await pumpFeatureUi(tester);
      expect(
        find.text('Dev Patel’s invite was already used or canceled'),
        findsOneWidget,
      );
    });

    testWidgets('a refusal says so, 320 wide at twice the text size', (
      tester,
    ) async {
      final writes = await _openInvite(
        tester,
        size: const Size(320, 1200),
        textScale: 2,
      );
      writes.failure = FirebaseFunctionsException(
        code: 'permission-denied',
        message: 'denied',
      );
      await tester.ensureVisible(cancel);
      await tester.tap(cancel);
      await pumpFeatureUi(tester);
      expect(writes.canceled, hasLength(1));
      expect(find.text('Dev Patel’s invite is canceled'), findsNothing);
      // The team page's own notice, and the one saying it was refused.
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CatchNotice &&
              widget.notice.tone == CatchNoticeTone.danger,
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
