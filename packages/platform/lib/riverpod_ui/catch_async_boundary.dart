import 'dart:async';

import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_policies.dart';
import 'package:catch_platform/cache/screen_time_to_content.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary_builders.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary_policy.dart';
import 'package:catch_platform/riverpod_ui/catch_data_failed.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

export 'catch_async_boundary_builders.dart';
export 'catch_async_boundary_policy.dart';

/// Exhaustive async-state selection with one timeout and recovery lifecycle.
///
/// A first load (nothing to show yet) that outlasts [initialLoadTimeout]
/// becomes the localized timeout error with Retry; a screen of a cached read
/// passes its read class's `CachePolicies.x.firstLoad`. The deadline runs on
/// the app clock, so tests drive it with `fake_async`. Once data is showing
/// there is no deadline: a refetch that fails keeps the data when
/// [retainDataOn] includes [CatchAsyncBoundaryMode.error].
///
/// The boundary supplies branded defaults and never adds geometry around
/// caller-produced data or custom states.
///
/// The boundaries on one route share a [ScreenVisit]; the first to show data
/// logs the screen's time to content through the app's analytics.
class CatchAsyncBoundary<T> extends StatefulWidget {
  const CatchAsyncBoundary({
    super.key,
    required this.value,
    required this.builder,
    this.sample,
    this.loadingBuilder,
    this.failed,
    this.errorBuilder,
    this.errorContext = AppErrorContext.generic,
    this.onRetry,
    this.retainDataOn = defaultCatchAsyncRetainedData,
    this.initialLoadTimeout = CachePolicies.defaultFirstLoad,
  }) : assert(
         sample != null || loadingBuilder != null,
         'Loading draws the page\'s own shape: give a sample, or a '
         'loadingBuilder when no sample can be made.',
       );

  /// One body that draws all its states itself. [builder] gets the read as
  /// page data; [failed] names what didn't load.
  CatchAsyncBoundary.body({
    super.key,
    required this.value,
    required String failed,
    required Widget Function(CatchData<T> data) builder,
    this.errorContext = AppErrorContext.generic,
    this.onRetry,
    this.retainDataOn = defaultCatchAsyncRetainedData,
    this.initialLoadTimeout = CachePolicies.defaultFirstLoad,
  }) : sample = null,
       failed = null,
       loadingBuilder = ((_) => builder(const CatchData.loading())),
       errorBuilder = ((context, error, _, onRetry) => builder(
         catchDataFailed(
           context,
           error,
           failed: failed,
           errorContext: errorContext,
           onRetry: onRetry,
         ),
       )),
       builder = ((_, value) => builder(CatchData.ready(value)));

  final AsyncValue<T> value;
  final CatchAsyncBoundaryDataBuilder<T> builder;

  /// Data of the usual shape with stand-in words: while it loads, [builder]
  /// draws it as grey shapes. Never shown as text.
  final T? sample;
  final WidgetBuilder? loadingBuilder;

  /// Names what didn't load, such as "Your groups didn’t load". Null takes the
  /// title of the [errorContext].
  final String? failed;
  final CatchAsyncBoundaryErrorBuilder? errorBuilder;
  final AppErrorContext errorContext;
  final VoidCallback? onRetry;
  final Set<CatchAsyncBoundaryMode> retainDataOn;
  final Duration? initialLoadTimeout;

  @override
  State<CatchAsyncBoundary<T>> createState() => _CatchAsyncBoundaryState<T>();
}

class _CatchAsyncBoundaryState<T> extends State<CatchAsyncBoundary<T>> {
  Timer? _deadline;
  bool _timedOut = false;
  bool _joinedVisit = false;
  ScreenVisit? _visit;

  @override
  void initState() {
    super.initState();
    _syncDeadline();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_joinedVisit) return;
    _joinedVisit = true;
    _visit = ScreenVisit.join(context, hasData: _showsData);
    _reportContent();
  }

  @override
  void didUpdateWidget(CatchAsyncBoundary<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialLoadTimeout != widget.initialLoadTimeout) {
      _deadline?.cancel();
      _deadline = null;
      _timedOut = false;
    }
    _syncDeadline();
    _reportContent();
  }

  bool get _showsData =>
      !_timedOut &&
      catchAsyncBoundaryStatus(
            widget.value,
            retainDataOn: widget.retainDataOn,
          ) ==
          CatchAsyncBoundaryStatus.data;

  void _reportContent() {
    final visit = _visit;
    if (visit == null || !_showsData) return;
    _visit = null;
    visit.showedContent();
  }

  @override
  void dispose() {
    _deadline?.cancel();
    super.dispose();
  }

  void _syncDeadline() {
    if (!isCatchAsyncBlockingLoading(widget.value)) {
      _deadline?.cancel();
      _deadline = null;
      _timedOut = false;
      return;
    }
    if (_timedOut || _deadline != null || widget.initialLoadTimeout == null) {
      return;
    }
    _deadline = _clock().timer(widget.initialLoadTimeout!, () {
      if (!mounted || !isCatchAsyncBlockingLoading(widget.value)) return;
      setState(() => _timedOut = true);
    });
  }

  // A boundary outside any ProviderScope, such as a Widgetbook preview or a
  // bare widget test, runs on the device clock.
  AppClock _clock() {
    try {
      return ProviderScope.containerOf(
        context,
        listen: false,
      ).read(appClockProvider);
    } on StateError {
      return const AppClock();
    }
  }

  void _retry() {
    _deadline?.cancel();
    _deadline = null;
    setState(() => _timedOut = false);
    widget.onRetry?.call();
    _syncDeadline();
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final branch = _timedOut
        ? CatchAsyncBoundaryStatus.error
        : catchAsyncBoundaryStatus(value, retainDataOn: widget.retainDataOn);
    switch (branch) {
      case CatchAsyncBoundaryStatus.data:
        return widget.builder(context, value.requireValue);
      case CatchAsyncBoundaryStatus.loading:
        return widget.loadingBuilder?.call(context) ??
            CatchSkeleton.content(
              child: widget.builder(context, widget.sample as T),
            );
      case CatchAsyncBoundaryStatus.error:
        final error = _timedOut
            ? catchAsyncInitialLoadTimeoutException
            : value.error!;
        final stack = _timedOut
            ? StackTrace.current
            : value.stackTrace ?? StackTrace.current;
        final retry = widget.onRetry == null ? null : _retry;
        final custom = widget.errorBuilder?.call(context, error, stack, retry);
        return custom ??
            CatchLocalizedErrorState(
              error,
              title: widget.failed,
              context: widget.errorContext,
              onRetry: retry,
            );
    }
  }
}
