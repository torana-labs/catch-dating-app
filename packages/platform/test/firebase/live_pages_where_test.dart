import 'dart:async';

import 'package:catch_platform/firebase/live_pages.dart';
import 'package:flutter_test/flutter_test.dart';

/// Numbers from 0, two a page, [pageCount] pages; `failAt` names the page
/// that fails once.
class _Numbers implements LivePager<int> {
  _Numbers(this.pageCount, {this.failAt});

  final int pageCount;
  int? failAt;
  int opened = 1;
  late final _controller = StreamController<LivePages<int>>(onListen: _emit);

  @override
  Stream<LivePages<int>> get pages => _controller.stream;

  void _emit() => _controller.add(
    LivePages(
      items: List.generate(opened * 2, (index) => index),
      hasMore: opened < pageCount,
    ),
  );

  @override
  void loadMore() {
    if (opened >= pageCount) return;
    if (failAt == opened + 1) {
      failAt = null;
      _controller.add(
        LivePages(
          items: List.generate(opened * 2, (index) => index),
          hasMore: true,
          nextPageError: StateError('offline'),
        ),
      );
      return;
    }
    opened++;
    _emit();
  }
}

void main() {
  Future<(LivePager<int>, List<LivePages<int>>)> listen(
    _Numbers source,
    bool Function(int) test, {
    int pageSize = 2,
    int maxPages = 5,
  }) async {
    final pager = source.where(test, pageSize: pageSize, maxPages: maxPages);
    final seen = <LivePages<int>>[];
    final subscription = pager.pages.listen(seen.add);
    addTearDown(subscription.cancel);
    await pumpEventQueue();
    return (pager, seen);
  }

  test('keeps reading until it has a page of rows to show', () async {
    final source = _Numbers(20);
    final (pager, seen) = await listen(source, (n) => n % 4 == 0);
    // 0 and 4 are on the first three pages.
    expect(seen.last.items, [0, 4]);
    expect(source.opened, 3);
    expect(seen.first.loadingMore, isTrue);
    expect(seen.last.loadingMore, isFalse);
    expect(seen.last.hasMore, isTrue);

    pager.loadMore();
    await pumpEventQueue();
    expect(seen.last.items, [0, 4, 8, 12]);
    expect(source.opened, 7);
  });

  test('stops after a set number of pages and says there is more', () async {
    final source = _Numbers(20);
    final (pager, seen) = await listen(source, (n) => n == 25);
    expect(source.opened, 5);
    expect(seen.last.items, isEmpty);
    expect(seen.last.hasMore, isTrue);
    expect(seen.last.loadingMore, isFalse);

    pager.loadMore();
    await pumpEventQueue();
    expect(source.opened, 10);
    pager.loadMore();
    await pumpEventQueue();
    expect(seen.last.items, [25]);
  });

  test('ends with the list', () async {
    final source = _Numbers(3);
    final (_, seen) = await listen(source, (n) => n == 5);
    expect(seen.last.items, [5]);
    expect(seen.last.hasMore, isFalse);
    expect(seen.last.loadingMore, isFalse);
  });

  test('a page that fails waits to be asked again', () async {
    final source = _Numbers(20, failAt: 3);
    final (pager, seen) = await listen(source, (n) => n % 4 == 0);
    expect(seen.last.nextPageError, isStateError);
    expect(seen.last.loadingMore, isFalse);
    expect(source.opened, 2);

    pager.loadMore();
    await pumpEventQueue();
    expect(seen.last.nextPageError, isNull);
    expect(seen.last.items, containsAll([0, 4]));
  });
}
