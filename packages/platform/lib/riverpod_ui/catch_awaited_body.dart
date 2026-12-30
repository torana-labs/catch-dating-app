import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Stands in for a screen's body while a record it cannot do without is not
/// there: loading, what went wrong with a Retry, or that the record is gone.
///
/// A screen that draws a spinner whenever its record is null spins for ever
/// once the read has failed or the record was deleted. Give this the
/// [reads] behind the record instead.
class CatchAwaitedBody extends ConsumerWidget {
  const CatchAwaitedBody(
    this.reads, {
    super.key,
    this.errorContext = AppErrorContext.generic,
    this.errorTitle,
    this.outline = CatchSkeletonBlock.detail,
  });

  final List<AsyncValue<Object?>> reads;
  final AppErrorContext errorContext;

  /// What could not load, as in "We couldn’t load this event".
  final String? errorTitle;

  /// The shape of the page that is on its way.
  final CatchSkeletonBlock outline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failure = reads.map((read) => read.error).nonNulls.firstOrNull;
    final error =
        failure ??
        (reads.every((read) => read.hasValue)
            ? const DocumentNotFoundException('the record')
            : null);
    return CatchPageBody.screen(
      child: error == null
          ? CatchSkeleton.page(outline)
          : CatchLocalizedErrorState(
              error,
              context: errorContext,
              title: failure == null ? null : errorTitle,
              onRetry: failure == null
                  ? null
                  : () => readsThatFailedWith(failure).forEach(ref.invalidate),
            ),
    );
  }
}
