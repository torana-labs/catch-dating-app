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
    required this.sections,
    required this.onRetry,
    this.empty,
    this.errorContext = AppErrorContext.generic,
  });

  final AsyncValue<T> value;

  /// See [CatchDataBody.sample].
  final T sample;
  final List<Widget> Function(T value) sections;
  final VoidCallback onRetry;

  /// What to say when there is nothing in the value; null shows [sections].
  final CatchEmptyState? Function(T value)? empty;
  final AppErrorContext errorContext;

  @override
  Widget build(BuildContext context) => CatchAsyncBoundary<T>(
    value: value,
    onRetry: onRetry,
    loadingBuilder: (_) => CatchDataBody<T>(
      data: const CatchData.loading(),
      sample: sample,
      sections: sections,
    ),
    errorBuilder: (context, error, _, onRetry) => CatchDataBody<T>(
      data: CatchData.failed(
        catchErrorStateOf(
          context,
          error,
          errorContext: errorContext,
          onRetry: onRetry,
        ),
      ),
      sample: sample,
      sections: sections,
    ),
    builder: (_, value) => CatchDataBody<T>(
      data: switch (empty?.call(value)) {
        null => CatchData.ready(value),
        final state => CatchData.empty(state),
      },
      sample: sample,
      sections: sections,
    ),
  );
}

/// What [error] says to the person, in the app's words, for [CatchData.failed].
CatchErrorState catchErrorStateOf(
  BuildContext context,
  Object error, {
  AppErrorContext errorContext = AppErrorContext.generic,
  required VoidCallback? onRetry,
}) {
  final words = appErrorDescriptor(
    error,
    l10n: context.l10n,
    context: errorContext,
  );
  return CatchErrorState(
    title: words.title,
    message: words.message,
    icon: words.icon,
    onRetry: onRetry,
    retryLabel: words.retryLabel,
  );
}
