import 'dart:async';

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/data/read_models/host_event_summary_reads.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_platform/firebase/cursor_page.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_events_timeline_controller.g.dart';

@riverpod
PrivateEventSetupRepository privateEventSetupTimelineRepository(Ref ref) {
  ref.watch(authenticatedSessionProvider);
  return PrivateEventSetupRepository(
    ref.read(firebaseFunctionsProvider),
    summaries: ref.watch(hostEventSummaryReadsProvider),
  );
}

/// The organizer's unpublished events starting on or after [from], soonest
/// first, as a listener: a draft saved, published or cancelled in Create or
/// a workspace shows on return without a reread.
@riverpod
Stream<HostEventDraftWindow> hostEventDrafts(
  Ref ref,
  String organizerId,
  DateTime from,
) => ref
    .watch(privateEventSetupTimelineRepositoryProvider)
    .watchDrafts(organizerId: organizerId, from: from);

@immutable
class HostEventsTimelineRequest {
  const HostEventsTimelineRequest({
    required this.organizerId,
    required this.sessionBoundary,
    required this.session,
  });

  final String organizerId;
  final DateTime sessionBoundary;
  final AuthenticatedSession? session;

  @override
  bool operator ==(Object other) =>
      other is HostEventsTimelineRequest &&
      other.organizerId == organizerId &&
      other.sessionBoundary == sessionBoundary &&
      identical(other.session, session);

  @override
  int get hashCode => Object.hash(organizerId, sessionBoundary, session);
}

/// The organizer's past and cancelled events read so far. The Upcoming list
/// has its own listener (`watchActiveEventsForOrganizerProvider`).
@immutable
class HostEventsTimelineData {
  const HostEventsTimelineData({
    required this.pastEvents,
    required this.pastCursor,
    required this.hasMorePast,
    this.cancelledEvents = const <Event>[],
    this.cancelledCursor,
    this.hasMoreCancelled = false,
    this.historyInitialized = true,
    this.loadingMorePast = false,
    this.pastError,
    this.pastStackTrace,
  });

  final List<Event> pastEvents;
  final List<Event> cancelledEvents;
  final PageCursor<Event>? pastCursor;
  final PageCursor<Event>? cancelledCursor;
  final bool hasMorePast;
  final bool hasMoreCancelled;

  /// Whether both first pages have been read.
  final bool historyInitialized;
  final bool loadingMorePast;
  final Object? pastError;
  final StackTrace? pastStackTrace;

  bool get hasMoreHistory => hasMorePast || hasMoreCancelled;
  bool get canLoadMorePast =>
      historyInitialized && hasMoreHistory && !loadingMorePast;

  HostEventsTimelineData copyWith({
    List<Event>? pastEvents,
    List<Event>? cancelledEvents,
    PageCursor<Event>? pastCursor,
    bool clearPastCursor = false,
    PageCursor<Event>? cancelledCursor,
    bool clearCancelledCursor = false,
    bool? hasMorePast,
    bool? hasMoreCancelled,
    bool? historyInitialized,
    bool? loadingMorePast,
    Object? pastError,
    StackTrace? pastStackTrace,
    bool clearPastError = false,
  }) => HostEventsTimelineData(
    pastEvents: pastEvents ?? this.pastEvents,
    cancelledEvents: cancelledEvents ?? this.cancelledEvents,
    pastCursor: clearPastCursor ? null : pastCursor ?? this.pastCursor,
    cancelledCursor: clearCancelledCursor
        ? null
        : cancelledCursor ?? this.cancelledCursor,
    hasMorePast: hasMorePast ?? this.hasMorePast,
    hasMoreCancelled: hasMoreCancelled ?? this.hasMoreCancelled,
    historyInitialized: historyInitialized ?? this.historyInitialized,
    loadingMorePast: loadingMorePast ?? this.loadingMorePast,
    pastError: clearPastError ? null : pastError ?? this.pastError,
    pastStackTrace: clearPastError
        ? null
        : pastStackTrace ?? this.pastStackTrace,
  );
}

@riverpod
class HostEventsTimelineController extends _$HostEventsTimelineController {
  int _generation = 0;

  @override
  Future<HostEventsTimelineData> build(
    HostEventsTimelineRequest request,
  ) async {
    final generation = ++_generation;
    ref.onDispose(() => ++_generation);
    // Account changes must invalidate published reads even when private setup
    // is disabled. Capture every dependency before starting asynchronous work.
    final identity = switch (ref.watch(authenticatedSessionProvider)) {
      AsyncValue(isLoading: true) => null,
      AsyncData(:final value) => value,
      AsyncError(:final error, :final stackTrace)
          when request.session == null =>
        Error.throwWithStackTrace(error, stackTrace),
      AsyncLoading() || AsyncError() => null,
    };
    if (identity == null || !identical(request.session, identity)) {
      // A caller switches families when its opaque session changes. The old
      // family may briefly retain a listener, but must start no new reads.
      return Completer<HostEventsTimelineData>().future;
    }
    final previous = catchAsyncStateFromAsyncValue(state).value;
    final repository = ref.watch(eventRepositoryProvider);
    // Both reads start together; each already has an error handler.
    final past = _capture(
      () => repository.fetchPastEventsPage(
        organizerId: request.organizerId,
        sessionBoundary: request.sessionBoundary,
      ),
    );
    final cancelled = _capture(
      () =>
          repository.fetchCancelledEventsPage(organizerId: request.organizerId),
    );
    unawaited(_finishInitialHistory(generation, future, past, cancelled));
    // Events already listed stay while they are read again.
    return HostEventsTimelineData(
      pastEvents: previous?.pastEvents ?? const [],
      cancelledEvents: previous?.cancelledEvents ?? const [],
      pastCursor: previous?.pastCursor,
      cancelledCursor: previous?.cancelledCursor,
      hasMorePast: previous?.hasMorePast ?? false,
      hasMoreCancelled: previous?.hasMoreCancelled ?? false,
      historyInitialized: false,
      loadingMorePast: true,
    );
  }

