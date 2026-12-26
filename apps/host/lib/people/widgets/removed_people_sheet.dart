import 'package:catch_audience/domain/crm/host_removed_person.dart';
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
    required this.restoring,
    required this.onRestore,
    required this.onRetry,
  });

  /// Null while the list is read, or when it could not be.
  final HostRemovedPeople? removed;
  final bool failed;

  /// A person is being restored; nobody else can be until it is saved.
  final bool restoring;
  final ValueChanged<HostRemovedPerson> onRestore;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final removed = this.removed;
    return CatchSheet.standard(
      title: l10n.hostPeopleRemovedTitle,
      child: removed == null
          ? failed
                ? CatchErrorState(
                    title: l10n.hostPeopleRemovedErrorTitle,
                    message: l10n.hostPeoplePersonErrorBody,
                    retryLabel: l10n.hostPeopleRetry,
                    onRetry: onRetry,
                    mode: CatchErrorStateMode.inline,
                  )
                : const CatchLoadingIndicator()
          : CatchStack(
              gap: CatchStackGap.g16,
              children: [
                CatchSection(
                  empty: l10n.hostPeopleRemovedEmpty,
                  children: [
                    for (final person in removed.people)
                      CatchIndexRow(
                        key: ValueKey<String>(
                          'host-removed-person-${person.contactId}',
                        ),
                        title:
                            person.displayName ?? l10n.hostPeopleRemovedNoName,
                        subtitle: l10n.hostPeopleRemovedOn(
                          date: AppTimeFormatters.weekdayDayMonth(
                            person.removedAt,
                          ),
                        ),
                        density: CatchIndexRowSize.compact,
                        end: CatchRowEnd.action(
                          label: l10n.hostPeopleRestore,
                          onPressed: restoring ? null : () => onRestore(person),
                        ),
                        onTap: null,
                      ),
                  ],
                ),
                if (removed.truncated)
                  CatchText(
                    l10n.hostPeopleRemovedLimit,
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  ),
              ],
            ),
    );
  }
}
