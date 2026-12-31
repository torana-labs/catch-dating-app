import 'dart:async';

import 'package:catch_forms/data/host_application_repository.dart';
import 'package:catch_forms/data/read_models/host_response_summary_reads.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/host_form_operations_controller.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_host_app/forms/sort/pile_moves.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'application_sort_controller.g.dart';

/// Everyone on [request]'s form whom nobody has answered yet, in the piles
/// the organizer's team shares. The list is live, so a teammate's move shows
/// here too. A move changes only the pile: nobody is told.
@riverpod
class HostApplicationSortController extends _$HostApplicationSortController {
  /// The review statuses nobody has answered.
  static const _open = [
    HostApplicationReviewStatus.submitted,
    HostApplicationReviewStatus.inReview,
  ];

  late final _moves = HostPileMoves(_publish);
  List<HostFormInboxEntry> _entries = const [];

  /// The list is read live, so it shows every move in the end.
  bool get _live => HostResponseSummaryReads.supports(_requests.first);

  Iterable<HostFormResponseListRequest> get _requests =>
      _open.map(request.waitingAs);

  @override
  HostApplicationSortState build(HostFormResponseListRequest request) {
    ref.onDispose(_moves.stop);
    final reads = [
      for (final request in _requests)
        catchAsyncStateFromAsyncValue(
          ref.watch(hostFormResponsesControllerProvider(request)),
        ),
    ];
    final pages = [for (final read in reads) ?read.value];
    final byId = <String, HostFormInboxEntry>{
      for (final page in pages)
        for (final entry in page.inboxEntries)
          if (entry.application case final application?)
            application.applicationId: entry,
    };
    _entries = byId.values.toList()
      ..sort((a, b) {
        final byTime = a.submittedAt.compareTo(b.submittedAt);
        final order = byTime != 0 ? byTime : a.entryId.compareTo(b.entryId);
        return request.oldestFirst ? order : -order;
      });
    if (_live) {
      _moves.follow({
        for (final MapEntry(:key, :value) in byId.entries)
          key: value.application!.pile,
      });
    }
    return _state(reads, pages);
  }

  HostApplicationSortState _state(
    List<CatchAsyncState<HostFormResponsesState>> reads,
    List<HostFormResponsesState> pages,
  ) => HostApplicationSortState(
    entries: List.unmodifiable(_entries),
    moves: _moves.current,
    loading: pages.length < reads.length,
    error: reads.map((read) => read.error).nonNulls.firstOrNull,
    canLoadMore: pages.any((page) => page.canLoadMore),
    loadingMore: pages.any((page) => page.loadingMore),
    loadMoreError: pages.map((page) => page.loadMoreError).nonNulls.firstOrNull,
  );

  /// Puts each application in its pile, null for back to sort, and keeps the
  /// team's note on those in [notes]. They move at once, and go back if the
  /// server does not have them. Answers those it did not save, and why.
  Future<Map<String, HostApplicationSortOutcome>> move(
    Map<String, HostApplicationPile?> piles, {
    Map<String, HostApplicationNote> notes = const {},
  }) => _moves.run(
    piles,
    before: state.pilesOf(piles.keys),
    saved: HostApplicationSortOutcome.saved,
    live: _live,
    send: () => ref
        .read(hostApplicationRepositoryProvider)
        .sortApplications(
          organizerId: request.organizerId,
          moves: [
            for (final MapEntry(:key, :value) in piles.entries)
              HostApplicationMove(
                applicationId: key,
                pile: value,
                note: notes[key],
              ),
          ],
        ),
  );

  void _publish() {
    if (!ref.mounted) return;
    state = HostApplicationSortState(
      entries: state.entries,
      moves: _moves.current,
      loading: state.loading,
      error: state.error,
      canLoadMore: state.canLoadMore,
      loadingMore: state.loadingMore,
      loadMoreError: state.loadMoreError,
    );
  }

  void loadMore() {
    for (final request in _requests) {
      unawaited(
        ref
            .read(hostFormResponsesControllerProvider(request).notifier)
            .loadMore(),
      );
    }
  }

  void retry() {
    for (final request in _requests) {
      ref.read(hostFormResponsesControllerProvider(request).notifier).retry();
    }
  }
}
