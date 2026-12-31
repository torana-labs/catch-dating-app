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
  Widget build(BuildContext context) => CatchPageBody.screen(
    child: _HostProgramState(status: status, onRetry: onRetry),
  );
}

/// [HostProgramStateBody] for a page made of panes, which has no top bar: its
/// heading and Back stay, so a program that will not load can still be left.
class HostProgramStatePane extends StatelessWidget {
  const HostProgramStatePane({
    super.key,
    required this.title,
    required this.status,
    required this.onBack,
    required this.onRetry,
  });

  final String title;
  final HostProgramStatus status;
  final VoidCallback onBack;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => CatchPane(
    child: CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          CatchPaneHeader(
            title: title,
            back: CatchTopBarBack(
              label: context.l10n.hostProgramBackToProgram,
              onPressed: onBack,
            ),
          ),
          _HostProgramState(status: status, onRetry: onRetry),
        ],
      ),
    ),
  );
}

class _HostProgramState extends StatelessWidget {
  const _HostProgramState({required this.status, required this.onRetry});

  final HostProgramStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (status == HostProgramStatus.error) {
      return CatchErrorState(
        title: l10n.hostProgramErrorTitle,
        message: l10n.hostProgramErrorBody,
        retryLabel: l10n.hostProgramRetry,
        onRetry: onRetry,
      );
    }
    return const CatchLoadingIndicator();
  }
}
