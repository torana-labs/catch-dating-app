import 'package:catch_forms/domain/forms/host_form_analytics.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/responses_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The Responses view in board order: the status filter, the sort and the
/// version and answer filters with what they narrow to, the answers and
/// Load more. The screen's switcher sits above it, in the header.
class HostResponsesBody extends StatelessWidget {
  const HostResponsesBody({
    super.key,
    required this.state,
    required this.now,
    required this.onFilter,
    required this.onOpen,
    required this.onLoadMore,
    required this.onRetry,
    required this.onShowAll,
    required this.onShare,
    this.onSort,
    this.onFilters,
    this.onClearFilters,
    this.onOpenQuery,
  });

  final HostResponsesState state;

  /// The clock "2 days ago" reads from.
  final DateTime now;
  final ValueChanged<HostResponsesFilter> onFilter;
  final ValueChanged<HostFormInboxEntry> onOpen;
  final VoidCallback onLoadMore;

  /// Reads the answers again after a failure.
  final VoidCallback onRetry;

  /// Takes every filter off, the status too.
  final VoidCallback onShowAll;

  /// Opens the ways to share the form.
  final VoidCallback onShare;

  /// Opens the sort choice: newest or oldest first.
  final VoidCallback? onSort;

  /// Opens the version and answer filters.
  final VoidCallback? onFilters;

  /// Clears the version and answer filters.
  final VoidCallback? onClearFilters;

  /// Opens Filter by answers on the live version; null hides it.
  final VoidCallback? onOpenQuery;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filter = state.filter;
    final empty =
        state.status == HostResponsesStatus.content &&
        state.entries.isEmpty &&
        !state.canLoadMore &&
        !state.loadingMore &&
        state.loadMoreError == null;
    final noMatch = empty && state.filtered;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      body: switch (state.status) {
        HostResponsesStatus.error => CatchLocalizedErrorState(
          state.error ?? StateError('Responses could not be read'),
          title: l10n.loadFailedResponses,
          context: AppErrorContext.formResponses,
          onRetry: onRetry,
        ),
        _ when noMatch => CatchEmptyState.because(
          key: const ValueKey<String>('host-responses-empty'),
          CatchEmptyReason.noMatch(
            title: l10n.hostFormResponsesNoMatchesTitle,
            clear: CatchEmptyAction(
              label: l10n.emptyResponsesFilterWithNoMatchAction,
              onPressed: onShowAll,
            ),
          ),
          icon: CatchIcons.search,
        ),
        _ when empty => CatchEmptyState.because(
          key: const ValueKey<String>('host-responses-empty'),
          CatchEmptyReason.firstUse(
            title: l10n.hostFormResponsesEmptyTitle,
            message: l10n.emptyResponsesBody,
            action: CatchEmptyAction(
              label: l10n.hostFormShare,
              onPressed: onShare,
            ),
          ),
          icon: CatchIcons.document,
        ),
        _ => null,
      },
      children: [
        if (filter != null)
          CatchPageTabBar<HostResponsesFilter>.segmented(
            selected: filter,
            size: CatchPageTabBarSize.sm,
            fill: false,
            label: l10n.hostFormsResponsesShow,
            options: [
              for (final option in HostResponsesFilter.values)
                CatchOption(
                  value: option,
                  label: switch (option) {
                    HostResponsesFilter.all => l10n.hostFormsFilterAll,
                    HostResponsesFilter.offered =>
                      l10n.hostFormsOfferStatusOffered,
                    _ => hostFormReviewText(l10n, option.reviewStatus!),
                  },
                  count: state.counts[option],
                ),
            ],
            onChanged: onFilter,
          ),
        if (onSort != null ||
            onOpenQuery != null ||
            (state.canFilter && onFilters != null))
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            children: [
              if (onSort != null)
                CatchChip.filter(
                  key: const ValueKey<String>('host-responses-sort'),
                  label: state.oldestFirst
                      ? l10n.hostApplicationsSortOldest
                      : l10n.hostApplicationsSortNewest,
                  leading: CatchIcon(CatchIcons.sort),
                  size: CatchChipSize.sm,
                  onPressed: onSort,
                ),
              if (state.canFilter && onFilters != null)
                CatchChip.filter(
                  key: const ValueKey<String>('host-responses-filters'),
                  label: state.filterCount == 0
                      ? l10n.hostCustomersFilters
                      : l10n.hostFormsResponsesFiltersCount(
                          count: state.filterCount,
                        ),
                  leading: CatchIcon(CatchIcons.filters),
                  size: CatchChipSize.sm,
                  onPressed: onFilters,
                ),
              // The message for no match offers the same thing.
              if (state.filterCount > 0 && onClearFilters != null && !noMatch)
                CatchChip.filter(
                  key: const ValueKey<String>('host-responses-clear'),
                  label: l10n.hostCustomersClearFilter,
                  leading: CatchIcon(CatchIcons.close),
                  size: CatchChipSize.sm,
                  onPressed: onClearFilters,
                ),
              if (onOpenQuery != null)
                CatchChip.filter(
                  key: const ValueKey<String>('host-responses-query'),
                  label: l10n.hostResponseQueryOpenAnswers,
                  leading: CatchIcon(CatchIcons.magic),
                  size: CatchChipSize.sm,
                  onPressed: onOpenQuery,
                ),
            ],
          ),
        if (state.version case final version?)
          CatchText(
            key: const ValueKey<String>('host-responses-version'),
            version.selected == null
                ? l10n.hostAudienceResponsesAllVersions
                : l10n.hostAudienceResultsVersion(version: version.selected!),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (state.filterSummary case final summary?)
          CatchText(
            summary,
            key: const ValueKey<String>('host-responses-filter-summary'),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
        if (state.status == HostResponsesStatus.loading)
          CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var row = 0; row < 3; row++)
                  CatchIndexRow(
                    title: l10n.hostFormsAnonymous,
                    subtitle: l10n.hostFormsQuestionShortAnswer,
                    leading: CatchAvatar.system(size: CatchAvatarSize.md),
                    onTap: null,
                    end: const CatchRowEnd.none(),
                    density: CatchIndexRowSize.compact,
                  ),
              ],
            ),
          ),
        if (CatchFilled.of(state.entries) case final entries?)
          CatchSection(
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
        if (state.loadMoreError != null)
          CatchSection.failed(
            message: l10n.loadFailedMoreResponses,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onLoadMore,
          )
        else if (state.canLoadMore || state.loadingMore)
          CatchButton(
            label: l10n.hostFormsResponsesMore,
            variant: CatchButtonVariant.secondary,
            status: state.loadingMore
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            fullWidth: true,
            onPressed: state.loadingMore ? null : onLoadMore,
          ),
      ],
    );
  }
}

