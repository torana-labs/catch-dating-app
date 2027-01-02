import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/sort/application_balance_state.dart';
import 'package:catch_host_app/forms/sort/application_sort_copy.dart';
import 'package:catch_host_app/forms/sort/application_sort_state.dart';
import 'package:catch_host_app/forms/sort/widgets/application_sort_row.dart';
import 'package:catch_host_app/forms/sort/widgets/balance_section.dart';
import 'package:catch_host_app/forms/sort/widgets/pick_several_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Sort: everyone waiting for an answer, in the team's four piles. Picking
/// several turns the rows into ticks; the dock then moves them together.
class HostApplicationSortBody extends StatelessWidget {
  const HostApplicationSortBody({
    super.key,
    required this.state,
    required this.tab,
    required this.now,
    required this.onTab,
    required this.onOpen,
    required this.onMove,
    required this.onLoadMore,
    required this.onRetry,
    this.picked,
    this.onPick,
    this.onPicking,
    this.onPickAll,
    this.onFilters,
    this.filterCount = 0,
    this.filterSummary,
    this.tally,
    this.onBalance,
    this.onRetryTally,
  });

  final HostApplicationSortState state;
  final HostPileFilter tab;

  /// The clock "2 days ago" reads from.
  final DateTime now;
  final ValueChanged<HostPileFilter> onTab;
  final ValueChanged<HostFormInboxEntry> onOpen;
  final void Function(HostFormInboxEntry entry, HostApplicationPile? pile)
  onMove;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  /// The applications picked to move together; null while not picking.
  final Set<String>? picked;
  final ValueChanged<String>? onPick;

  /// Starts and stops picking.
  final VoidCallback? onPicking;

  /// Picks everyone listed.
  final VoidCallback? onPickAll;

  /// Opens the version and answer filters.
  final VoidCallback? onFilters;
  final int filterCount;

  /// The narrowing filters in one line.
  final String? filterSummary;

  /// The running count; null until it is read.
  final HostApplicationTally? tally;

  /// Opens what to count by.
  final VoidCallback? onBalance;

  /// Reads the count again; null unless reading it failed.
  final VoidCallback? onRetryTally;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final entries = state.inTab(tab);
    final picked = this.picked;
    if (state.error != null && state.entries.isEmpty) {
      return CatchLocalizedErrorState(
        state.error!,
        context: AppErrorContext.applications,
        onRetry: onRetry,
      );
    }
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        if (tally case final tally? when picked == null)
          HostBalanceSection(tally: tally, onChoose: onBalance)
        else if (onRetryTally != null && picked == null)
          CatchNotice.inline(
            body: l10n.hostBalanceFailed,
            tone: CatchNoticeTone.warning,
            actions: [
              CatchNoticeAction.reload(
                label: l10n.hostFormsTryAgain,
                onPressed: onRetryTally!,
              ),
            ],
          ),
        CatchMetricPicker<HostPileFilter>(
          selected: tab,
          label: l10n.hostSortPiles,
          onChanged: onTab,
          options: [
            for (final pile in HostPileFilter.values)
              CatchOption(
                value: pile,
                label: hostPileFilterText(l10n, pile),
                count: state.loading ? null : state.count(pile),
              ),
          ],
        ),
        if (entries.length > 1)
          HostPickSeveralRow(
            picked: picked?.length,
            total: entries.length,
            onPicking: onPicking,
            onPickAll: onPickAll,
          ),
        if (state.loading && entries.isEmpty)
          CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var row = 0; row < _placeholderRows; row++)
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
          )
        else if (entries.isEmpty && filterCount == 0)
          CatchEmptyState(
            key: const ValueKey<String>('host-sort-empty'),
            icon: CatchIcons.checklist,
            title: switch (tab) {
              HostPileFilter.toSort when state.entries.isEmpty =>
                l10n.hostSortNobodyTitle,
              HostPileFilter.toSort => l10n.hostSortAllSortedTitle,
              _ => l10n.hostSortEmptyPileTitle(
                pile: hostPileFilterText(l10n, tab),
              ),
            },
            message: switch (tab) {
              HostPileFilter.toSort when state.entries.isEmpty =>
                l10n.hostSortNobodyBody,
              HostPileFilter.toSort => l10n.hostSortAllSortedBody,
              _ => l10n.hostSortEmptyPileBody,
            },
          )
        else if (picked != null)
          CatchSection(
            title: hostPileFilterText(l10n, tab),
            children: [
              for (final entry in entries)
                CatchPersonRow.pick(
                  key: ValueKey<String>(
                    'host-sort-pick-${entry.application!.applicationId}',
                  ),
                  name: hostFormEntryName(entry) ?? l10n.hostFormsAnonymous,
                  support: switch (hostFormEntryAnswers(entry)) {
                    '' => hostFormAgo(l10n, entry.submittedAt, now),
                    final answers => answers,
                  },
                  selected: picked.contains(entry.application!.applicationId),
                  onChanged: (_) =>
                      onPick?.call(entry.application!.applicationId),
                ),
            ],
          )
        else
          CatchSection(
            title: hostPileFilterText(l10n, tab),
            action: onFilters == null
                ? null
                : CatchSectionAction(
                    label: filterCount == 0
                        ? l10n.hostCustomersFilters
                        : l10n.hostFormsResponsesFiltersCount(
                            count: filterCount,
                          ),
                    onPressed: onFilters,
                  ),
            empty: l10n.hostFormResponsesNoMatchesTitle,
            footer: filterSummary == null
                ? null
                : CatchText(
                    filterSummary!,
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  ),
            children: [
              for (final entry in entries)
                HostApplicationSortRow(
                  key: ValueKey<String>('host-sort-${entry.entryId}'),
                  entry: entry,
                  pile: state.pileOf(entry),
                  now: now,
                  onOpen: () => onOpen(entry),
                  onMove: (pile) => onMove(entry, pile),
                ),
            ],
          ),
        if (state.canLoadMore || state.loadingMore) ...[
          CatchText(
            l10n.hostSortMoreWait(count: state.entries.length),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          CatchButton(
            label: l10n.hostSortReadMore,
            variant: CatchButtonVariant.secondary,
            status: state.loadingMore
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            fullWidth: true,
            onPressed: state.loadingMore ? null : onLoadMore,
          ),
        ],
        if (state.loadMoreError != null)
          CatchNotice.inline(
            body: l10n.hostFormsLoadMoreFailed,
            tone: CatchNoticeTone.danger,
            actions: [
              CatchNoticeAction.reload(
                label: l10n.hostFormsTryAgain,
                onPressed: onLoadMore,
              ),
            ],
          ),
        if (!state.loading && state.entries.isNotEmpty)
          CatchText(
            // Once someone is in or not now, the bar says who has been told.
            state.count(HostPileFilter.letIn) +
                        state.count(HostPileFilter.notNow) ==
                    0
                ? l10n.hostSortNobodyTold
                : l10n.hostSortTeamSees,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
  }

  static const _placeholderRows = 3;
}
