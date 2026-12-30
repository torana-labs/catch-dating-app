import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/programs/staff/staff_assignments_body.dart';
import 'package:catch_host_app/programs/staff/staff_read_retention.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/host_work_repository.dart';
import 'package:catch_programmes/data/program_staff_invites_repository.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_programmes/domain/program_staff_invite.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Where restricted staff start: every program and event this account
/// works at, from its `hostAssignmentViews` rows.
///
/// One live assignment is the workspace, not a menu item: once the read
/// settles it replaces this route with that workspace, unless an invite to
/// another program is waiting to be answered here. The list grants
/// nothing; every destination checks its own access on the server.
class StaffAssignmentsScreen extends ConsumerStatefulWidget {
  const StaffAssignmentsScreen({super.key});

  @override
  ConsumerState<StaffAssignmentsScreen> createState() =>
      _StaffAssignmentsScreenState();
}

class _StaffAssignmentsScreenState
    extends ConsumerState<StaffAssignmentsScreen> {
  ProviderSubscription<AsyncValue<HostWorkAssignments>>? _forward;
  ProviderSubscription<AsyncValue<List<ProgramStaffInvite>>>? _invites;
  var _forwarded = false;

  @override
  void initState() {
    super.initState();
    _invites = ref.listenManual(
      myProgramStaffInvitesProvider,
      (_, _) => _forwardOnlyJob(),
    );
    _forward = ref.listenManual(
      hostWorkAssignmentsProvider,
      (_, _) => _forwardOnlyJob(),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _forward?.close();
    _invites?.close();
    super.dispose();
  }

  void _forwardOnlyJob() {
    final next = ref.read(hostWorkAssignmentsProvider);
    final invites = ref.read(myProgramStaffInvitesProvider);
    final result = next.asData?.value;
    if (next.isLoading ||
        result == null ||
        // A failed invites read doesn't keep staff from their only job.
        (!invites.hasValue && !invites.hasError) ||
        (invites.value?.isNotEmpty ?? false) ||
        result.shellEntry != HostWorkShellEntry.workShell ||
        result.assignments.length != 1) {
      return;
    }
    final assignment = result.assignments.single;
    if (assignment.isProgram &&
        assignment.duties.any(
          (duty) => duty.duty == HostWorkDuty.programAdmin,
        )) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_forwarded || !mounted || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      _forwarded = true;
      _open(assignment, replace: true);
    });
  }

  void _join(ProgramStaffInvite invite) => context.pushNamed(
    Routes.hostWorkProgramScreen.name,
    pathParameters: {'programId': invite.programId},
    queryParameters: {'invite': invite.id},
  );

  /// Only what failed is read again, so the other list stays on screen. The
  /// invites need the signed-in account first, which is a read of its own.
  void _retry() {
    if (ref.read(hostWorkAssignmentsProvider).error != null) {
      ref.invalidate(hostWorkAssignmentsProvider);
    }
    if (ref.read(myProgramStaffInvitesProvider).error != null) {
      ref
        ..invalidate(authStateChangesProvider)
        ..invalidate(myProgramStaffInvitesProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('staff-assignments-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: l10n.hostStaffWorkTitle,
        ),
        body: StaffAssignmentsBody(
          work: staffReadState(
            ref.watch(hostWorkAssignmentsProvider),
          ).whenData((work) => work.assignments),
          invites: staffReadState(ref.watch(myProgramStaffInvitesProvider)),
          onJoinInvite: _join,
          onOpen: _open,
          onTeam: (assignment) => context.pushNamed(
            Routes.hostProgramTeamScreen.name,
            pathParameters: {'programId': assignment.scopeId},
          ),
          onRetry: _retry,
        ),
      ),
    );
  }

  void _open(HostWorkAssignment assignment, {bool replace = false}) {
    final adminOnly =
        assignment.isProgram &&
        assignment.duties.isNotEmpty &&
        assignment.duties.every(
          (duty) => duty.duty == HostWorkDuty.programAdmin,
        );
    final route = adminOnly
        ? Routes.hostProgramTeamScreen
        : assignment.isProgram
        ? Routes.hostWorkProgramScreen
        : Routes.hostWorkEventScreen;
    final pathParameters = {
      assignment.isProgram ? 'programId' : 'eventId': assignment.scopeId,
    };
    if (replace) {
      context.replaceNamed(route.name, pathParameters: pathParameters);
    } else {
      context.pushNamed(route.name, pathParameters: pathParameters);
    }
  }
}
