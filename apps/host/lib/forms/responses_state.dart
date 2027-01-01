import 'package:catch_forms/domain/forms/host_form_analytics.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:flutter/foundation.dart';

/// Where Responses is: reading the answers, or showing them.
enum HostResponsesStatus { loading, content }

/// One form's views: everyone waiting in the team's piles (an application
/// form only), the answers, or each question's answers counted. The link
/// names the view in its `section` query; editing the questions is the form
/// builder's job, a header action away.
enum HostResponsesView { sort, responses, results }

/// The status filters, in board order: All, the review statuses, Offered
/// (a live event offer, not a review status), then Withdrawn.
enum HostResponsesFilter {
  all(null),
  submitted(HostApplicationReviewStatus.submitted),
  inReview(HostApplicationReviewStatus.inReview),
  approved(HostApplicationReviewStatus.approved),
  offered(null),
  waitlisted(HostApplicationReviewStatus.waitlisted),
  declined(HostApplicationReviewStatus.declined),
  withdrawn(HostApplicationReviewStatus.withdrawn);

  const HostResponsesFilter(this.reviewStatus);

  /// The review status this filter lists; null for All and Offered.
  final HostApplicationReviewStatus? reviewStatus;
}

/// Where an opened answer sits in the filtered list it was opened from, so
/// its page can step to the answer before or after it.
@immutable
class HostResponsesQueue {
  const HostResponsesQueue({
    required this.request,
    required this.entryId,
    required this.index,
    this.sortTab,
  });

  /// The list request the answer was opened from.
  final HostFormResponseListRequest request;
  final String entryId;

  /// Where the answer sat when it was opened.
  final int index;

  /// The pile of Sort the answer was opened from; null from the list. The
  /// queue is then that pile, and the answer's page sorts instead of
  /// answering.
  final HostPileFilter? sortTab;

  /// The place of the answer [direction] steps away (-1 before, 1 after).
  /// When the answer has left the list, it steps from where it was.
  int targetIndex(
    List<HostFormInboxEntry> entries,
    int direction, {
    bool hasMore = true,
  }) {
    final current = entries.indexWhere((entry) => entry.entryId == entryId);
    if (current >= 0) return current + direction;
    final target = index + (direction > 0 ? 0 : -1);
    if (direction < 0 && !hasMore && target >= entries.length) {
      return entries.length - 1;
    }
    return target;
  }
}

/// Everything Responses shows, as plain values.
@immutable
class HostResponsesState {
  const HostResponsesState({
    required this.status,
    this.filter,
    this.counts = const <HostResponsesFilter, int>{},
    this.entries = const <HostFormInboxEntry>[],
    this.canLoadMore = false,
    this.loadingMore = false,
    this.loadMoreError,
    this.results = const <HostFormQuestionAggregate>[],
    this.resultsPending = false,
    this.resultsError,
    this.oldestFirst = false,
    this.search = '',
    this.filterCount = 0,
    this.filterSummary,
    this.version,
  });

  final HostResponsesStatus status;

  /// The status listed; null until it is known.
  final HostResponsesFilter? filter;

  /// How many answers each filter holds; empty until they are counted.
  final Map<HostResponsesFilter, int> counts;

  /// The answers, newest first unless [oldestFirst].
  final List<HostFormInboxEntry> entries;
  final bool canLoadMore;
  final bool loadingMore;
  final Object? loadMoreError;

  /// Per-question results of the published version.
  final List<HostFormQuestionAggregate> results;
  final bool resultsPending;

  /// Why the results could not be read.
  final Object? resultsError;

  final bool oldestFirst;

  /// What the list is searched for.
  final String search;

  /// How many filters narrow the list, its status among them.
  final int filterCount;

  /// The version and answers it is narrowed to in one line, as in
  /// "Version 2 · Pace: Easy".
  final String? filterSummary;

  /// The published version listed; null lists every version, and the line
  /// is hidden on a form with no published version.
  final HostResponsesVersion? version;

  /// A search or a filter narrows the list.
  bool get filtered => filterCount > 0 || search.trim().isNotEmpty;
}

/// Which published versions Responses lists.
@immutable
class HostResponsesVersion {
  const HostResponsesVersion({required this.published, this.selected});

  /// The versions of [scope] with [versionId] listed; null for a form with no
  /// published version.
  static HostResponsesVersion? of(
    HostFormResponseVersionScope? scope,
    String? versionId,
  ) => scope?.activeVersionId == null
      ? null
      : HostResponsesVersion(
          published: scope!.publishedVersion,
          selected: versionId == null ? null : numberOf(versionId),
        );

  /// A version id's number, as in form_v3 for version 3.
  static int numberOf(String id) => int.tryParse(id.split('_v').last) ?? 0;

  /// The form's newest published version number.
  final int published;

  /// The version listed; null lists every version.
  final int? selected;
}

/// Each chosen answer as the host reads it, under its question: "Diet: Vegan,
/// Jain".
List<String> hostResponsesAnswerWords(
  List<HostFormResponseFilterOption> options,
  Map<String, Set<String>> answers,
) => [
  for (final MapEntry(key: question, value: chosen)
      in answers.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
    for (final option in options.where(
      (option) => option.questionId == question,
    ))
      '${option.label}: ${(chosen.toList()..sort()).map((value) => option.options[value] ?? value).join(', ')}',
];
