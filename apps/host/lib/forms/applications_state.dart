import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:flutter/foundation.dart';

/// Where Applications is: still reading, or showing who is waiting.
enum HostApplicationsStatus { loading, content }

/// The people waiting on one form, the longest wait first.
@immutable
class HostApplicationsGroup {
  const HostApplicationsGroup({
    required this.formId,
    required this.formTitle,
    required this.entries,
  });

  final String? formId;

  /// Null for applications that came with no form of the organizer's own, as
  /// an import does.
  final String? formTitle;
  final List<HostFormInboxEntry> entries;
}

/// Everything Applications shows, as plain values.
@immutable
class HostApplicationsState {
  const HostApplicationsState({
    required this.status,
    this.groups = const <HostApplicationsGroup>[],
    this.canLoadMore = false,
    this.loadingMore = false,
    this.loadMoreFailed = false,
  });

  /// [waiting] put under their forms: the form with the longest wait first,
  /// and the longest wait first in each.
  factory HostApplicationsState.of(
    Iterable<HostFormInboxEntry> waiting, {
    bool canLoadMore = false,
    bool loadingMore = false,
    bool loadMoreFailed = false,
  }) {
    final entries = waiting.toList()
      ..sort((a, b) => a.submittedAt.compareTo(b.submittedAt));
    final byForm = <String?, List<HostFormInboxEntry>>{};
    for (final entry in entries) {
      (byForm[entry.response?.formId] ??= []).add(entry);
    }
    return HostApplicationsState(
      status: HostApplicationsStatus.content,
      groups: List.unmodifiable([
        for (final MapEntry(key: formId, value: entries) in byForm.entries)
          HostApplicationsGroup(
            formId: formId,
            formTitle: entries.first.response?.formTitle,
            entries: List.unmodifiable(entries),
          ),
      ]),
      canLoadMore: canLoadMore,
      loadingMore: loadingMore,
      loadMoreFailed: loadMoreFailed,
    );
  }

  final HostApplicationsStatus status;
  final List<HostApplicationsGroup> groups;

  /// More people wait than the ones listed.
  final bool canLoadMore;
  final bool loadingMore;
  final bool loadMoreFailed;

  /// How many wait, or null until every one is listed.
  int? get total =>
      status == HostApplicationsStatus.loading || canLoadMore || loadingMore
      ? null
      : groups.fold<int>(0, (total, group) => total + group.entries.length);
}
