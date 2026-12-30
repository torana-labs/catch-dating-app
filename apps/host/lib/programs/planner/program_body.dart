import 'package:catch_host_app/programs/planner/parts/program_function_row.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_schedule_issues.dart';
import 'package:catch_programmes/parts/program_brand_format.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The program's Schedule view in board order: the spotlight with its
/// four numbers, the households still to reply, a section per day of
/// function rows and Add a function.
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
    this.messagesError,
    this.onRetryMessages,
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

  /// Why the planned messages could not be read, and reading them again.
  final Object? messagesError;
  final VoidCallback? onRetryMessages;
  final VoidCallback? onMessages;

  /// Opens the live board; shown once the program has started.
  final VoidCallback? onLiveBoard;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final program = state.program;
    if (state.status != HostProgramStatus.ready || program == null) {
      return HostProgramStateBody(
        status: state.status,
        title: l10n.loadFailedTheSchedule,
        error: state.error,
        onRetry: onRetry,
      );
    }
    final waiting = state.guests == null ? 0 : state.waitingHouseholds;
    final days = state.days;
    final archived = program.status == ProgramStatus.archived;
    final issues = CatchFilled.of(
      programScheduleIssues(program, state.functions),
    );
    final add = archived ? null : onAddFunction;
    final starter = archived ? null : onStarterSchedule;
    const addKey = ValueKey<String>('host-programme-add-function');
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        HostProgramSpotlightHeader(state: state, daysToGo: daysToGo),
        if (waiting > 0)
          CatchSection(
            children: [
              CatchIndexRow(
                key: const ValueKey<String>('host-programme-waiting'),
                marker: CatchIndexRowTone.warning,
                title: l10n.hostProgramWaitingTitle(count: waiting),
                subtitle: l10n.hostProgramWaitingBody,
                end: const CatchRowEnd.opens(),
                onTap: onWaiting,
              ),
            ],
          ),
        // The schedule still shows without the replies, and says so.
        if (state.guests == null && state.error != null)
          CatchSection.failed(
            key: const ValueKey<String>('host-programme-guests-failed'),
            message: l10n.loadFailedTheGuestList,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetry,
          ),
        if (issues != null && !archived)
          CatchSection(
            key: const ValueKey<String>('host-programme-schedule-issues'),
            title: l10n.hostProgramScheduleCheck,
            children: [
              for (final issue in issues)
                CatchIndexRow(
                  marker: CatchIndexRowTone.warning,
                  title: hostProgramScheduleIssueTitle(l10n, issue),
                  subtitle: hostProgramScheduleIssueNote(l10n, issue, program),
                  end: const CatchRowEnd.opens(),
                  onTap: () => onOpenFunction(issue.opens),
                ),
            ],
          ),
        if (days.isEmpty)
          if (starter != null && add != null)
            CatchSection(
              title: l10n.emptyScheduleTitle,
              whenEmpty: CatchEmptyReason.waysToStart(
                title: l10n.emptyScheduleTitle,
                message: l10n.emptyScheduleTitle,
                waysTitle: l10n.emptyScheduleTitle,
                first: CatchEmptyWay(
                  key: const ValueKey<String>('host-programme-starter'),
                  icon: CatchIcons.checklist,
                  title: l10n.hostProgramStarterTitle,
                  message: l10n.emptyScheduleWayStartWithAWeddingScheduleBody,
                  onTap: starter,
                ),
                second: CatchEmptyWay(
                  key: addKey,
                  icon: CatchIcons.add,
                  title: l10n.hostProgramAddFunction,
                  message: l10n.emptyScheduleWayAddAFunctionBody,
                  onTap: add,
                ),
              ),
              children: const [],
            )
          else
            CatchSection(
              whenEmpty: add == null
                  ? CatchEmptyReason.fillsItself(title: l10n.emptyScheduleTitle)
                  : CatchEmptyReason.firstUse(
                      title: l10n.emptyScheduleTitle,
                      action: CatchEmptyAction(
                        key: addKey,
                        label: l10n.emptyAttendanceByFunctionAction,
                        onPressed: add,
                      ),
                    ),
              children: const [],
            ),
        for (final (day, functions) in days)
          if (CatchFilled.of(functions) case final functions?)
            CatchSection(
              key: ValueKey<String>(
                'host-programme-day-${day.toIso8601String()}',
              ),
              title: AppTimeFormatters.weekdayDayMonth(day),
              children: [
                for (final function in functions)
                  ProgramFunctionRow(
                    key: ValueKey<String>(
                      'host-programme-function-${function.functionId}',
                    ),
                    function: function,
                    replies: state.guests == null
                        ? null
                        : state.replies(function),
                    onTap: () => onOpenFunction(function),
                  ),
              ],
            ),
        if (days.isNotEmpty)
          CatchButton(
            key: addKey,
            label: l10n.hostProgramAddFunction,
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.add),
            fullWidth: true,
            onPressed: add,
          ),
        if (messages case final planned?)
          HostProgramMessagesTile(messages: planned, onSeeAll: onMessages)
        else if (messagesError != null)
          CatchSection.failed(
            key: const ValueKey<String>('host-programme-messages-failed'),
            title: l10n.hostProgramMessagesTitle,
            message: l10n.loadFailedPlannedMessages,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetryMessages,
          ),
        if (onLiveBoard != null)
          CatchButton(
            key: const ValueKey<String>('host-programme-live-board'),
            label: l10n.hostProgramLiveOpen,
            variant: CatchButtonVariant.quiet,
            leading: CatchIcon(CatchIcons.live),
            fullWidth: true,
            onPressed: onLiveBoard,
          ),
      ],
    );
  }
}

