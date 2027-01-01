import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_format.dart';
import 'package:catch_host_app/programs/planner/program_reports_controller.dart';
import 'package:catch_host_app/programs/planner/program_share_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The in-app view the family and other stakeholders see
/// (RbHostProgramShare): counts only, from `getProgramStakeholderCounts`.
/// It reads only.
class HostProgramShareScreen extends ConsumerWidget {
  const HostProgramShareScreen({super.key, required this.programId});

  final String programId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(hostProgramShareControllerProvider(programId));
    return CatchRoot(
      format: ref.watch(hostProgramFormatProvider(programId)),
      child: CatchScreen(
        key: const ValueKey<String>('host-programme-share-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostProgramBackToProgram),
          kicker: state.access?.title,
          title: l10n.hostProgramCountsTitle,
        ),
        body: HostProgramShareBody(
          state: state,
          onRetry: () => ref
              .read(hostProgramReadActionsProvider)
              .refresh(hostProgramShareReads(programId)),
        ),
      ),
    );
  }
}
