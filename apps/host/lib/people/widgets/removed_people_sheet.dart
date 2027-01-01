import 'package:catch_audience/domain/crm/host_removed_person.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Removed people: everyone a manager took off People, latest first, each
/// with Restore.
class HostRemovedPeopleSheet extends StatelessWidget {
  const HostRemovedPeopleSheet({
    super.key,
    required this.removed,
    required this.failed,
    required this.onRestore,
    required this.onRetry,
    this.restoring = const {},
    this.error,
  });

  /// Null while the list is read, or when it could not be.
  final HostRemovedPeople? removed;
  final bool failed;

  /// The contact ids being restored; their buttons wait.
  final Set<String> restoring;

  /// Why the last person could not be restored.
  final String? error;
  final ValueChanged<HostRemovedPerson> onRestore;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shown = removed ?? hostRemovedPeopleSample;
    final list = CatchSection(
      empty: l10n.hostPeopleRemovedEmpty,
      footer: shown.truncated
          ? CatchText(
              l10n.hostPeopleRemovedLimit,
              variant: CatchTextVariant.bodyMeta,
              tone: CatchTextTone.secondary,
            )
          : null,
      children: [
        for (final person in shown.people)
          CatchPersonRow(
            key: ValueKey<String>('host-removed-person-${person.contactId}'),
            name: person.displayName,
            support: l10n.hostPeopleRemovedOn(
              date: AppTimeFormatters.weekdayDayMonth(person.removedAt),
            ),
            action: CatchRowEndAction(
              label: l10n.hostPeopleRestore,
              onPressed: restoring.contains(person.contactId)
                  ? null
                  : () => onRestore(person),
            ),
          ),
      ],
    );
    return CatchSheet.sections(
      [
        if (removed != null)
          list
        else if (failed)
          CatchErrorState(
            title: l10n.hostPeopleRemovedErrorTitle,
            message: l10n.hostPeoplePersonErrorBody,
            retryLabel: l10n.hostPeopleRetry,
            onRetry: onRetry,
            mode: CatchErrorStateMode.inline,
          )
        else
          CatchSkeleton.content(child: list),
      ],
      title: l10n.hostPeopleRemovedTitle,
      error: error,
      secondary: CatchDockAction(
        label: l10n.hostMessagesFilterDone,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}
