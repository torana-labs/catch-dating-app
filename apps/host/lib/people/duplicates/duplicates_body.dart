import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/duplicates/widgets/duplicate_pair_section.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The duplicate review, in board order: what makes a pair, the To review
/// and Marked different views with their counts, the pairs with their
/// evidence and actions, and Show more while the review has more pages.
class HostPeopleDuplicatesBody extends StatelessWidget {
  const HostPeopleDuplicatesBody({
    super.key,
    required this.state,
    required this.onView,
    required this.onDecide,
    required this.onLoadMore,
    required this.onRetry,
    this.attempt,
    this.undoError,
  });

  final HostDuplicatesState state;
  final ValueChanged<HostDuplicatesFilter> onView;
  final void Function(
    HostContactMergeCandidate pair,
    HostDuplicateDecision decision,
  )
  onDecide;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  /// The last decision, until the next one; no other starts while it runs.
  final HostDuplicateAttempt? attempt;

  /// Why the last merge could not be undone.
  final Object? undoError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final attempt = this.attempt;
    final busy = attempt != null && attempt.error == null;
    final open = state.view == HostDuplicatesFilter.open;
    // The undo has no row of its own, and the host may look at the other view
    // by the time a decision failed.
    final error =
        undoError ??
        (state.pairs.any((pair) => pair.candidateId == attempt?.pairId)
            ? null
            : attempt?.error);
    final nothing = CatchEmptyState(
      icon: CatchIcons.people,
      title: open
          ? l10n.hostPeopleDuplicatesEmpty
          : l10n.hostPeopleDuplicatesEmptyDifferent,
    );
    final empty = state.pairs.isEmpty && !state.truncated && !state.canLoadMore;
    return CatchDataBody<HostDuplicatesState>(
      data: switch (state.status) {
        HostDuplicatesStatus.loading => const CatchData.loading(),
        HostDuplicatesStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostPeopleDuplicatesErrorTitle,
            message: l10n.hostPeopleDuplicatesErrorBody,
            retryLabel: l10n.hostPeopleRetry,
            onRetry: onRetry,
          ),
        ),
        HostDuplicatesStatus.ready when empty => CatchData.empty(nothing),
        HostDuplicatesStatus.ready => CatchData.ready(state),
      },
      sample: hostDuplicatesSample,
      // With no pair in either view there is nothing to explain or switch.
      header:
          state.status == HostDuplicatesStatus.ready &&
              empty &&
              state.openCount == 0 &&
              state.markedCount == 0 &&
              error == null
          ? null
          : CatchStack(
              children: [
                if (error != null)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.organizer,
                  ),
                CatchText(
                  l10n.hostPeopleDuplicatesIntro,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
                CatchPageTabBar<HostDuplicatesFilter>.segmented(
                  key: const ValueKey<String>('host-duplicates-view'),
                  label: l10n.hostPeopleShowLabel,
                  selected: state.view,
                  size: CatchPageTabBarSize.sm,
                  options: [
                    for (final view in HostDuplicatesFilter.values)
                      CatchOption(
                        value: view,
                        label: switch (view) {
                          HostDuplicatesFilter.open =>
                            l10n.hostPeopleDuplicatesViewOpen,
                          HostDuplicatesFilter.markedDifferent =>
                            l10n.hostPeopleDuplicatesViewDifferent,
                        },
                        count: state.status == HostDuplicatesStatus.ready
                            ? switch (view) {
                                HostDuplicatesFilter.open => state.openCount,
                                HostDuplicatesFilter.markedDifferent =>
                                  state.markedCount,
                              }
                            : null,
                      ),
                  ],
                  onChanged: onView,
                ),
              ],
            ),
      sectionsBuilder: (state) => [
        if (state.truncated)
          CatchText(
            l10n.hostPeopleDuplicatesTruncated,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
        if (state.pairs.isEmpty) nothing,
        for (final pair in state.pairs)
          HostDuplicatePairSection(
            key: ValueKey<String>('host-duplicate-pair-${pair.candidateId}'),
            pair: pair,
            marked: !open,
            attempt: attempt?.pairId == pair.candidateId ? attempt : null,
            onDecide: (decision) {
              if (!busy) onDecide(pair, decision);
            },
          ),
        if (state.canLoadMore)
          // Each pair is a section, so the next page's row has its own box.
          CatchSection(
            more: CatchSectionMore(
              key: const ValueKey<String>('host-duplicates-show-more'),
              label: state.loadMoreError == null
                  ? l10n.hostPeopleShowMore
                  : l10n.hostPeopleRetry,
              status: state.loadingMore
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              error: state.loadMoreError == null
                  ? null
                  : l10n.hostPeopleDuplicatesMoreError,
              onPressed: onLoadMore,
            ),
            children: const [],
          ),
      ],
    );
  }
}
