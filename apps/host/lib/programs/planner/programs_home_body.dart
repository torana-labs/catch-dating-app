import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where the planner home is: reading, showing, or unable to read.
enum HostProgramsHomeStatus { loading, ready, error }

/// The planner home (RbProgHome): totals across the organiser's
/// programs and one row per program with its replies bar.
class HostProgramsHomeBody extends StatelessWidget {
  const HostProgramsHomeBody({
    super.key,
    required this.status,
    required this.programs,
    required this.now,
    required this.onOpen,
    required this.onNew,
    required this.onRetry,
  });

  final HostProgramsHomeStatus status;
  final List<OrganizerProgramListRow> programs;
  final DateTime now;
  final ValueChanged<OrganizerProgramListRow> onOpen;
  final VoidCallback? onNew;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
            for (final row in programs)
              HostProgramsHomeRow(
                key: ValueKey<String>('host-programmes-home-${row.programId}'),
                program: row,
                now: now,
                onTap: () => onOpen(row),
              ),
          ],
        ),
      ],
    );
  }
}

/// One program: its date, name, guests and flights, how soon it is, and
/// how many guests replied.
class HostProgramsHomeRow extends StatelessWidget {
  const HostProgramsHomeRow({
    super.key,
    required this.program,
    required this.now,
    required this.onTap,
  });

  final OrganizerProgramListRow program;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final startsAt = program.startsAt;
    final endsAt = program.endsAt;
    final today = DateTime(now.year, now.month, now.day);
    final days = startsAt?.difference(today).inDays;
    final replied = program.repliedShare;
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
      end: CatchRowEnd.value(
        program.isArchived
            ? l10n.hostProgramsHomeArchived
            : endsAt != null && endsAt.isBefore(today)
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
