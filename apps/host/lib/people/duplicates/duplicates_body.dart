import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/duplicates/widgets/duplicate_pair_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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
    required this.onMerge,
    required this.onDifferent,
    required this.onReopen,
    required this.onLoadMore,
    required this.onRetry,
    this.pendingPairId,
  });

  final HostDuplicatesState state;
  final ValueChanged<HostDuplicatesView> onView;
  final ValueChanged<HostContactMergeCandidate> onMerge;
  final ValueChanged<HostContactMergeCandidate> onDifferent;
  final ValueChanged<HostContactMergeCandidate> onReopen;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  /// The pair a running command acts on; every action waits until it ends.
  final String? pendingPairId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = pendingPairId != null;
    final open = state.view == HostDuplicatesView.open;
    final pairs = CatchFilled.of(state.pairs);
    // The next page may still hold a pair for this view.
    final checking = pairs == null && state.canLoadMore;
    final Widget? message = switch (state.status) {
      HostDuplicatesStatus.loading => null,
      HostDuplicatesStatus.error => CatchLocalizedErrorState(
        state.error ?? StateError('The duplicate review could not be read'),
        title: l10n.hostPeopleDuplicatesErrorTitle,
        context: AppErrorContext.customer,
        onRetry: onRetry,
      ),
      HostDuplicatesStatus.ready when pairs != null || state.loadingMore =>
        null,
      HostDuplicatesStatus.ready when checking => switch (state.loadMoreError) {
        final error? => CatchLocalizedErrorState(
          error,
          title: l10n.hostPeopleDuplicatesErrorTitle,
          context: AppErrorContext.customer,
          onRetry: onLoadMore,
        ),
        null => CatchStatusState(
          icon: CatchIcons.people,
          title: l10n.emptyPeopleFiltersMoreToCheckTitle,
          action: CatchEmptyAction(
            key: const ValueKey<String>('host-duplicates-keep-looking'),
            label: l10n.emptyPeopleFiltersMoreToCheckAction,
            onPressed: onLoadMore,
          ),
        ),
      },
      HostDuplicatesStatus.ready when open => CatchEmptyState.because(
        CatchEmptyReason.allClear(title: l10n.emptyPossibleDuplicatesTitle),
        icon: CatchIcons.success,
      ),
      HostDuplicatesStatus.ready => CatchEmptyState.because(
        CatchEmptyReason.fillsItself(
          title: l10n.emptyMarkedAsDifferentPeopleTitle,
          message: l10n.emptyMarkedAsDifferentPeopleBody,
        ),
        icon: CatchIcons.people,
      ),
    };
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      body: message,
      children: [
        CatchText(
          l10n.hostPeopleDuplicatesIntro,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        CatchRail(
          label: l10n.hostPeopleShowLabel,
          wrap: CatchRailMode.never,
          children: [
            for (final view in HostDuplicatesView.values)
              CatchChip.choice(
                key: ValueKey<String>('host-duplicates-view-${view.name}'),
                label: switch (view) {
                  HostDuplicatesView.open => l10n.hostPeopleDuplicatesViewOpen,
                  HostDuplicatesView.markedDifferent =>
                    l10n.hostPeopleDuplicatesViewDifferent,
                },
                count: state.status == HostDuplicatesStatus.ready
                    ? switch (view) {
                        HostDuplicatesView.open => state.openCount,
                        HostDuplicatesView.markedDifferent => state.markedCount,
                      }
                    : null,
                selected: view == state.view,
                mode: CatchChipMode.single,
                onPressed: () => onView(view),
              ),
          ],
        ),
        if (state.truncated)
          CatchText(
            l10n.hostPeopleDuplicatesTruncated,
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
        if (state.status == HostDuplicatesStatus.loading ||
            (pairs == null && state.loadingMore))
          const CatchSkeleton.page(CatchSkeletonBlock.cards),
        if (pairs != null)
          CatchStack(
            children: [
              for (final pair in pairs)
                HostDuplicatePairCard(
                  key: ValueKey<String>(
                    'host-duplicate-pair-${pair.candidateId}',
                  ),
                  pair: pair,
                  busy: busy,
                  pending: pair.candidateId == pendingPairId,
                  onMerge: open ? () => onMerge(pair) : null,
                  onDifferent: open ? () => onDifferent(pair) : null,
                  onReopen: open ? null : () => onReopen(pair),
                ),
            ],
          ),
        if (pairs != null && state.canLoadMore)
          if (state.loadMoreError != null)
            CatchSection.failed(
              message: l10n.loadFailedMoreDuplicates,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onLoadMore,
            )
          else
            CatchButton(
              key: const ValueKey<String>('host-duplicates-show-more'),
              label: l10n.hostPeopleShowMore,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              status: state.loadingMore
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: state.loadingMore ? null : onLoadMore,
            ),
      ],
    );
  }
}