  Future<void> _finishInitialHistory(
    int generation,
    Future<HostEventsTimelineData> initial,
    Future<AsyncValue<CursorPage<Event, PageCursor<Event>>>> past,
    Future<AsyncValue<CursorPage<Event, PageCursor<Event>>>> cancelled,
  ) async {
    // build owns the first AsyncData. History must not be overwritten by its
    // later completion, including when every repository answers immediately.
    await initial;
    final pastResult = await past;
    final cancelledResult = await cancelled;
    final latest = _currentData(generation);
    if (latest == null) return;
    // A failed source keeps what it listed before; the other is replaced.
    final failure = pastResult.hasError ? pastResult : cancelledResult;
    state = AsyncData(
      _appendPast(
        latest.copyWith(
          pastEvents: pastResult.hasError ? null : const [],
          cancelledEvents: cancelledResult.hasError ? null : const [],
        ),
        pastResult.asData?.value,
        cancelledResult.asData?.value,
      ).copyWith(
        loadingMorePast: false,
        historyInitialized: !failure.hasError,
        pastError: failure.error,
        pastStackTrace: failure.stackTrace,
      ),
    );
  }

  /// Reads the next older page, or again the one that failed.
  Future<void> loadMorePast() async {
    if (!ref.mounted) return;
    final generation = _generation;
    final current = _currentData(generation);
    if (current == null || !current.canLoadMorePast) return;
    final request = this.request;
    final repository = ref.read(eventRepositoryProvider);
    state = AsyncData(
      current.copyWith(loadingMorePast: true, clearPastError: true),
    );
    try {
      final page = current.hasMorePast
          ? await repository.fetchPastEventsPage(
              organizerId: request.organizerId,
              sessionBoundary: request.sessionBoundary,
              startAfter: current.pastCursor,
            )
          : null;
      if (_currentData(generation) == null) return;
      final cancelledPage = current.hasMoreCancelled
          ? await repository.fetchCancelledEventsPage(
              organizerId: request.organizerId,
              startAfter: current.cancelledCursor,
            )
          : null;
      final latest = _currentData(generation);
      if (latest == null) return;
      state = AsyncData(
        _appendPast(
          latest,
          page,
          cancelledPage,
        ).copyWith(loadingMorePast: false),
      );
    } on Object catch (error, stackTrace) {
      final latest = _currentData(generation);
      if (latest == null) return;
      state = AsyncData(
        latest.copyWith(
          loadingMorePast: false,
          pastError: error,
          pastStackTrace: stackTrace,
        ),
      );
    }
  }

  // A page response updates the latest state, never a pre-await snapshot, and
  // only while the same session and read are current.
  HostEventsTimelineData? _currentData(int generation) =>
      ref.mounted &&
          generation == _generation &&
          identical(
            request.session,
            ref.read(authenticatedSessionProvider).asData?.value,
          )
      ? state.asData?.value
      : null;
}

// Capture synchronous throws as well as asynchronous failures immediately, so
// reads started together cannot report an unhandled error.
Future<AsyncValue<T>> _capture<T>(Future<T> Function() read) async {
  try {
    return AsyncData(await read());
  } on Object catch (error, stackTrace) {
    return AsyncError(error, stackTrace);
  }
}

HostEventsTimelineData _appendPast(
  HostEventsTimelineData current,
  CursorPage<Event, PageCursor<Event>>? page,
  CursorPage<Event, PageCursor<Event>>? cancelledPage,
) => current.copyWith(
  pastEvents: page == null
      ? current.pastEvents
      : _mergeEvents(current.pastEvents, page.items),
  pastCursor: page?.nextCursor,
  clearPastCursor: page != null && page.nextCursor == null,
  hasMorePast: page?.hasMore,
  cancelledEvents: cancelledPage == null
      ? current.cancelledEvents
      : _mergeEvents(current.cancelledEvents, cancelledPage.items),
  cancelledCursor: cancelledPage?.nextCursor,
  clearCancelledCursor:
      cancelledPage != null && cancelledPage.nextCursor == null,
  hasMoreCancelled: cancelledPage?.hasMore,
  clearPastError: true,
);

List<Event> _mergeEvents(Iterable<Event> current, Iterable<Event> next) {
  final byId = <String, Event>{
    for (final event in current) event.id: event,
    for (final event in next) event.id: event,
  };
  return List.unmodifiable(byId.values);
}
