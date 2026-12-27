import 'dart:async';

import 'package:catch_host_app/programs/staff/staff_assignments_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/programs/staff_fixtures.dart';
import '../../support/programs/staff_invite_fixtures.dart';

const _noWork = HostWorkAssignments(
  assignments: [],
  shellEntry: HostWorkShellEntry.none,
);

Future<void> _pump(
  WidgetTester tester, {
  required HostWorkAssignments work,
  required Stream<List<ProgramStaffInvite>> invites,
  Size size = const Size(390, 1400),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: Routes.hostWorkScreen.path,
    routes: [
      GoRoute(
        path: Routes.hostWorkScreen.path,
        name: Routes.hostWorkScreen.name,
        builder: (_, _) => const StaffAssignmentsScreen(),
      ),
      staffInviteJobRoute(),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        errorLoggerProvider.overrideWithValue(ErrorLogger.silent()),
        hostWorkAssignmentsProvider.overrideWith((ref) => Stream.value(work)),
        myProgramStaffInvitesProvider.overrideWith((ref) => invites),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

/// Someone with exactly one job, which the list opens by itself.
HostWorkAssignments _oneJob() => HostWorkAssignments(
  shellEntry: HostWorkShellEntry.workShell,
  assignments: [
    staffAssignments().assignments.firstWhere(
      (assignment) => assignment.scopeId == staffProgramId,
    ),
  ],
);

void main() {
  final job = find.text('job $staffProgramId open');

  testWidgets('an invite names the program, the job and who is asking', (
    tester,
  ) async {
    await _pump(
      tester,
      work: _noWork,
      invites: Stream.value([staffInvite()]),
      size: const Size(320, 1400),
      textScale: 2,
    );
    expect(find.text('Aditi and Kabir’s wedding'), findsOneWidget);
    expect(find.text('Hotel desk · Meher Shah Weddings'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Join'));
    await pumpFeatureUi(tester);
    expect(find.text('job $staffProgramId invite-1'), findsOneWidget);
  });

  testWidgets('a waiting invite keeps the list open beside the only job', (
    tester,
  ) async {
    await _pump(
      tester,
      work: _oneJob(),
      invites: Stream.value([staffInvite()]),
    );
    expect(job, findsNothing);
    expect(find.text('Join'), findsOneWidget);
  });

  testWidgets('the only job opens once the invites are known to be none', (
    tester,
  ) async {
    final invites = StreamController<List<ProgramStaffInvite>>();
    addTearDown(invites.close);
    await _pump(tester, work: _oneJob(), invites: invites.stream);
    expect(job, findsNothing);
    invites.add(const []);
    await pumpFeatureUi(tester);
    expect(job, findsOneWidget);
  });

  testWidgets('invites that fail to load do not hold back the only job', (
    tester,
  ) async {
    await _pump(
      tester,
      work: _oneJob(),
      invites: Stream.error(StateError('offline')),
    );
    expect(job, findsOneWidget);
  });
}
