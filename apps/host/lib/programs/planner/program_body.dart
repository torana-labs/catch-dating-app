import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_schedule_issues.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The program's Schedule view: the spotlight, the households still to reply,
/// a section per day of function rows, Add a function and the planned messages.
class HostProgramBody extends StatelessWidget {
  const HostProgramBody({
    super.key,
    required this.state,
    required this.onOpenFunction,
    required this.onAddFunction,
    required this.onWaiting,
    required this.onRetry,
    this.onStarterSchedule,
    this.daysToGo,
    this.messages,
    this.onMessages,
    this.onLiveBoard,
  });

  final HostProgramState state;
  final ValueChanged<OrganizerFunctionDetail> onOpenFunction;
  final VoidCallback? onAddFunction;

  /// Offers a ready-made schedule while there are no functions; null leaves
  /// it out.
  final VoidCallback? onStarterSchedule;
  final VoidCallback onWaiting;
  final VoidCallback onRetry;

  /// Days until the program starts, for its header.
  final int? daysToGo;

  /// The planned messages, once read; the tile waits for them.
  final ProgramPlannedMessages? messages;
  final VoidCallback? onMessages;

  /// Opens the live board; shown once the program has started.
  final VoidCallback? onLiveBoard;

  /// A function that is off is muted and says so in place of its replies.
  CatchSectionStep _step(
    AppLocalizations l10n,
    HostProgramState state,
    OrganizerFunctionDetail function,
  ) {
    final cancelled = function.status == ProgramFunctionStatus.cancelled;
    // Null while the guest list is still on its way.
    final replies = cancelled || state.guests == null
        ? null
        : state.replies(function);
    return CatchSectionStep(
      time: AppTimeFormatters.time(function.startsAt),
      title: function.name,
      subtitle: [
        function.venueName,
        if (replies != null)
          l10n.hostProgramFunctionReplies(
            coming: replies.coming,
            invited: replies.invited,
            waiting: replies.noReply,
          ),
      ].join('\n'),
      meta: cancelled ? l10n.hostProgramFunctionCancelled : null,
      status: cancelled
          ? CatchSectionStepStatus.done
          : CatchSectionStepStatus.next,
      onTap: () => onOpenFunction(function),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostProgramState>(
      data: hostProgramData(
        l10n,
        status: state.status,
        value: state.program == null ? null : state,
        onRetry: onRetry,
        errorTitle: l10n.hostProgramErrorTitle,
      ),
      sample: HostProgramState.sample,
      sectionsBuilder: (state) {
        final program = state.program!;
        final waitingGuests = state.waitingGuests;
        final waiting = waitingGuests ?? state.waitingHouseholds;
        final days = state.days;
        final issues = programScheduleIssues(program, state.functions);
        final archived = program.status == ProgramStatus.archived;
        final starter = onStarterSchedule;
        return [
          HostProgramSpotlightHeader(state: state, daysToGo: daysToGo),
          if (waiting > 0)
            CatchSection(
              children: [
                CatchTaskRow(
                  key: const ValueKey<String>('host-programme-waiting'),
                  tone: CatchIndexRowTone.warning,
                  title: waitingGuests == null
                      ? l10n.hostProgramWaitingTitle(count: waiting)
                      : l10n.hostProgramWaitingGuests(count: waiting),
                  support: l10n.hostProgramWaitingBody,
                  onTap: onWaiting,
                ),
              ],
            ),
          if (issues.isNotEmpty && !archived)
            CatchSection(
              key: const ValueKey<String>('host-programme-schedule-issues'),
              title: l10n.hostProgramScheduleCheck,
              children: [
                for (final issue in issues)
                  CatchTaskRow(
                    tone: CatchIndexRowTone.warning,
                    title: hostProgramScheduleIssueTitle(l10n, issue),
                    support: hostProgramScheduleIssueNote(l10n, issue, program),
                    onTap: () => onOpenFunction(issue.opens),
                  ),
              ],
            ),
          if (days.isEmpty)
            CatchEmptyState(
              icon: CatchIcons.date,
              title: l10n.hostProgramScheduleEmpty,
              message: starter == null || archived
                  ? null
                  : l10n.hostProgramScheduleEmptyBody,
              actions: [
                if (starter != null && !archived)
                  CatchButton(
                    key: const ValueKey<String>('host-programme-starter'),
                    label: l10n.hostProgramStarterTitle,
                    onPressed: starter,
                  ),
                if (!archived)
                  CatchButton(
                    key: const ValueKey<String>('host-programme-add-function'),
                    label: l10n.hostProgramAddFunction,
                    variant: starter == null
                        ? CatchButtonVariant.primary
                        : CatchButtonVariant.secondary,
                    onPressed: onAddFunction,
                  ),
              ],
            ),
          for (final (day, functions) in days)
            CatchSection(
              key: ValueKey<String>(
                'host-programme-day-${day.toIso8601String()}',
              ),
              title: AppTimeFormatters.weekdayDayMonth(day),
              children: [
                CatchTimelineList(
                  steps: [
                    for (final function in functions)
                      _step(l10n, state, function),
                  ],
                ),
              ],
            ),
          if (days.isNotEmpty && !archived)
            CatchButton(
              key: const ValueKey<String>('host-programme-add-function'),
              label: l10n.hostProgramAddFunction,
              variant: CatchButtonVariant.secondary,
              leading: CatchIcon(CatchIcons.add),
              fullWidth: true,
              onPressed: onAddFunction,
            ),
          if (messages case final planned?)
            HostProgramMessagesSection(messages: planned, onSeeAll: onMessages),
          if (onLiveBoard != null)
            CatchButton(
              key: const ValueKey<String>('host-programme-live-board'),
              label: l10n.hostProgramLiveOpen,
              variant: CatchButtonVariant.quiet,
              leading: CatchIcon(CatchIcons.live),
              fullWidth: true,
              onPressed: onLiveBoard,
            ),
        ];
      },
    );
  }
}

/// Planned messages: the next one and how many are planned.
class HostProgramMessagesSection extends StatelessWidget {
  const HostProgramMessagesSection({
    super.key,
    required this.messages,
    required this.onSeeAll,
  });

