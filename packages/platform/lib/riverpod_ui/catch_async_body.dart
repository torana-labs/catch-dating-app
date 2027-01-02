import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A [CatchDataBody] for one read, with the deadline, the retry and the words
/// for an error that [CatchAsyncBoundary] gives every read.
class CatchAsyncBody<T> extends StatelessWidget {
  const CatchAsyncBody({
    super.key,
    required this.value,
    required this.sample,
    required this.sectionsBuilder,
    required this.failed,
    required this.onRetry,
    this.emptyBuilder,
    this.lane = CatchPageBodySize.full,
    this.errorContext = AppErrorContext.generic,
    this.retainDataOn = defaultCatchAsyncRetainedData,
  });

  final AsyncValue<T> value;

  /// See [CatchDataBody.sample].
  final T sample;
  final List<Widget> Function(T value) sectionsBuilder;

  /// What didn't load, by its name: "Your payments didn't load". It heads the
  /// error, and the app's words for the cause follow.
  final String failed;
  final VoidCallback onRetry;

  /// What to say when there is nothing in the value; null shows [sectionsBuilder].
  final CatchEmptyState? Function(T value)? emptyBuilder;
  final CatchPageBodySize lane;
  final AppErrorContext errorContext;

  /// When the old value stays on screen; none for what may not be seen once the
  /// person is out, such as who is in a chat.
  final Set<CatchAsyncBoundaryMode> retainDataOn;

  @override
  Widget build(BuildContext context) => CatchAsyncBoundary<T>(
    value: value,
    onRetry: onRetry,
    retainDataOn: retainDataOn,
    loadingBuilder: (_) => CatchDataBody<T>(
      data: const CatchData.loading(),
      sample: sample,
      lane: lane,
      sectionsBuilder: sectionsBuilder,
    ),
    errorBuilder: (context, error, _, onRetry) => CatchDataBody<T>(
      data: catchDataFailed(
        context,
        error,
        failed: failed,
        errorContext: errorContext,
        onRetry: onRetry,
      ),
      sample: sample,
      lane: lane,
      sectionsBuilder: sectionsBuilder,
    ),
    builder: (_, value) => CatchDataBody<T>(
      data: switch (emptyBuilder?.call(value)) {
        null => CatchData.ready(value),
        final state => CatchData.empty(state),
      },
      sample: sample,
      lane: lane,
      sectionsBuilder: sectionsBuilder,
    ),
  );
}

/// A page's data that didn't load: what [failed], by its name, then the app's
/// words for the [error] and what to do about it.
CatchData<T> catchDataFailed<T>(
  BuildContext context,
  Object error, {
  required String failed,
  AppErrorContext errorContext = AppErrorContext.generic,
  required VoidCallback? onRetry,
}) {
  final words = appErrorDescriptor(
    error,
    l10n: context.l10n,
    context: errorContext,
  );
  return CatchData.failed(
    CatchErrorState(
      title: failed,
      message: words.message,
      icon: words.icon,
      onRetry: onRetry,
      retryLabel: words.retryLabel,
    ),
  );
}
