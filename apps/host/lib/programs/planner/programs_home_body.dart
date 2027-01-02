import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where the planner home is: reading, showing, or unable to read.
enum HostProgramsHomeStatus { loading, ready, error }

/// The planner home (RbProgHome): one row per program, then the archived
/// ones, each with Restore for its creator while its details still exist.
class HostProgramsHomeBody extends StatelessWidget {
  const HostProgramsHomeBody({
    super.key,
    required this.status,
    required this.programs,
    required this.now,
    required this.onOpen,
    required this.createLabel,
    required this.onCreate,
    required this.onRetry,
    this.onRestore,
    this.restoringIds = const {},
    this.failed = const {},
  });

  final HostProgramsHomeStatus status;
  final List<OrganizerProgramListRow> programs;
  final DateTime now;
  final ValueChanged<OrganizerProgramListRow> onOpen;

  /// What the bar calls starting one, which the empty page says too.
  final String createLabel;
  final VoidCallback onCreate;
  final VoidCallback onRetry;

  /// Brings an archived program back; null offers no Restore.
  final ValueChanged<OrganizerProgramListRow>? onRestore;

  /// The programs being restored; their buttons wait.
  final Set<String> restoringIds;

  /// Why a program could not be brought back, by program.
  final Map<String, String> failed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final restore = onRestore;
    return CatchDataBody<List<OrganizerProgramListRow>>(
      data: switch (status) {
        HostProgramsHomeStatus.loading => const CatchData.loading(),
        HostProgramsHomeStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostProgramsErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        ),
        HostProgramsHomeStatus.ready when programs.isEmpty => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.date,
            title: l10n.hostProgramsHomeEmpty,
            message: l10n.hostProgramsHomeEmptyBody,
            actions: [CatchButton(label: createLabel, onPressed: onCreate)],
          ),
        ),
        HostProgramsHomeStatus.ready => CatchData.ready(programs),
      },
      sample: [
        for (var index = 0; index < 3; index++)
          OrganizerProgramListRow(
            programId: 'loading-$index',
            title: CatchSkeleton.sampleRecordTitle,
            kind: '',
            status: 'active',
            timezone: 'Asia/Kolkata',
            revision: 0,
            startsAt: now,
            guestCount: 200,
          ),
      ],
      sectionsBuilder: (programs) => [
        for (final (title, rows) in [
          (
            // The page already says so while there is nothing archived.
            programs.any((row) => row.isArchived)
                ? l10n.hostProgramsHomeYours
                : null,
            programs.where((row) => !row.isArchived),
          ),
          (
            l10n.hostProgramsHomeArchived,
            programs.where((row) => row.isArchived),
          ),
        ])
          if (rows.isNotEmpty)
            CatchSection(
              title: title,
              children: [
                for (final row in rows) ...[
                  if (failed[row.programId] case final why?)
                    CatchNotice.inline(tone: CatchNoticeTone.danger, body: why),
                  HostProgramsHomeRow(
                    key: ValueKey<String>(
                      'host-programmes-home-${row.programId}',
                    ),
                    program: row,
                    now: now,
                    onTap: () => onOpen(row),
                    restoring: restoringIds.contains(row.programId),
                    onRestore: restore != null && row.canUnarchiveAt(now)
                        ? () => restore(row)
                        : null,
                  ),
                ],
              ],
            ),
      ],
    );
  }
}

/// One program: its date and name, its guests, how many replied and fly in,
/// and how soon it is. An archived one says until when it can come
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
    final restore = onRestore;
    final guests = [
      if (program.guestCount case final guests? when guests > 0)
        l10n.hostEventsProgramGuests(count: guests),
      if (program.repliedShare case final replied? when replied > 0)
        l10n.hostProgramsHomeReplied(percent: (replied * 100).round()),
      if (program.flyingInCount case final flying? when flying > 0)
        l10n.hostEventsProgramFlying(count: flying),
    ].join(' · ');
    final date = startsAt == null
        ? CatchIndexRowDate.none(CatchIcons.date)
        : CatchIndexRowDate(
            day: AppTimeFormatters.shortMonth(startsAt),
            date: '${startsAt.day}',
          );
    final support = [
      if (restore != null)
        if (program.anonymizeAt case final until?)
          l10n.hostProgramsHomeRestoreBy(
            date: AppTimeFormatters.weekdayDayMonth(until),
          ),
      if (guests.isNotEmpty) guests,
    ].join('\n');
    return CatchEventRow(
      title: program.title,
      date: date,
      support: support.isEmpty ? null : support,
      status: program.isArchived
          ? null
          : endsAt != null && endsAt.isBefore(today)
          ? l10n.hostProgramsHomeEnded
          : days != null && days > 0
          ? l10n.hostProgramsHomeLiveIn(count: days)
          : l10n.hostProgramsHomeLiveNow,
      action: restore == null
          ? null
          : CatchRowEndAction(
              key: ValueKey<String>(
                'host-programmes-home-restore-${program.programId}',
              ),
              label: l10n.hostProgramsHomeRestore,
              semanticLabel: l10n.hostProgramsHomeRestoreNamed(
                name: program.title,
              ),
              busy: restoring,
              onPressed: restore,
            ),
      onTap: onTap,
    );
  }
}