/// The Planned messages tile: the next message, how many are planned and
/// that they move with their function.
class HostProgramMessagesTile extends StatelessWidget {
  const HostProgramMessagesTile({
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
    if (messages.messages.isEmpty) {
      return CatchSection(
        key: const ValueKey<String>('host-programme-messages-tile'),
        title: l10n.hostProgramMessagesTitle,
        action: onSeeAll == null
            ? null
            : CatchSectionAction.opens(
                label: l10n.hostProgramSeeAll,
                onPressed: onSeeAll!,
              ),
        whenEmpty: CatchEmptyReason.fillsItself(
          title: l10n.hostProgramMessagesNone,
        ),
        children: const [],
      );
    }
    return CatchSurface(
      key: const ValueKey<String>('host-programme-messages-tile'),
      child: CatchSection(
        title: l10n.hostProgramMessagesTitle,
        action: onSeeAll == null
            ? null
            : CatchSectionAction.opens(
                label: l10n.hostProgramSeeAll,
                onPressed: onSeeAll!,
              ),
        children: [
          CatchIndexRow(
            title: next == null
                ? l10n.hostProgramMessagesNone
                : when == null
                ? l10n.hostProgramMessagesNextUndated(name: next.name)
                : l10n.hostProgramMessagesNext(
                    name: next.name,
                    date: '${when.day} ${AppTimeFormatters.longMonth(when)}',
                  ),
            subtitle: l10n.hostProgramMessagesPlanned(
              count: messages.plannedCount,
            ),
            meta: l10n.hostProgramMessagesMove,
            onTap: onSeeAll,
            end: onSeeAll != null
                ? const CatchRowEnd.opens()
                : const CatchRowEnd.none(),
          ),
        ],
      ),
    );
  }
}

/// The program's spotlight in the colour its planner picked: its dates and
/// kind, its name, how soon it is and four numbers
/// (guests, households, flying in, staff).
class HostProgramSpotlightHeader extends StatelessWidget {
  const HostProgramSpotlightHeader({
    super.key,
    required this.state,
    this.daysToGo,
  });

  final HostProgramState state;

  /// Days until the program starts; null or past shows nothing.
  final int? daysToGo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final program = state.program!;
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: programBrandSurface(program.branding.color),
      child: CatchStack(
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            justify: CatchStackJustify.between,
            gap: CatchStackGap.g8,
            children: [
              Flexible(
                child: CatchText(
                  hostProgramDates(l10n, program),
                  variant: CatchTextVariant.labelKicker,
                  maxLines: 1,
                ),
              ),
              CatchBadge(label: hostProgramKind(l10n, program.kind)),
            ],
          ),
          CatchText(program.title, variant: CatchTextVariant.displayLg),
          if (daysToGo case final days? when days >= 0)
            CatchText(
              l10n.hostProgramDaysToGo(count: days),
              variant: CatchTextVariant.bodySmall,
            ),
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            minShare: 96,
            children: [
              CatchMetricTile.stat(
                label: l10n.hostProgramStatGuests,
                value: '${state.count('guests')}',
                mode: CatchMetricTileMode.tinted,
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramStatHouseholds,
                value: '${state.count('households')}',
                mode: CatchMetricTileMode.tinted,
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramStatFlying,
                value: '${state.count('inboundLegs')}',
                mode: CatchMetricTileMode.tinted,
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramStatStaff,
                value: '${state.count('activeStaff')}',
                mode: CatchMetricTileMode.tinted,
              ),
            ],
          ),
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
    minutes: overlap.inMinutes,
  ),
  ProgramScheduleTight(:final first, :final second, :final gap) =>
    l10n.hostProgramScheduleTightNote(
      minutes: gap.inMinutes,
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
