import 'dart:async';

import 'package:catch_host_app/programs/planner/program_commands.dart';
import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_details_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Changes a program's name, days, time zone, reply-by date and travel timing. Save runs
/// `updateOrganizerProgram` with only what changed, fenced by the revision
/// the page opened on.
class HostProgramDetailsScreen extends ConsumerStatefulWidget {
  const HostProgramDetailsScreen({super.key, required this.programId});

  final String programId;

  @override
  ConsumerState<HostProgramDetailsScreen> createState() =>
      _HostProgramDetailsScreenState();
}

class _HostProgramDetailsScreenState
    extends ConsumerState<HostProgramDetailsScreen> {
  /// The program the draft started from; a later read does not replace what
  /// is being typed.
  OrganizerProgramSettings? _opened;
  HostProgramDetailsDraft? _draft;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final program = _opened!;
    final saved = HostProgramDetailsDraft.of(program);
    final draft = _draft!;
    final programId = widget.programId;
    setState(() => _saving = true);
    final title = draft.title.trim();
    final done = await runHostProgramCommand(
      context,
      programId: programId,
      reason: 'save programme details',
      onFailed: (message) {
        if (mounted) setState(() => _error = message);
      },
      done: context.l10n.hostProgramSetupSaved,
      run: (controller) => controller.updateProgramSettings(
        programId: programId,
        expectedRevision: program.revision,
        title: title == saved.title.trim() ? null : title,
        days: draft.sameDays(saved)
            ? null
            : (first: draft.first, last: draft.last, timezone: draft.timezone),
        replyBy: draft.sameReplyBy(saved)
            ? null
            : (day: draft.replyBy, timezone: draft.timezone),
        transportSettings: draft.timing == saved.timing
            ? null
            : draft.timing!.applyTo(program.transportSettings!),
      ),
    );
    if (!mounted) return;
    if (!done) {
      setState(() => _saving = false);
      return;
    }
    hostWorkspaceBack(
      context,
      fallback: context.namedLocation(
        Routes.hostProgramWorkspaceScreen.name,
        pathParameters: {'programId': programId},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(hostProgramControllerProvider(widget.programId));
    final program = _opened ??= state.program;
    final saved = program == null ? null : HostProgramDetailsDraft.of(program);
    final draft = _draft ??= saved;
    return CatchRoot(
      format: programFormat(program),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-details-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          kicker: program?.title,
          title: l10n.hostProgramDetailsTitle,
          button: CatchTopBarAction(
            key: const ValueKey<String>('host-programme-details-save'),
            label: l10n.hostProgramSave,
            status: _saving
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed:
                _saving ||
                    draft == null ||
                    !draft.titleReady ||
                    draft.sameAs(saved!)
                ? null
                : () => unawaited(_save()),
          ),
        ),
        body: draft == null
            ? HostProgramStateBody(
                status: state.status,
                errorTitle: context.l10n.hostProgramErrorTitle,
                onRetry: () => ref
                    .read(hostProgramReadActionsProvider)
                    .refresh(hostProgramReads(widget.programId)),
              )
            : HostProgramDetailsBody(
                saved: saved!,
                draft: draft,
                error: _error,
                onChanged: (next) => setState(() => _draft = next),
                today: programLocalDay(
                  ref.watch(appClockProvider).now(),
                  draft.timezone,
                ),
              ),
      ),
    );
  }
}
