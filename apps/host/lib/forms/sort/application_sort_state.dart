import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:flutter/foundation.dart';

/// The piles of Sort, in board order. The first holds everyone nobody has
/// put anywhere yet.
enum HostPileFilter {
  toSort(null),
  maybe(HostApplicationPile.maybe),
  letIn(HostApplicationPile.letIn),
  notNow(HostApplicationPile.notNow);

  const HostPileFilter(this.pile);

  /// The pile it lists; null for To sort.
  final HostApplicationPile? pile;
}

/// Everyone waiting on one form's answer, by pile. A move shows at once,
/// before the server has it.
@immutable
class HostApplicationSortState {
  const HostApplicationSortState({
    this.entries = const <HostFormInboxEntry>[],
    this.moves = const <String, HostApplicationPile?>{},
    this.loading = false,
    this.error,
    this.canLoadMore = false,
    this.loadingMore = false,
    this.loadMoreError,
  });

  /// Everyone read so far, in the order asked for. Each has an application.
  final List<HostFormInboxEntry> entries;

  /// Moves this phone has made that the list does not show yet, by
  /// application.
  final Map<String, HostApplicationPile?> moves;
  final bool loading;
  final Object? error;

  /// More people wait than were read, so the counts are of those read.
  final bool canLoadMore;
  final bool loadingMore;
  final Object? loadMoreError;

  HostApplicationPile? pileOf(HostFormInboxEntry entry) {
    final application = entry.application!;
    return moves.containsKey(application.applicationId)
        ? moves[application.applicationId]
        : application.pile;
  }

  List<HostFormInboxEntry> inTab(HostPileFilter tab) => [
    for (final entry in entries)
      if (pileOf(entry) == tab.pile) entry,
  ];

  int count(HostPileFilter tab) =>
      entries.where((entry) => pileOf(entry) == tab.pile).length;

  /// Where [applicationIds] are now, to put them back there.
  Map<String, HostApplicationPile?> pilesOf(Iterable<String> applicationIds) {
    final wanted = applicationIds.toSet();
    return {
      for (final entry in entries)
        if (wanted.contains(entry.application!.applicationId))
          entry.application!.applicationId: pileOf(entry),
    };
  }
}
