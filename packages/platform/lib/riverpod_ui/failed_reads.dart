import 'dart:async';

import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'failed_reads.g.dart';

final _readsByError = Expando<List<ProviderBase<Object?>>>('failed reads');

/// What has failed and not recovered, for each app container a recorder sees.
final _failuresIn = Expando<Map<ProviderBase<Object?>, Object>>('failures');

/// Failures that a part of the screen says it has.
final _shown = Expando<bool>('shown failures');

/// How long a screen has to explain a failure itself before the frame does.
const _explainWithin = Duration(milliseconds: 400);

/// Whether something on screen did not load and nothing on screen says so.
///
/// Many screens draw a part they could not read as if it were empty. The app
/// frame watches this and says that something is missing, once, with one Retry
/// for all of it, so no screen can pass a failure off as "nothing here".
// keepalive: account-free: app-wide UI state, like the notice queue.
@Riverpod(keepAlive: true)
class UnexplainedFailures extends _$UnexplainedFailures {
  @override
  List<Object> build() => const [];

  void report(List<Object> errors) => state = errors;

  /// A part of the screen now says that it could not be loaded. Whatever has
  /// failed by now is on screen, so there is nothing left for the frame to add.
  void shown() {
    for (final error in {...?_failuresIn[ref.container]?.values}) {
      _shown[error] = true;
    }
    if (state.isNotEmpty) state = const [];
  }

  /// Runs every read that failed again.
  void retry() {
    final reads = {for (final error in state) ...readsThatFailedWith(error)};
    reads.forEach(ref.invalidate);
  }
}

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
  void didDisposeProviderContainer(ProviderContainer container) =>
      _telling?.cancel();

  void _note(ProviderObserverContext context, Object? value) {
    _failuresIn[context.container] = _failed;
    // A read that is about to try again by itself is loading, not failed.
    if (value case AsyncError(:final error) when _worthSaying(error)) {
      _failed[context.provider] = error;
      _tellSoon(context.container);
    } else if (value is AsyncData) {
      _forget(context.container, context.provider);
    }
  }

  void _forget(ProviderContainer container, ProviderBase<Object?> read) {
    if (_failed.remove(read) != null) _tellSoon(container);
  }

  void _tellSoon(ProviderContainer container) {
    _telling?.cancel();
    try {
      _telling = container.read(appClockProvider).timer(_explainWithin, () {
        container.read(unexplainedFailuresProvider.notifier).report([
          for (final error in {..._failed.values})
            if (!isExplained(error) && _shown[error] == null) error,
        ]);
      });
    } on StateError {
      // The container is being disposed: nothing is left to show.
    }
  }
}

/// Being refused, or finding nothing, is an answer: trying again won't help,
/// and the screen that asked decides what it means.
bool _worthSaying(Object error) =>
    _canKey(error) &&
    !const {
      'permission-denied',
      'backend-permission-denied',
      'not-found',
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
