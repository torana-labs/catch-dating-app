import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/staff/staff_alerts_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// How many open alerts the board shows before All alerts.
const hostProgramLiveAlertLimit = 4;

/// The live board (RbProgLiveBoard): the function on now with its door
/// count, travel at a glance, tonight's schedule and the alerts that need
/// someone.
class HostProgramLiveBoardBody extends StatelessWidget {
  const HostProgramLiveBoardBody({
    super.key,
    required this.status,
    required this.board,
    required this.onRetry,
    required this.onAction,
    required this.onAllAlerts,
    this.busyAlertId,
    this.failedAlertId,
  });

  final HostProgramStatus status;
  final ProgramLiveBoard? board;
  final VoidCallback onRetry;
  final void Function(ProgramLiveAlert, ProgramAlertAction) onAction;
  final VoidCallback onAllAlerts;
  final String? busyAlertId;

  /// The alert whose answer did not go through, while it is still open.
  final String? failedAlertId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loaded = board;
    Iterable<ProgramLiveFunction> coming(ProgramLiveBoard board) => board
        .tonight
        .where((function) => function.phase != ProgramLivePhase.done);
    // The page is drawn in the program's colour.
    final format =
        CatchRootScope.maybeOf(context)?.format ?? CatchFormat.nightsOut;
    return CatchDataBody<ProgramLiveBoard>(
      data: switch (status) {
        HostProgramStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostProgramPageErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: onRetry,
          ),
        ),
        HostProgramStatus.ready when loaded != null => CatchData.ready(loaded),
        _ => const CatchData.loading(),
      },
      sample: hostProgramLiveBoardSample,
      sectionsBuilder: (board) => [
        if (board.now case final now?)
          HostProgramLiveSurface(function: now, at: board.generatedAt)
        else
          CatchSection(
            empty: board.tonight.isEmpty
                ? l10n.hostProgramLiveNothingOn
                : l10n.hostProgramLiveAllOver,
            children: const [],
          ),
        // What waits for an answer comes before what is only to read.
        CatchSection(
          title: l10n.hostProgramLiveNeedsYou,
          action: CatchSectionAction.opens(
            label: l10n.hostProgramLiveAllAlerts,
            onPressed: onAllAlerts,
          ),
          note: board.open.length > hostProgramLiveAlertLimit
              ? l10n.hostProgramLiveOpenCount(count: board.open.length)
              : null,
          empty: l10n.hostStaffAlertsEmpty,
          children: [
            for (final alert in board.open.take(hostProgramLiveAlertLimit)) ...[
              if (alert.alertId == failedAlertId)
                CatchNotice.inline(
                  key: const ValueKey<String>('host-programme-alert-failure'),
                  tone: CatchNoticeTone.danger,
                  body: l10n.hostStaffAlertsActionFailed,
                ),
              StaffLiveAlertRow(
                key: ValueKey<String>('host-programme-alert-${alert.alertId}'),
                alert: alert,
                busy: busyAlertId == alert.alertId,
                onAction: (action) => onAction(alert, action),
              ),
            ],
          ],
        ),
      ],
      // Beside it on a wide screen, under it on a phone.
      asideBuilder: (board) => [
        CatchSection(
          title: l10n.hostProgramLiveTravel,
          children: [
            for (final (title, icon, count, word) in [
              (
                l10n.hostProgramLiveLanding,
                CatchIcons.arrivals,
                board.expected,
                null,
              ),
              (
                l10n.hostProgramLiveAtCurb,
                CatchIcons.taxi,
                board.atCurb,
                l10n.hostProgramLiveBusy,
              ),
              (
                l10n.hostProgramLiveDisrupted,
                CatchIcons.safetyAlert,
                board.disrupted,
                l10n.hostProgramLiveCheck,
              ),
            ])
              CatchIndexRow(
                title: title,
                icon: icon,
                subtitle: count > 0 ? word : null,
                end: CatchRowEnd.value('$count'),
                onTap: null,
              ),
          ],
        ),
        if (board.tonight.isEmpty || coming(board).isNotEmpty)
          CatchSection(
            title: l10n.hostProgramLiveTonight,
            timeline: true,
            dividers: CatchSectionPlacement.none,
            empty: l10n.hostProgramLiveTonightEmpty,
            children: [
              // What is over is no longer the host's to run.
              for (final function in coming(board))
                CatchIndexRow(
                  key: ValueKey<String>(
                    'host-programme-live-${function.functionId}',
                  ),
                  title: function.name,
                  subtitle: function.venueName,
                  time: AppTimeFormatters.time(function.startsAt),
                  density: CatchIndexRowSize.compact,
                  // The program colour for the one on now, a ring for what
                  // is still to come.
                  leading: function.phase == ProgramLivePhase.now
                      ? CatchMarker(
                          tone: CatchMarkerTone.format,
                          format: format,
                          live: true,
                        )
                      : const CatchMarker(variant: CatchMarkerVariant.ring),
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
            ],
          ),
      ],
    );
  }
}

