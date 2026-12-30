import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/catch_list_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';

CatchEmptyReason _none() => const CatchEmptyReason.allClear(title: 'None');

String _read(CatchAsyncState<List<int>> read, {bool hasMore = false}) =>
    switch (CatchListState.from(read, whenEmpty: _none, hasMore: hasMore)) {
      CatchListLoading() => 'loading',
      CatchListFailed(:final error) => 'failed $error',
      CatchListEmpty(:final reason) => 'empty ${reason.title}',
      CatchListReady(:final items, :final refreshing, :final refreshError) =>
        'ready ${items.length} $refreshing $refreshError',
    };

void main() {
  test('each phase of a read lands in one of the four', () {
    expect(_read(const CatchAsyncState.loading()), 'loading');
    expect(_read(const CatchAsyncState.retrying('x')), 'loading');
    expect(_read(const CatchAsyncState.error('x')), 'failed x');
    expect(_read(const CatchAsyncState.data([])), 'empty None');
    expect(_read(const CatchAsyncState.refreshing([])), 'empty None');
    expect(_read(const CatchAsyncState.data([1])), 'ready 1 false null');
    expect(_read(const CatchAsyncState.refreshing([1])), 'ready 1 true null');
    expect(_read(const CatchAsyncState.staleData([1], 'x')), 'ready 1 false x');
  });

  test('a list is only called empty when the read can vouch for it', () {
    // The first page is empty but more are left.
    expect(_read(const CatchAsyncState.data([]), hasMore: true), 'loading');
    // The list was empty before a refresh that failed.
    expect(_read(const CatchAsyncState.staleData([], 'x')), 'failed x');
    expect(
      _read(const CatchAsyncState.staleData([], 'x', null, true)),
      'loading',
    );
  });
}
