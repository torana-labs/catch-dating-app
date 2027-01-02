import 'dart:async';

import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'failed_reads.g.dart';

final _readsByError = Expando<List<ProviderBase<Object?>>>('failed reads');

/// How long a screen has to explain a failure itself before the frame does.
const _explainWithin = Duration(milliseconds: 400);

/// Whether something on screen did not load and nothing on screen says so.
///
/// Many screens draw a part they could not read as if it were empty. The app
/// frame says that something is missing, once, with one Retry
/// for all of it, so no screen can pass a failure off as "nothing here".
// keepalive: account-free: app-wide UI state, like the notice queue.
@Riverpod(keepAlive: true)
class UnexplainedFailures extends _$UnexplainedFailures {
  @override
  List<Object> build() => const [];

  void report(List<Object> errors) => state = errors;

  /// Runs every read that failed again.
  void retry() {
    final reads = {for (final error in state) ...readsThatFailedWith(error)};
    reads.forEach(ref.invalidate);
  }
}

/// Whether a piece on screen shows a failed read, in the app's words or in the
/// screen's own. `CatchNoticeOverlay` hears it from the pieces.
// keepalive: account-free: app-wide UI state, like the notice queue.
@Riverpod(keepAlive: true)
class FailureOnScreen extends _$FailureOnScreen {
  @override
  bool build() => false;

  void report({required bool shown}) => state = shown;
}

/// Whether the app's frame has to say that something did not load: a read
/// failed, and nothing on screen shows it.
// keepalive: account-free: app-wide UI state, like the notice queue.
@Riverpod(keepAlive: true)
bool frameSaysIncomplete(Ref ref) =>
    ref.watch(unexplainedFailuresProvider).isNotEmpty &&
    !ref.watch(failureOnScreenProvider);

/// Records which read each failure came from, so a Retry can re-run it, and
/// tells [UnexplainedFailures] of those no screen explains. The app container
/// installs it.
///
/// A view model composed from several reads passes a failed read's error
/// through unchanged, but invalidating the view model does not re-run what it
/// watches: it rebuilds over the same cached failure. Riverpod reports the
/// provider that actually failed, with its family key, which a screen often
/// cannot name, such as the organizer read keyed by the event that loaded.
final class FailedReadRecorder extends ProviderObserver {
  FailedReadRecorder();

  final _failed = <ProviderBase<Object?>, Object>{};
  Timer? _telling;
  Timer? _clearing;

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    if (!_canKey(error)) return;
    final reads = _readsByError[error] ??= [];
    if (!reads.contains(context.provider)) reads.add(context.provider);
  }

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) =>
      _note(context, value);

  @override
  void didUpdateProvider(
    ProviderObserverContext context,
    Object? previousValue,
    Object? newValue,
  ) => _note(context, newValue);

  @override
  void didDisposeProvider(ProviderObserverContext context) =>
      _forget(context.container, context.provider);

  @override
  void didDisposeProviderContainer(ProviderContainer container) {
    _telling?.cancel();
    _clearing?.cancel();
  }

  void _note(ProviderObserverContext context, Object? value) {
    // A read that is trying again, by itself or because someone asked, is
    // loading, not failed.
    if (value is AsyncValue && value.isLoading) {
      _forget(context.container, context.provider);
    } else if (value case AsyncError(:final error) when _worthSaying(error)) {
      _failed[context.provider] = error;
      _tellSoon(context.container);
    } else if (value is AsyncData) {
      _forget(context.container, context.provider);
    }
  }

  void _forget(ProviderContainer container, ProviderBase<Object?> read) {
    if (_failed.remove(read) == null) return;
    _unlessDisposed(container, () {
      if (container.read(unexplainedFailuresProvider).isEmpty) return;
      // At once: the piece that showed the failure goes away with it.
      _clearing?.cancel();
      _clearing = _tellAfter(container, Duration.zero, [
        ...container.read(unexplainedFailuresProvider),
      ]);
    });
  }

  void _tellSoon(ProviderContainer container) {
    _telling?.cancel();
    _unlessDisposed(
      container,
      () => _telling = _tellAfter(container, _explainWithin),
    );
  }

  /// Tells the frame which failures are still there and unexplained, of
  /// [among] or of them all.
  Timer _tellAfter(
    ProviderContainer container,
    Duration wait, [
    List<Object>? among,
  ]) => container.read(appClockProvider).timer(wait, () {
    container.read(unexplainedFailuresProvider.notifier).report([
      for (final error in {..._failed.values})
        if (!isExplained(error) && (among?.contains(error) ?? true)) error,
    ]);
  });

  void _unlessDisposed(ProviderContainer container, void Function() start) {
    try {
      start();
    } on StateError {
      // The container is being disposed: nothing is left to show.
    }
  }
}

/// Being refused, finding nothing, or having nobody signed in is an answer:
/// trying again won't help, and the screen that asked decides what it means.
bool _worthSaying(Object error) =>
    _canKey(error) &&
    !const {
      'permission-denied',
      'backend-permission-denied',
      'not-found',
      'sign-in-required',
    }.contains(appExceptionFor(error)?.code);

/// The reads that failed with [error], as [FailedReadRecorder] saw them.
List<ProviderBase<Object?>> readsThatFailedWith(Object error) =>
    _canKey(error) ? [...?_readsByError[error]] : const [];

extension RetryFailedReads on WidgetRef {
  /// Re-runs the reads that failed with [error] and rebuilds [composition]
  /// over them. Healthy reads keep their state, so session-wide ones such as
  /// the uid the router watches do not restart. Without a recorded read, such
  /// as a failure the composition raised itself or a load that timed out,
  /// only [composition] is rebuilt.
  void retryFailedReads(
    Object? error, {
    required ProviderOrFamily composition,
  }) {
    if (error != null) readsThatFailedWith(error).forEach(invalidate);
    invalidate(composition);
  }
}

// Expando cannot key strings, numbers, booleans or records.
bool _canKey(Object error) =>
    error is! String && error is! num && error is! bool && error is! Record;
