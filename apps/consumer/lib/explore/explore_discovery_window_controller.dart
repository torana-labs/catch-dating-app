import 'package:catch_discovery/data/event_discovery_repository.dart';
import 'package:catch_events/data/external_event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/external_event.dart';
import 'package:catch_platform/cache/cache_policy.dart';
import 'package:catch_platform/firebase/cursor_page.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'explore_discovery_window_controller.g.dart';

@immutable
class ExploreDiscoveryWindowRequest {
  const ExploreDiscoveryWindowRequest({
    required this.internalQuery,
    required this.externalQuery,
  });

  final EventDiscoveryQuery internalQuery;
  final ExternalEventDiscoveryQuery externalQuery;

  @override
  bool operator ==(Object other) {
    return other is ExploreDiscoveryWindowRequest &&
        other.internalQuery == internalQuery &&
        other.externalQuery == externalQuery;
  }

  @override
  int get hashCode => Object.hash(internalQuery, externalQuery);
}

@immutable
class ExploreDiscoveryWindowState {
  const ExploreDiscoveryWindowState({
    required this.internalEvents,
    required this.externalEvents,
    required this.hasMoreInternal,
    required this.hasMoreExternal,
    this.internalCursor,
    this.externalCursor,
    this.isLoadingMore = false,
  });

  final List<Event> internalEvents;
  final List<ExternalEvent> externalEvents;
  final PageCursor<Event>? internalCursor;
  final PageCursor<ExternalEvent>? externalCursor;
  final bool hasMoreInternal;
  final bool hasMoreExternal;
  final bool isLoadingMore;

  bool get hasMore => hasMoreInternal || hasMoreExternal;
  bool get isExhaustive => !hasMore;

  ExploreDiscoveryWindowState copyWith({bool? isLoadingMore}) {
    return ExploreDiscoveryWindowState(
      internalEvents: internalEvents,
      externalEvents: externalEvents,
      internalCursor: internalCursor,
      externalCursor: externalCursor,
      hasMoreInternal: hasMoreInternal,
      hasMoreExternal: hasMoreExternal,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

/// Cursor-accumulated internal + external discovery window for Explore.
///
/// The provider family key is the normalized query pair. Changing city,
/// filter, time scope, cohort, or distance therefore creates a fresh first
/// page; loading more mutates only that exact query window.
@riverpod
class ExploreDiscoveryWindow extends _$ExploreDiscoveryWindow {
  /// How many pages are shown. A refresh reads as many again, so a list a
  /// guest scrolled down keeps its length and their place in it.
  int _pages = 1;

  @override
  Future<ExploreDiscoveryWindowState> build(
    ExploreDiscoveryWindowRequest request,
  ) async {
    ref.retain(CachePolicies.discovery);
    final internal = ref.watch(eventDiscoveryRepositoryProvider);
    final external = ref.watch(externalEventRepositoryProvider);
    final pages = _pages;
    var window = await _nextPage(internal, external, null);
    for (var page = 1; page < pages && window.hasMore; page++) {
      window = await _nextPage(internal, external, window);
    }
    return window;
  }

  /// [shown] with the next page of each source that has one, or the first
  /// page of both.
  Future<ExploreDiscoveryWindowState> _nextPage(
    EventDiscoveryRepository internal,
    ExternalEventRepository external,
    ExploreDiscoveryWindowState? shown,
  ) async {
    final (internalPage, externalPage) = await (
      shown?.hasMoreInternal ?? true
          ? internal.fetchDiscoverableEventsPage(
              request.internalQuery,
              startAfter: shown?.internalCursor,
            )
          : Future.value(CursorPage.empty<Event, PageCursor<Event>>()),
      shown?.hasMoreExternal ?? true
          ? external.fetchDiscoverableExternalEventsPage(
              request.externalQuery,
              startAfter: shown?.externalCursor,
            )
          : Future.value(
              CursorPage.empty<ExternalEvent, PageCursor<ExternalEvent>>(),
            ),
    ).wait;
    return ExploreDiscoveryWindowState(
      internalEvents: _mergeById(
        shown?.internalEvents ?? const [],
        internalPage.items,
        idOf: (event) => event.id,
      ),
      externalEvents: _mergeById(
        shown?.externalEvents ?? const [],
        externalPage.items,
        idOf: (event) => event.id,
      ),
      internalCursor: internalPage.nextCursor,
      externalCursor: externalPage.nextCursor,
      hasMoreInternal: internalPage.hasMore,
      hasMoreExternal: externalPage.hasMore,
    );
  }

  Future<void> loadNext() async {
    final current = state.asData?.value;
    if (current == null || current.isLoadingMore || !current.hasMore) return;

    state = AsyncData(current.copyWith(isLoadingMore: true));
    try {
      final next = await _nextPage(
        ref.read(eventDiscoveryRepositoryProvider),
        ref.read(externalEventRepositoryProvider),
        current,
      );
      _pages++;
      state = AsyncData(next);
    } catch (_) {
      state = AsyncData(current.copyWith(isLoadingMore: false));
      rethrow;
    }
  }
}

List<T> _mergeById<T>(
  List<T> current,
  List<T> next, {
  required Object Function(T item) idOf,
}) {
  final seen = <Object>{};
  return List.unmodifiable([
    for (final item in [...current, ...next])
      if (seen.add(idOf(item))) item,
  ]);
}
