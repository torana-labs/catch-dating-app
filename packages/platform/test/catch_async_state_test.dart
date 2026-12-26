// ignore_for_file: invalid_use_of_internal_member

import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('retry loading outranks the previous error', () {
    final failure = StateError('failed');
    // Riverpod exposes combined refresh states to consumers but keeps this
    // constructor helper package-internal.
    final refreshingError = const AsyncLoading<int>().copyWithPrevious(
      AsyncError<int>(failure, StackTrace.empty),
    );

    final state = catchAsyncStateFromAsyncValue(refreshingError);

    expect(refreshingError.isLoading, isTrue);
    expect(state.status, CatchAsyncStatus.loading);
    expect(state.phase, CatchAsyncPhase.retrying);
    expect(
      catchAsyncBoundaryStatus(refreshingError),
      CatchAsyncBoundaryStatus.loading,
    );
  });

  test('credible refresh data outranks the loading flag', () {
    // Riverpod exposes combined refresh states to consumers but keeps this
    // constructor helper package-internal.
    final refreshingData = const AsyncLoading<int>().copyWithPrevious(
      const AsyncData<int>(7),
    );

    final state = catchAsyncStateFromAsyncValue(refreshingData);

    expect(refreshingData.isLoading, isTrue);
    expect(state.status, CatchAsyncStatus.data);
    expect(state.phase, CatchAsyncPhase.refreshing);
    expect(state.isSettledData, isFalse);
    expect(state.value, 7);
  });

  test('automatic retry is loading until a later attempt resolves', () {
    final failure = StateError('failed');
    final retryingError = AsyncError<int>(
      failure,
      StackTrace.empty,
      retrying: true,
    );
    final retrying = const AsyncLoading<int>().copyWithPrevious(retryingError);

    final state = catchAsyncStateFromAsyncValue(retrying);

    expect(retrying.retrying, isTrue);
    expect(state.status, CatchAsyncStatus.loading);
    expect(state.phase, CatchAsyncPhase.retrying);
    expect(state.error, same(failure));
    expect(
      catchAsyncBoundaryStatus(retrying),
      CatchAsyncBoundaryStatus.loading,
    );
    expect(
      catchAsyncStateFromAsyncValue(const AsyncData<int>(7)).phase,
      CatchAsyncPhase.data,
    );
    expect(
      catchAsyncStateFromAsyncValue(const AsyncData<int>(7)).isSettledData,
      isTrue,
    );
  });

  test('terminal error is distinct from a retrying error', () {
    final failure = StateError('failed');
    final terminal = AsyncError<int>(failure, StackTrace.empty);

    final state = catchAsyncStateFromAsyncValue(terminal);

    expect(state.status, CatchAsyncStatus.error);
    expect(state.phase, CatchAsyncPhase.terminalError);
    expect(state.isTerminalError, isTrue);
    expect(catchAsyncBoundaryStatus(terminal), CatchAsyncBoundaryStatus.error);
  });

  test('retry with credible data never replays its previous error', () {
    final failure = StateError('failed');
    final stale = AsyncError<int>(
      failure,
      StackTrace.empty,
    ).copyWithPrevious(const AsyncData<int>(7));
    final retryingWithData = const AsyncLoading<int>().copyWithPrevious(stale);

    final state = catchAsyncStateFromAsyncValue(retryingWithData);

    expect(retryingWithData.isLoading, isTrue);
    expect(retryingWithData.hasValue, isTrue);
    expect(retryingWithData.hasError, isTrue);
    expect(state.phase, CatchAsyncPhase.staleDataWithError);
    expect(state.isSettledData, isFalse);
    expect(state.retrying, isTrue);
    expect(
      catchAsyncBoundaryStatus(retryingWithData),
      CatchAsyncBoundaryStatus.data,
    );
    expect(
      catchAsyncBoundaryStatus(retryingWithData, retainDataOn: const {}),
      CatchAsyncBoundaryStatus.loading,
    );
  });

  test('stale data preserves its value and refresh error metadata', () {
    final failure = StateError('failed');
    final stale = AsyncError<int>(
      failure,
      StackTrace.empty,
    ).copyWithPrevious(const AsyncData<int>(7));

    final state = catchAsyncStateFromAsyncValue(stale);

    expect(state.status, CatchAsyncStatus.data);
    expect(state.phase, CatchAsyncPhase.staleDataWithError);
    expect(state.value, 7);
    expect(state.error, same(failure));
    expect(catchAsyncBoundaryStatus(stale), CatchAsyncBoundaryStatus.error);
    expect(
      catchAsyncBoundaryStatus(
        stale,
        retainDataOn: const {
          CatchAsyncBoundaryMode.refresh,
          CatchAsyncBoundaryMode.error,
        },
      ),
      CatchAsyncBoundaryStatus.data,
    );
  });

  test('whenData transforms the value and keeps every phase', () {
    final failure = StateError('failed');
    int length(String value) => value.length;
    final states = [
      const CatchAsyncState<String>.loading(),
      CatchAsyncState<String>.retrying(failure),
      const CatchAsyncState<String>.data('four'),
      const CatchAsyncState<String>.refreshing('four'),
      CatchAsyncState<String>.staleData('four', failure, null, true),
      CatchAsyncState<String>.error(failure),
    ];

    for (final state in states) {
      final mapped = state.whenData(length);
      expect(mapped.phase, state.phase);
      expect(mapped.status, state.status);
      expect(mapped.error, state.error);
      expect(mapped.retrying, state.retrying);
      expect(mapped.value, state.value == null ? isNull : 4);
    }
  });

  test('isFetching matches the source loading flag in every state', () {
    final failure = StateError('failed');
    final error = AsyncError<int>(failure, StackTrace.empty);
    final staleError = error.copyWithPrevious(const AsyncData<int>(7));
    final sources = <AsyncValue<int>>[
      const AsyncLoading<int>(),
      const AsyncData<int>(7),
      error,
      staleError,
      const AsyncLoading<int>().copyWithPrevious(const AsyncData<int>(7)),
      const AsyncLoading<int>().copyWithPrevious(error),
      const AsyncLoading<int>().copyWithPrevious(staleError),
    ];

    for (final source in sources) {
      expect(
        catchAsyncStateFromAsyncValue(source).isFetching,
        source.isLoading,
        reason: '$source',
      );
    }
  });
}
