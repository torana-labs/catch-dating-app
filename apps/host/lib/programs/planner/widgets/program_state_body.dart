import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The program while it loads, or when its read failed, with Try again.
class HostProgramStateBody extends StatelessWidget {
  const HostProgramStateBody({
    super.key,
    required this.status,
    required this.onRetry,
  });

  final HostProgramStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (status == HostProgramStatus.error) {
      return CatchPageBody.screen(
        child: CatchErrorState(
          title: l10n.hostProgramErrorTitle,
          message: l10n.hostProgramErrorBody,
          retryLabel: l10n.hostProgramRetry,
          onRetry: onRetry,
        ),
      );
    }
    return const CatchPageBody.screen(child: CatchLoadingIndicator());
  }
}