/// The function on now, or the next one: when, its name, and how many of the
/// guests expected are in. The bar above says it is live.
class HostProgramLiveSurface extends StatelessWidget {
  const HostProgramLiveSurface({
    super.key,
    required this.function,
    required this.at,
  });

  final ProgramLiveFunction function;
  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final expected = function.expectedCount ?? 0;
    final inHall = function.checkedInCount ?? 0;
    final live = function.phase == ProgramLivePhase.now;
    final format =
        CatchRootScope.maybeOf(context)?.format ?? CatchFormat.nightsOut;
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: CatchSurfaceColor.values.byName(format.name),
      child: CatchStack(
        children: [
          CatchText(
            live
                ? l10n.hostProgramLiveNow(time: AppTimeFormatters.time(at))
                : l10n.hostProgramLiveNext(
                    time: AppTimeFormatters.time(function.startsAt),
                  ),
            variant: CatchTextVariant.labelKicker,
          ),
          CatchText(function.name, variant: CatchTextVariant.displayLg),
          CatchMeter(
            value: inHall,
            max: expected == 0 ? 1 : expected,
            label: l10n.hostProgramLiveCheckedIn(
              count: inHall,
              total: expected,
            ),
            showLabel: true,
          ),
          if (expected > inHall)
            CatchText(
              l10n.hostProgramLiveToCome(count: expected - inHall),
              variant: CatchTextVariant.bodySmall,
            ),
        ],
      ),
    );
  }
}

/// The shape of the board while it loads, never shown as text.
final hostProgramLiveBoardSample = ProgramLiveBoard(
  programId: '',
  generatedAt: DateTime(2026),
  now: _sampleFunctions.first,
  tonight: _sampleFunctions,
  expected: 0,
  atCurb: 0,
  disrupted: 0,
  alerts: [
    for (var index = 0; index < 2; index++)
      ProgramLiveAlert(
        alertId: 'loading-$index',
        source: ProgramAlertSource.values.first,
        severity: ProgramAlertSeverity.values.first,
        title: CatchSkeleton.sampleDescriptionText,
        subjectId: null,
        createdAt: DateTime(2026),
        state: ProgramAlertState.open,
        assignedToMe: false,
        assigneeName: null,
        revision: 0,
      ),
  ],
  truncated: false,
);

final _sampleFunctions = [
  for (var index = 0; index < 3; index++)
    ProgramLiveFunction(
      functionId: 'loading-$index',
      name: CatchSkeleton.sampleMetadataText,
      venueName: CatchSkeleton.sampleLocationText,
      startsAt: DateTime(2026, 1, 1, 12 + index),
      endsAt: DateTime(2026, 1, 1, 14 + index),
      expectedCount: 200,
      checkedInCount: 100,
      phase: ProgramLivePhase.later,
    ),
];
