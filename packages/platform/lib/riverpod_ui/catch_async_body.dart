import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'catch_data_failed.dart';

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
  Widget build(BuildContext context) => CatchAsyncBoundary<T>.body(
    value: value,
    failed: failed,
    errorContext: errorContext,
    onRetry: onRetry,
    retainDataOn: retainDataOn,
    builder: (data) => CatchDataBody<T>(
      data: switch (data) {
        CatchDataReady(:final value) => switch (emptyBuilder?.call(value)) {
          null => data,
          final state => CatchData.empty(state),
        },
        _ => data,
      },
      sample: sample,
      lane: lane,
      sectionsBuilder: sectionsBuilder,
    ),
  );
}
