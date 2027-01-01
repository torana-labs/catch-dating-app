import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A program page while it loads, or when its read failed, with Try again.
class HostProgramStateBody extends StatelessWidget {
  const HostProgramStateBody({
    super.key,
    required this.status,
    required this.onRetry,
    this.errorTitle,
  });

  final HostProgramStatus status;
  final VoidCallback onRetry;

  /// What failed, where it is the program itself; the page otherwise, since a
  /// loaded program can have a guest list or trips that fail.
  final String? errorTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (status == HostProgramStatus.error) {
      return CatchPageBody.screen(
        child: CatchErrorState(
          title: errorTitle ?? l10n.hostProgramPageErrorTitle,
          message: l10n.hostProgramErrorBody,
          retryLabel: l10n.hostProgramRetry,
          onRetry: onRetry,
        ),
      );
    }
    return const CatchPageBody.screen(child: CatchLoadingIndicator());
  }
}
