import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A program page while nothing of it is read yet, or when that failed, with
/// Try again.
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
    final title = this.title;
    final body = CatchDataBody<List<String>>(
      data: hostProgramData(
        context.l10n,
        status: status,
        value: null,
        onRetry: onRetry,
        errorTitle: errorTitle,
      ),
      sample: const [
        CatchSkeleton.samplePersonName,
        CatchSkeleton.samplePersonName,
        CatchSkeleton.samplePersonName,
      ],
      header: title == null
          ? null
          : CatchPaneHeader(
              title: title,
              back: CatchTopBarBack(
                label: context.l10n.hostProgramBackToProgram,
                onPressed: onBack,
              ),
            ),
      sectionsBuilder: (names) => [
        CatchSection(
          title: CatchSkeleton.sampleRecordTitle,
          children: [for (final name in names) CatchPersonRow(name: name)],
        ),
      ],
    );
    return title == null ? body : CatchPane(child: body);
  }
}

/// What a program page hands its `CatchDataBody`: [value] once it is read, its
/// shape until then, [empty] where there is nothing, or what could not be read.
CatchData<T> hostProgramData<T extends Object>(
  AppLocalizations l10n, {
  required HostProgramStatus status,
  required T? value,
  required VoidCallback onRetry,
  String? errorTitle,
  CatchEmptyState? empty,
}) => switch (status) {
  HostProgramStatus.error => CatchData.failed(
    CatchErrorState(
      title: errorTitle ?? l10n.hostProgramPageErrorTitle,
      message: l10n.hostProgramErrorBody,
      retryLabel: l10n.hostProgramRetry,
      onRetry: onRetry,
    ),
  ),
  HostProgramStatus.ready when empty != null => CatchData.empty(empty),
  HostProgramStatus.ready when value != null => CatchData.ready(value),
  _ => const CatchData.loading(),
};
