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
  }) : title = null,
       onBack = null;

  /// For a page made of panes, which has no top bar: its heading and Back stay,
  /// so a program that will not load can still be left. Each of these pages is
  /// a list of guests, so that is what it shows while it loads.
  const HostProgramStateBody.pane({
    super.key,
    required String this.title,
    required this.status,
    required VoidCallback this.onBack,
    required this.onRetry,
  }) : errorTitle = null;

  final String? title;
  final HostProgramStatus status;
  final VoidCallback? onBack;
  final VoidCallback onRetry;

  /// What failed, where it is the program itself; the page otherwise, since a
  /// loaded program can have a guest list or trips that fail.
  final String? errorTitle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title = this.title;
    final state = status == HostProgramStatus.error
        ? CatchErrorState(
            title: errorTitle ?? l10n.hostProgramPageErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          )
        : title == null
        ? const CatchLoadingIndicator()
        : CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var index = 0; index < 6; index++)
                  CatchIndexRow(
                    title: CatchSkeleton.samplePersonName,
                    subtitle: CatchSkeleton.sampleSupportingText,
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.sm,
                      name: CatchSkeleton.samplePersonName,
                    ),
                    end: const CatchRowEnd.opens(),
                    onTap: null,
                  ),
              ],
            ),
          );
    if (title == null) return CatchPageBody.screen(child: state);
    return CatchPane(
      child: CatchPageBody(
        child: CatchStack(
          gap: CatchStackGap.g16,
          children: [
            CatchPaneHeader(
              title: title,
              back: CatchTopBarBack(
                label: l10n.hostProgramBackToProgram,
                onPressed: onBack,
              ),
            ),
            state,
          ],
        ),
      ),
    );
  }
}
