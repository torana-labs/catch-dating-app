import 'dart:async';

import 'package:flutter/foundation.dart';

/// The rows a live paged list shows so far, and the state of its next page.
///
/// Controllers read this instead of Firestore types: the data layer owns the
/// cursors (see `live_paged_query.dart`).
@immutable
class LivePages<T> {
  const LivePages({
    required this.items,
    required this.hasMore,
    this.loadingMore = false,
    this.nextPageError,
    this.nextPageStackTrace,
    this.nothingSaved = false,
  });

  /// Every row of the pages opened so far, in query order, each once.
  final List<T> items;

  /// Whether a further page exists. Stays true while the next page has
  /// failed, so asking for more again retries it.
  final bool hasMore;

  /// Whether the next page is opening.
  final bool loadingMore;

  /// Why the next page failed; the rows above it stay.
  final Object? nextPageError;
  final StackTrace? nextPageStackTrace;

  /// Whether the list is empty only because the device is offline and saved
  /// none of it.
  final bool nothingSaved;

  LivePages<R> map<R>(R Function(T item) convert) => LivePages<R>(
    items: List.unmodifiable(items.map(convert)),
    hasMore: hasMore,
    loadingMore: loadingMore,
    nextPageError: nextPageError,
    nextPageStackTrace: nextPageStackTrace,
    nothingSaved: nothingSaved,
  );
}

/// A live list read one page at a time.
///
/// Listening to [pages] opens the first page; [loadMore] opens the next one
/// (or retries a failed one). Cancelling the subscription closes every
/// page's listener.
abstract interface class LivePager<T> {
  Stream<LivePages<T>> get pages;

  /// Opens the next page, or retries the one that failed. Does nothing while
  /// a page is opening or when no page follows.
  void loadMore();
}

extension LivePagerMap<T> on LivePager<T> {
  /// The same pager with each row converted.
  LivePager<R> map<R>(R Function(T item) convert) =>
      _MappedLivePager(this, convert);

  /// The same pager with only the rows [test] keeps, for a condition the
  /// query cannot hold. Rows left out are still read, so it opens further
  /// pages itself until it has [pageSize] more rows to show, the list ends,
  /// or it has opened [maxPages] pages for one request; asking for more
  /// then carries on from there.
  LivePager<T> where(
    bool Function(T item) test, {
    required int pageSize,
    int maxPages = 5,
  }) => _FilteredLivePager(this, test, pageSize, maxPages);
}

class _FilteredLivePager<T> implements LivePager<T> {
  _FilteredLivePager(this._source, this._test, this._pageSize, this._maxPages)
    : _wanted = _pageSize;

  final LivePager<T> _source;
  final bool Function(T item) _test;
  final int _pageSize;
  final int _maxPages;

  /// Rows to show before the pager stops opening pages itself.
  int _wanted;
  int _shown = 0;

  /// Pages opened for the current request, the first one included.
  int _opened = 1;

  @override
  Stream<LivePages<T>> get pages => _source.pages.map(_filter);

  LivePages<T> _filter(LivePages<T> pages) {
    final items = pages.items.where(_test).toList(growable: false);
    _shown = items.length;
    final carriesOn =
        items.length < _wanted &&
        pages.hasMore &&
        !pages.loadingMore &&
        pages.nextPageError == null &&
        _opened < _maxPages;
    if (carriesOn) {
      _opened++;
      scheduleMicrotask(_source.loadMore);
    }
    return LivePages<T>(
      items: List.unmodifiable(items),
      hasMore: pages.hasMore,
      loadingMore: pages.loadingMore || carriesOn,
      nextPageError: pages.nextPageError,
      nextPageStackTrace: pages.nextPageStackTrace,
      nothingSaved: pages.nothingSaved,
    );
  }

  @override
  void loadMore() {
    _wanted = _shown + _pageSize;
    _opened = 1;
    _source.loadMore();
  }
}

class _MappedLivePager<T, R> implements LivePager<R> {
  _MappedLivePager(this._source, this._convert);

  final LivePager<T> _source;
  final R Function(T item) _convert;

  @override
  Stream<LivePages<R>> get pages =>
      _source.pages.map((pages) => pages.map(_convert));

  @override
  void loadMore() => _source.loadMore();
}
