import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/applications_state.dart';
import 'package:catch_host_app/forms/form_samples.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Everyone waiting for a decision, under the form they answered: who they
/// are, their main answers and how long they have waited.
class HostApplicationsBody extends StatelessWidget {
  const HostApplicationsBody({
    super.key,
    required this.data,
    required this.now,
    required this.onOpen,
    required this.onLoadMore,
  });

  final CatchData<HostApplicationsState> data;

  /// The clock the wait is counted from.
  final DateTime now;
  final ValueChanged<HostFormInboxEntry> onOpen;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostApplicationsState>(
      data: switch (data) {
        CatchDataReady(:final value)
            when value.groups.isEmpty &&
                !value.canLoadMore &&
                !value.loadingMore =>
          CatchData.empty(
            CatchEmptyState(
              key: const ValueKey<String>('host-applications-empty'),
              icon: CatchIcons.document,
              title: l10n.hostApplicationsEmptyTitle,
              message: l10n.hostApplicationsEmptyBody,
            ),
          ),
        _ => data,
      },
      sample: HostApplicationsState.of(hostFormEntriesSample),
      sectionsBuilder: (state) {
        final more = state.canLoadMore || state.loadingMore
            ? CatchSectionMore(
                label: state.loadMoreFailed
                    ? l10n.sharedActionTryAgain
                    : l10n.hostFormsResponsesMore,
                status: state.loadingMore
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                error: state.loadMoreFailed
                    ? l10n.hostFormsLoadMoreFailed
                    : null,
                onPressed: onLoadMore,
              )
            : null;
        return [
          if (state.groups.isEmpty)
            CatchSection(more: more, children: const []),
          for (final (index, group) in state.groups.indexed)
            CatchSection(
              key: ValueKey<String>('host-applications-form-${group.formId}'),
              title: group.formTitle ?? l10n.hostApplicationsOtherForm,
              more: index == state.groups.length - 1 ? more : null,
              children: [
                for (final entry in group.entries)
                  HostFormResponseRow.waiting(
                    key: ValueKey<String>('host-application-${entry.entryId}'),
                    entry: entry,
                    now: now,
                    onTap: () => onOpen(entry),
                  ),
              ],
            ),
        ];
      },
    );
  }
}
