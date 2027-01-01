import 'package:catch_forms/domain/forms/host_form_analytics.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/form_samples.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The Responses view: a search with the filters inside it, then the answers
/// under a heading that says which they are, with their order at its end.
class HostResponsesBody extends StatelessWidget {
  const HostResponsesBody({
    super.key,
    required this.state,
    required this.now,
    required this.onSearch,
    required this.onOpen,
    required this.onLoadMore,
    this.onSort,
    this.onFilters,
    this.failed,
  });

  /// Why there is nothing to show: the answers didn't load.
  final CatchData<List<HostFormInboxEntry>>? failed;

  final HostResponsesState state;

  /// The clock "2 days ago" reads from.
  final DateTime now;

  /// Lists the answers of people whose name has these letters.
  final ValueChanged<String> onSearch;
  final ValueChanged<HostFormInboxEntry> onOpen;
  final VoidCallback onLoadMore;

  /// Opens the sort choice: newest or oldest first.
  final VoidCallback? onSort;

  /// Opens the filters: the status, the version and the answers.
  final VoidCallback? onFilters;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filter = state.filter;
    final title = filter == null || filter == HostResponsesFilter.all
        ? l10n.hostFormsResponsesAllTitle
        : hostResponsesFilterText(l10n, filter);
    // What narrows the list beside its status, or the version it lists.
    final footnote =
        state.filterSummary ??
        switch (state.version) {
          null => null,
          HostResponsesVersion(selected: null) =>
            l10n.hostAudienceResponsesAllVersions,
          HostResponsesVersion(:final selected?) =>
            l10n.hostAudienceResultsVersion(version: selected),
        };
    final empty = state.entries.isEmpty && !state.canLoadMore;
    final moreFailed = state.loadMoreError != null;
    return CatchDataBody<List<HostFormInboxEntry>>(
      header: failed != null
          ? null
          : CatchSearchField(
              key: const ValueKey<String>('host-responses-search'),
              copy: catchSearchFieldCopy(l10n),
              value: state.search,
              contractExemption:
                  'A name to look for in the answers; nothing keeps it.',
              placeholder: l10n.hostFormsResponsesSearch,
              semanticLabel: l10n.hostFormsResponsesSearch,
              onChanged: onSearch,
              filterCount: state.filterCount,
              onFilter: onFilters,
            ),
      data:
          failed ??
          (state.status == HostResponsesStatus.loading
              ? const CatchData.loading()
              : !empty
              ? CatchData.ready(state.entries)
              : CatchData.empty(
                  CatchEmptyState(
                    key: const ValueKey<String>('host-responses-empty'),
                    icon: CatchIcons.document,
                    title: state.filtered
                        ? l10n.hostFormResponsesNoMatchesTitle
                        : l10n.hostFormResponsesEmptyTitle,
                    message: state.filtered
                        ? l10n.hostFormResponsesNoMatchesBody
                        : l10n.hostFormResponsesEmptyBody,
                  ),
                )),
      sample: hostFormEntriesSample,
      sectionsBuilder: (entries) => [
        CatchSection(
          title: title,
          action: onSort == null
              ? null
              : CatchSectionAction(
                  label: state.oldestFirst
                      ? l10n.hostApplicationsSortOldest
                      : l10n.hostApplicationsSortNewest,
                  onPressed: onSort,
                ),
          empty: l10n.hostSortNobodySoFar,
          more: state.canLoadMore || state.loadingMore || moreFailed
              ? CatchSectionMore(
                  label: moreFailed
                      ? l10n.sharedActionTryAgain
                      : l10n.hostFormsResponsesMore,
                  error: moreFailed ? l10n.hostFormsLoadMoreFailed : null,
                  status: state.loadingMore
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: onLoadMore,
                )
              : null,
          footer: footnote == null
              ? null
              : CatchText(
                  footnote,
                  key: const ValueKey<String>('host-responses-footnote'),
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
          children: [
            for (final entry in entries)
              HostFormResponseRow(
                key: ValueKey<String>('host-responses-${entry.entryId}'),
                entry: entry,
                now: now,
                onTap: () => onOpen(entry),
              ),
          ],
        ),
      ],
    );
  }
}

/// What a status is called, in its filter and over the answers that have it.
String hostResponsesFilterText(
  AppLocalizations l10n,
  HostResponsesFilter filter,
) => switch (filter) {
  HostResponsesFilter.all => l10n.hostFormsFilterAll,
  HostResponsesFilter.offered => l10n.hostFormsOfferStatusOffered,
  _ => hostFormReviewText(l10n, filter.reviewStatus!),
};

/// The Results view: each question's answers counted, or why there is
/// nothing yet.
class HostResponsesResultsBody extends StatelessWidget {
  const HostResponsesResultsBody({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final HostResponsesState state;

  /// Counts the answers again after that failed.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<List<HostFormQuestionAggregate>>(
      data: state.resultsError != null
          ? catchDataFailed(
              context,
              state.resultsError!,
              failed: l10n.hostFormsResponsesLoadFailed,
              errorContext: AppErrorContext.formResponses,
              onRetry: onRetry,
            )
          : state.resultsPending
          ? const CatchData.loading()
          : state.results.isEmpty
          ? CatchData.empty(
              CatchEmptyState(
                icon: CatchIcons.document,
                title: l10n.hostFormsResultsEmpty,
              ),
            )
          : CatchData.ready(state.results),
      sample: hostFormResultsSample,
      sectionsBuilder: (questions) => [
        for (final question in questions)
          CatchSection(
            key: ValueKey<String>('host-results-${question.questionId}'),
            title: question.label,
            note: l10n.hostFormsResultsAnswers(count: question.responseCount),
            empty:
                hostResponsesNumeric(l10n, question) ??
                l10n.hostFormsResultsPrivate,
            children: [
              for (final choice in question.choiceCounts)
                CatchFactRow(label: choice.label, value: '${choice.count}'),
            ],
          ),
      ],
    );
  }
}

/// A number question's range; null when it has none.
String? hostResponsesNumeric(
  AppLocalizations l10n,
  HostFormQuestionAggregate question,
) {
  final min = question.numericMin;
  final max = question.numericMax;
  if (question.numericCount == 0 || min == null || max == null) return null;
  return l10n.hostFormsResultsRange(
    average: (question.numericSum / question.numericCount).toStringAsFixed(1),
    min: '$min',
    max: '$max',
  );
}
