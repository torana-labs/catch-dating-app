import 'dart:async';

import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/programs_home_body.dart';
import 'package:catch_host_app/routing/shell/host_shell_navigation.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_entitlement_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The planner home (RbProgHome) for one organiser, live from
/// `organizerProgramViews` with its overview numbers. A row opens the
/// program; New program opens create.
///
/// Restore on an archived program runs `unarchiveProgram`, which the server
/// takes only from the program's creator; the list shows the result.
class HostProgramsHomeScreen extends ConsumerStatefulWidget {
  const HostProgramsHomeScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  ConsumerState<HostProgramsHomeScreen> createState() =>
      _HostProgramsHomeScreenState();
}

class _HostProgramsHomeScreenState
    extends ConsumerState<HostProgramsHomeScreen> {
  final Set<String> _restoringIds = {};

  /// Why a program could not be brought back, by program.
  final Map<String, String> _failed = {};

  Future<void> _restore(OrganizerProgramListRow program) async {
    if (_restoringIds.contains(program.programId)) return;
    setState(() => _restoringIds.add(program.programId));
    await runHostProgramCommand(
      context,
      programId: program.programId,
      reason: 'restore a programme',
      onFailed: (why) {
        if (!mounted) return;
        setState(
          () => why == null
              ? _failed.remove(program.programId)
              : _failed[program.programId] = why,
        );
      },
      done: context.l10n.hostProgramsHomeRestored(name: program.title),
      run: (controller) => controller.unarchiveProgram(
        programId: program.programId,
        expectedRevision: program.revision,
      ),
    );
    if (mounted) setState(() => _restoringIds.remove(program.programId));
  }

  @override
  Widget build(BuildContext context) {
    final organizerId = widget.organizerId;
    final l10n = context.l10n;
    // Inside the weddings navigation this is the root: it reads Weddings
    // and has no way back.
    final plannerRoot = hostShowsPlannerNavigation(
      size: CatchWindowSize.fromWidth(MediaQuery.sizeOf(context).width),
      hasWeddingsPlan:
          catchAsyncStateFromAsyncValue(
            ref.watch(organizerEntitlementProvider(organizerId)),
          ).value?.hasWeddingsPlan ??
          false,
    );
    final page = catchAsyncStateFromAsyncValue(
      ref.watch(organizerProgramRowsStreamProvider(organizerId)),
    );
    final createLabel = plannerRoot
        ? l10n.hostPlannerNavigationNewWedding
        : l10n.hostProgramsHomeNew;
    void create() => context.pushNamed(
      Routes.hostCreateProgramScreen.name,
      pathParameters: {'organizerId': organizerId},
    );
    return CatchRoot(
      format: CatchFormat.nightsOut,
      child: CatchScreen(
        key: const ValueKey<String>('host-programmes-home-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: plannerRoot
              ? null
              : CatchTopBarBack(label: l10n.hostProgramBack),
          title: plannerRoot
              ? l10n.hostPlannerNavigationWeddings
              : l10n.hostProgramsHomeTitle,
          button: CatchTopBarAction(label: createLabel, onPressed: create),
        ),
        body: HostProgramsHomeBody(
          status: page.error != null
              ? HostProgramsHomeStatus.error
              : page.hasData
              ? HostProgramsHomeStatus.ready
              : HostProgramsHomeStatus.loading,
          programs: page.value ?? const [],
          now: ref.watch(appClockProvider).now(),
          onOpen: (row) => context.pushNamed(
            Routes.hostProgramWorkspaceScreen.name,
            pathParameters: {'programId': row.programId},
          ),
          restoringIds: _restoringIds,
          failed: _failed,
          onRestore: (row) => unawaited(_restore(row)),
          createLabel: createLabel,
          onCreate: create,
          onRetry: () =>
              ref.invalidate(organizerProgramRowsStreamProvider(organizerId)),
        ),
      ),
    );
  }
}