/// The Results view: each question's answers counted, or why there is
/// nothing yet.
class HostResponsesResultsBody extends StatelessWidget {
  const HostResponsesResultsBody({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final HostResponsesState state;

  /// Reads the results again after a failure.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.resultsPending) {
      return const CatchPageBody.screen(
        child: CatchSkeleton.page(CatchSkeletonBlock.rows),
      );
    }
    if (state.resultsError case final error?) {
      return CatchPageBody.screen(
        gap: CatchPageBodyGap.tight,
        child: CatchLocalizedErrorState(
          error,
          title: l10n.loadFailedTheResults,
          context: AppErrorContext.formResponses,
          onRetry: onRetry,
        ),
      );
    }
    final answered = state.results.any(
      (question) => question.responseCount > 0,
    );
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      child: !answered
          ? CatchSection(
              whenEmpty: CatchEmptyReason.fillsItself(
                title: l10n.emptyResponsesResultsTitle,
              ),
              children: const [],
            )
          : CatchStack(
              gap: CatchStackGap.g16,
              children: [
                for (final question in state.results)
                  CatchSection(
                    key: ValueKey<String>(
                      'host-results-${question.questionId}',
                    ),
                    title: question.label,
                    note: l10n.hostFormsResultsAnswers(
                      count: question.responseCount,
                    ),
                    // A few answers stay private until there are more.
                    whenEmpty: CatchEmptyReason.fillsItself(
                      title: l10n.emptyResponsesOneQuestionTitle,
                    ),
                    children: [
                      if (hostResponsesNumeric(l10n, question)
                          case final range?)
                        CatchIndexRow(
                          title: range,
                          onTap: null,
                          end: const CatchRowEnd.none(),
                          density: CatchIndexRowSize.compact,
                        ),
                      for (final choice in question.choiceCounts)
                        CatchIndexRow(
                          title: choice.label,
                          end: CatchRowEnd.value('${choice.count}'),
                          onTap: null,
                          density: CatchIndexRowSize.compact,
                        ),
                    ],
                  ),
              ],
            ),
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
