import 'package:catch_host_app/people/pending_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where the planner home is: reading, showing, or unable to read.
enum HostProgramsHomeStatus { loading, ready, error }

/// The planner home (RbProgHome): totals across the organiser's
/// programs, one row per program with its replies bar, then the archived
/// ones, each with Restore for its creator while its details still exist.
class HostProgramsHomeBody extends StatelessWidget {
  const HostProgramsHomeBody({
    super.key,
    required this.status,
    required this.programs,
    required this.now,
    required this.onOpen,
    required this.onNew,
    required this.onRetry,
    this.onRestore,
    this.restoringId,
  });

  final HostProgramsHomeStatus status;
  final List<OrganizerProgramListRow> programs;
  final DateTime now;
  final ValueChanged<OrganizerProgramListRow> onOpen;
  final VoidCallback? onNew;
  final VoidCallback onRetry;

  /// Brings an archived program back; null offers no Restore.
  final ValueChanged<OrganizerProgramListRow>? onRestore;

  /// The program being restored.
  final String? restoringId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final restore = onRestore;
    switch (status) {
      case HostProgramsHomeStatus.loading:
        return const CatchPageBody.screen(child: CatchLoadingIndicator());
      case HostProgramsHomeStatus.error:
        return CatchPageBody.screen(
          child: CatchErrorState(
            title: l10n.hostProgramErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        );
      case HostProgramsHomeStatus.ready:
        break;
    }
    final active = [
      for (final row in programs)
        if (!row.isArchived) row,
    ];
    final archived = [
      for (final row in programs)
        if (row.isArchived) row,
    ];
    final guests = active.fold<int>(0, (sum, r) => sum + (r.guestCount ?? 0));
    final flying = active.fold<int>(
      0,
      (sum, r) => sum + (r.flyingInCount ?? 0),
    );
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          children: [
            CatchMetricTile.stat(
              label: l10n.hostProgramsHomeStatPrograms,
              value: '${active.length}',
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramsHomeStatGuests,
              value: '$guests',
            ),
            CatchMetricTile.stat(
              label: l10n.hostProgramsHomeStatFlying,
              value: '$flying',
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramsHomeYours,
          action: onNew == null
              ? null
              : CatchSectionAction(
                  label: l10n.hostProgramsHomeNew,
                  onPressed: onNew,
                ),
          empty: l10n.hostProgramsHomeEmpty,
          children: [
            for (final row in active)
              HostProgramsHomeRow(
                key: ValueKey<String>('host-programmes-home-${row.programId}'),
                program: row,
                now: now,
                onTap: () => onOpen(row),
              ),
          ],
        ),
        if (archived.isNotEmpty)
          CatchSection(
            key: const ValueKey<String>('host-programmes-home-archived'),
            title: l10n.hostProgramsHomeArchived,
            children: [
              for (final row in archived)
                HostProgramsHomeRow(
                  key: ValueKey<String>(
                    'host-programmes-home-${row.programId}',
                  ),
                  program: row,
                  now: now,
                  onTap: () => onOpen(row),
                  restoring: restoringId == row.programId,
                  onRestore: restore != null && row.canUnarchiveAt(now)
                      ? () => restore(row)
                      : null,
                ),
            ],
          ),
      ],
    );
  }
}

/// One program: its date, name, guests and flights, how soon it is, and
/// how many guests replied. An archived one says until when it can come
/// back and ends in Restore, or only opens when it cannot.
class HostProgramsHomeRow extends StatelessWidget {
  const HostProgramsHomeRow({
    super.key,
    required this.program,
    required this.now,
    required this.onTap,
    this.onRestore,
    this.restoring = false,
  });

  final OrganizerProgramListRow program;
  final DateTime now;
  final VoidCallback onTap;

  /// Null when this account cannot restore the program.
  final VoidCallback? onRestore;
  final bool restoring;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final startsAt = program.startsAt;
    final endsAt = program.endsAt;
    final today = DateTime(now.year, now.month, now.day);
    final days = startsAt?.difference(today).inDays;
    final replied = program.repliedShare;
    final restorable = onRestore != null;
    return CatchIndexRow(
      title: program.title,
      onTap: onTap,
      date: startsAt == null
          ? null
          : CatchIndexRowDate(
              day: '${startsAt.day}',
              date: AppTimeFormatters.shortMonth(startsAt),
            ),
      subtitle: [
        if (program.guestCount case final guests?)
          l10n.hostEventsProgramGuests(count: guests),
        if (program.flyingInCount case final flying? when flying > 0)
          l10n.hostEventsProgramFlying(count: flying),
      ].join(' · '),
      meta: switch (program.anonymizeAt) {
        final until? when restorable =>
          PendingHostCopy.hostProgramsHomeRestoreBy(
            date: AppTimeFormatters.weekdayDayMonth(until),
          ),
        _ => null,
      },
      end: restorable
          ? CatchRowEnd.action(
              key: ValueKey<String>(
                'host-programmes-home-restore-${program.programId}',
              ),
              label: PendingHostCopy.hostProgramsHomeRestore,
              semanticLabel: PendingHostCopy.hostProgramsHomeRestoreNamed(
                name: program.title,
              ),
              onPressed: restoring ? null : onRestore,
            )
          : program.isArchived
          ? const CatchRowEnd.opens()
          : CatchRowEnd.value(
              endsAt != null && endsAt.isBefore(today)
                  ? l10n.hostProgramsHomeEnded
                  : days != null && days > 0
                  ? l10n.hostProgramsHomeLiveIn(count: days)
                  : l10n.hostProgramsHomeLiveNow,
            ),
      progress: replied == null
          ? null
          : CatchIndexRowProgress(
              value: (replied * 100).round(),
              label: l10n.hostProgramsHomeReplied(
                name: program.title,
                percent: (replied * 100).round(),
              ),
            ),
    );
  }
}
