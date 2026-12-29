import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/host_application_summary.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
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
        children: [
          CatchEmptyState(
            key: const ValueKey<String>('host-applications-empty'),
            icon: CatchIcons.document,
            title: l10n.hostApplicationsEmptyTitle,
            message: l10n.hostApplicationsEmptyBody,
          ),
        ],
      );
    }
    return CatchPageBody.screen(
      children: [
        for (final group in state.groups)
          CatchSection(
            key: ValueKey<String>('host-applications-form-${group.formId}'),
            title: group.formTitle ?? l10n.hostApplicationsOtherForm,
            children: [
              for (final entry in group.entries)
                _HostApplicationRow(
                  key: ValueKey<String>('host-application-${entry.entryId}'),
                  entry: entry,
                  now: now,
                  onTap: () => onOpen(entry),
                ),
            ],
          ),
        if (state.canLoadMore || state.loadingMore)
          CatchButton(
            label: l10n.hostFormsResponsesMore,
            variant: CatchButtonVariant.secondary,
            status: state.loadingMore
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            fullWidth: true,
            onPressed: state.loadingMore ? null : onLoadMore,
          ),
        if (state.loadMoreFailed)
          CatchNotice.inline(
            body: l10n.hostFormsLoadMoreFailed,
            tone: CatchNoticeTone.danger,
            action: CatchNoticeAction(
              label: l10n.hostFormsTryAgain,
              onPressed: onLoadMore,
            ),
          ),
      ],
    );
  }
}

/// One person waiting. Only one already being reviewed wears a badge: the
/// rest are all new.
class _HostApplicationRow extends StatelessWidget {
  const _HostApplicationRow({
    super.key,
    required this.entry,
    required this.now,
    required this.onTap,
  });

  final HostFormInboxEntry entry;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = hostFormEntryName(entry);
    final answers = hostFormEntryAnswers(entry);
    final review = entry.application?.reviewStatus;
    return CatchIndexRow(
      title: name ?? l10n.hostFormsAnonymous,
      onTap: onTap,
      leading: CatchAvatar.system(size: CatchAvatarSize.md, name: name ?? ''),
      subtitle: answers.isEmpty ? null : answers,
      badge: review == HostApplicationReviewStatus.inReview
          ? CatchIndexRowBadge(
              label: hostFormReviewText(l10n, review!),
              tone: hostFormReviewTone(review),
            )
          : null,
      end: CatchRowEnd.value(hostFormAgo(entry.submittedAt, now)),
    );
  }
}
