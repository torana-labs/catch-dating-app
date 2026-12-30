import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// The four things a screen of a list can be.
///
/// "Loaded" is not one of them, because it hides the empty list. A `switch`
/// over this type does not compile until it handles [CatchListEmpty], and
/// [CatchListReady] hands on a [CatchFilled], which only a list with something
/// in it can become.
///
/// ```dart
/// switch (CatchListState.from(people, whenEmpty: () => …)) {
///   CatchListLoading() => …,
///   CatchListFailed(:final error) => …,
///   CatchListEmpty(:final reason) => CatchEmptyState.because(reason),
///   CatchListReady(:final items) => …,
/// }
/// ```
@immutable
sealed class CatchListState<T> {
  const CatchListState();

  /// Sorts a read into the four. [whenEmpty] is required: there is no way to
  /// turn a read into a screen without saying what no rows means.
  ///
  /// An empty list is only called empty when the read can vouch for it. While
  /// [hasMore] pages are left it is still loading, and when the last refresh
  /// failed it is a failure, because the first thing may be waiting behind it.
  factory CatchListState.from(
    CatchAsyncState<List<T>> read, {
    required CatchEmptyReason Function() whenEmpty,
    bool hasMore = false,
  }) {
    switch (read.phase) {
      case CatchAsyncPhase.initialLoading || CatchAsyncPhase.retrying:
        return CatchListLoading<T>();
      case CatchAsyncPhase.terminalError:
        return CatchListFailed<T>(read.error, read.stackTrace);
      case CatchAsyncPhase.data ||
          CatchAsyncPhase.refreshing ||
          CatchAsyncPhase.staleDataWithError:
        if (CatchFilled.of(read.value as List<T>) case final items?) {
          return CatchListReady<T>(
            items,
            refreshing: read.isFetching,
            refreshError: read.error,
          );
        }
        if (read.hasStaleError) {
          return read.retrying
              ? CatchListLoading<T>()
              : CatchListFailed<T>(read.error, read.stackTrace);
        }
        return hasMore ? CatchListLoading<T>() : CatchListEmpty<T>(whenEmpty());
    }
  }
}

final class CatchListLoading<T> extends CatchListState<T> {
  const CatchListLoading();
}

final class CatchListFailed<T> extends CatchListState<T> {
  const CatchListFailed(this.error, [this.stackTrace]);

  final Object? error;
  final StackTrace? stackTrace;
}

final class CatchListEmpty<T> extends CatchListState<T> {
  const CatchListEmpty(this.reason);

  final CatchEmptyReason reason;
}

final class CatchListReady<T> extends CatchListState<T> {
  const CatchListReady(
    this.items, {
    this.refreshing = false,
    this.refreshError,
  });

  final CatchFilled<T> items;

  /// Whether a newer list is on its way behind this one.
  final bool refreshing;

  /// Why the last refresh failed; the rows are from the read before it.
  final Object? refreshError;
}
