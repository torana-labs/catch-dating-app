import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/applications_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Everyone waiting for a decision, under the form they answered: who they
/// are, their main answers and how long they have waited.
class HostApplicationsBody extends StatelessWidget {
  const HostApplicationsBody({
    super.key,
    required this.state,
    required this.now,
    required this.onOpen,
    required this.onLoadMore,
  });

  final HostApplicationsState state;

  /// The clock the wait is counted from.
  final DateTime now;
  final ValueChanged<HostFormInboxEntry> onOpen;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.status == HostApplicationsStatus.loading) {
      return CatchPageBody.screen(
        children: [
          CatchSkeleton.content(
            child: CatchSection(
              title: l10n.hostFormsYourForms,
              children: [
                for (var row = 0; row < 3; row++)
                  CatchIndexRow(
                    title: l10n.hostFormsAnonymous,
                    subtitle: l10n.hostFormsQuestionShortAnswer,
                    leading: CatchAvatar.system(size: CatchAvatarSize.md),
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
              ],
            ),
          ),
        ],
      );
    }
    if (state.groups.isEmpty && !state.canLoadMore) {
      return CatchPageBody.screen(
        child: CatchEmptyState.because(
          key: const ValueKey<String>('host-applications-empty'),
          CatchEmptyReason.allClear(
            title: l10n.hostApplicationsEmptyTitle,
            message: l10n.hostApplicationsEmptyBody,
          ),
          icon: CatchIcons.success,
        ),
      );
    }
    return CatchPageBody.screen(
      children: [
        for (final group in state.groups)
          if (CatchFilled.of(group.entries) case final entries?)
            CatchSection(
              key: ValueKey<String>('host-applications-form-${group.formId}'),
              title: group.formTitle ?? l10n.hostApplicationsOtherForm,
              children: [
                for (final entry in entries)
                  HostFormResponseRow.waiting(
                    key: ValueKey<String>('host-application-${entry.entryId}'),
                    entry: entry,
                    now: now,
                    onTap: () => onOpen(entry),
                  ),
              ],
            ),
        if (state.loadMoreFailed)
          CatchSection.failed(
            message: l10n.loadFailedMoreApplications,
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
