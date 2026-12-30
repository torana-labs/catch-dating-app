import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A planner page while its read is out, as an outline of what is coming, or
/// when it failed: what could not load, and Try again.
class HostProgramStateBody extends StatelessWidget {
  const HostProgramStateBody({
    super.key,
    required this.status,
    required this.onRetry,
    this.title,
    this.error,
    this.shape = CatchSkeletonBlock.rows,
  });

  final HostProgramStatus status;
  final VoidCallback onRetry;

  /// What could not load: "We couldn’t load rooms". The program, when a page
  /// has nothing narrower to say.
  final String? title;

  /// Why it failed. Being offline or not allowed in says so.
  final Object? error;

  /// The outline that stands in for the page.
  final CatchSkeletonBlock shape;

  @override
  Widget build(BuildContext context) => CatchPageBody.screen(
    child: status == HostProgramStatus.error
        ? CatchLocalizedErrorState(
            error ?? status,
            title: title ?? context.l10n.hostProgramErrorTitle,
            onRetry: onRetry,
          )
        : CatchSkeleton.page(shape),
  );
}