  final ProgramPlannedMessages messages;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final next = messages.next;
    final when = next?.when;
    final title = next == null
        ? l10n.hostProgramMessagesNone
        : when == null
        ? l10n.hostProgramMessagesNextUndated(name: next.name)
        : l10n.hostProgramMessagesNext(
            name: next.name,
            date: '${when.day} ${AppTimeFormatters.longMonth(when)}',
          );
    final planned = messages.plannedCount == 0
        ? null
        : l10n.hostProgramMessagesPlanned(count: messages.plannedCount);
    return CatchSection(
      key: const ValueKey<String>('host-programme-messages-tile'),
      title: l10n.hostProgramMessagesTitle,
      note: messages.plannedCount == 0 ? null : l10n.hostProgramMessagesMove,
      children: [
        if (onSeeAll != null)
          CatchLinkRow(title: title, support: planned, onTap: onSeeAll)
        else
          CatchFactRow(label: title, value: planned),
      ],
    );
  }
}

/// The program's spotlight in the color its planner picked: its dates and
/// kind, how soon it is, and who is coming in one line. Its name is in the bar
/// above, and a number that is still zero is left out.
class HostProgramSpotlightHeader extends StatelessWidget {
  const HostProgramSpotlightHeader({
    super.key,
    required this.state,
    this.daysToGo,
  });

  final HostProgramState state;

  /// Days until the program starts; null or past shows its dates alone.
  final int? daysToGo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final program = state.program!;
    final dates = hostProgramDates(l10n, program);
    final kind = hostProgramKind(l10n, program.kind);
    final soon = switch (daysToGo) {
      final days? when days >= 0 => l10n.hostProgramDaysToGo(count: days),
      _ => null,
    };
    final guests = state.count('guests');
    final households = state.count('households');
    final flying = state.count('inboundLegs');
    final who = [
      if (guests > 0) l10n.hostProgramGuestCount(count: guests),
      if (households > 0) l10n.hostProgramHouseholdCount(count: households),
      if (flying > 0) l10n.hostEventsProgramFlying(count: flying),
    ].join(' · ');
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: programBrandSurface(program.branding.color),
      child: CatchStack(
        children: [
          CatchText(
            soon == null ? kind : '$dates · $kind',
            variant: CatchTextVariant.labelKicker,
          ),
          CatchText(soon ?? dates, variant: CatchTextVariant.displayLg),
          if (who.isNotEmpty)
            CatchText(who, variant: CatchTextVariant.bodySmall),
        ],
      ),
    );
  }
}

String hostProgramScheduleIssueTitle(
  AppLocalizations l10n,
  ProgramScheduleIssue issue,
) => switch (issue) {
  ProgramScheduleOverlap(:final first, :final second) =>
    l10n.hostProgramScheduleOverlap(first: first.name, second: second.name),
  ProgramScheduleTight(:final first, :final second) =>
    l10n.hostProgramScheduleTight(first: first.name, second: second.name),
  ProgramScheduleOutside(:final function) => l10n.hostProgramScheduleOutside(
    name: function.name,
  ),
};

String hostProgramScheduleIssueNote(
  AppLocalizations l10n,
  ProgramScheduleIssue issue,
  OrganizerProgramSettings program,
) => switch (issue) {
  ProgramScheduleOverlap(:final overlap) => l10n.hostProgramScheduleOverlapNote(
    length: durationText(l10n, overlap.inMinutes),
  ),
  ProgramScheduleTight(:final first, :final second, :final gap) =>
    gap.inMinutes == 0
        ? l10n.hostProgramScheduleNoTimeNote(
            from: first.venueName,
            to: second.venueName,
          )
        : l10n.hostProgramScheduleTightNote(
            length: durationText(l10n, gap.inMinutes),
            from: first.venueName,
            to: second.venueName,
          ),
  ProgramScheduleOutside() => l10n.hostProgramScheduleOutsideNote(
    dates: hostProgramDates(l10n, program),
  ),
};

/// "12 to 14 December", or one day.
String hostProgramDates(
  AppLocalizations l10n,
  OrganizerProgramSettings program,
) {
  final start = program.startsAt;
  final end = program.endsAt;
  final last = '${end.day} ${AppTimeFormatters.longMonth(end)}';
  if (start.year == end.year &&
      start.month == end.month &&
      start.day == end.day) {
    return last;
  }
  final first = start.month == end.month
      ? '${start.day}'
      : '${start.day} ${AppTimeFormatters.longMonth(start)}';
  return l10n.hostProgramDates(from: first, to: last);
}

String hostProgramKind(AppLocalizations l10n, ProgramKind kind) =>
    switch (kind) {
      ProgramKind.wedding => l10n.hostProgramKindWedding,
      ProgramKind.corporate => l10n.hostProgramKindCorporate,
      ProgramKind.social => l10n.hostProgramKindSocial,
      ProgramKind.other => l10n.hostProgramKindOther,
    };
