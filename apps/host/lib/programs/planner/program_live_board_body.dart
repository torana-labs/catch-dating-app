import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_host_app/programs/staff/staff_alerts_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_programmes/parts/staff_function_row.dart';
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
  });

  final HostProgramStatus status;
  final ProgramLiveBoard? board;
  final VoidCallback onRetry;
  final void Function(ProgramLiveAlert, ProgramAlertAction) onAction;
  final VoidCallback onAllAlerts;
  final String? busyAlertId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loaded = board;
    if (status != HostProgramStatus.ready || loaded == null) {
      return HostProgramStateBody(status: status, onRetry: onRetry);
    }
    final now = loaded.now;
    final open = loaded.open;
    // The page is drawn in the program's colour.
    final format =
        CatchRootScope.maybeOf(context)?.format ?? CatchFormat.nightsOut;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        if (now == null)
          CatchSection(empty: l10n.hostProgramLiveNothingOn, children: const [])
        else
          HostProgramLiveSurface(function: now, at: loaded.generatedAt),
        CatchSection(
          title: l10n.hostProgramLiveTravel,
          children: [
            CatchIndexRow(
              title: l10n.hostProgramLiveLanding,
              icon: CatchIcons.arrivals,
              end: CatchRowEnd.value('${loaded.expected}'),
              onTap: null,
            ),
            CatchIndexRow(
              title: l10n.hostProgramLiveAtCurb,
              icon: CatchIcons.taxi,
              end: CatchRowEnd.value(
                '${loaded.atCurb}',
                detail: loaded.atCurb > 0 ? l10n.hostProgramLiveBusy : null,
                detailTone: CatchIndexRowTone.warning,
              ),
              onTap: null,
            ),
            CatchIndexRow(
              title: l10n.hostProgramLiveDisrupted,
              icon: CatchIcons.safetyAlert,
              end: CatchRowEnd.value(
                '${loaded.disrupted}',
                detail: loaded.disrupted > 0
                    ? l10n.hostProgramLiveCheck
                    : l10n.hostProgramLiveOk,
                detailTone: loaded.disrupted > 0
                    ? CatchIndexRowTone.danger
                    : CatchIndexRowTone.success,
              ),
              onTap: null,
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramLiveTonight,
          timeline: true,
          dividers: CatchSectionPlacement.none,
          empty: l10n.hostProgramLiveTonightEmpty,
          children: [
            for (final function in loaded.tonight)
              CatchIndexRow(
                key: ValueKey<String>(
                  'host-programme-live-${function.functionId}',
                ),
                title: function.name,
                subtitle: function.venueName,
                time: staffClock(function.startsAt),
                density: CatchIndexRowSize.compact,
                // A muted dot once done, the program colour for the one
                // on now, a ring for what is still to come.
                leading: switch (function.phase) {
                  ProgramLivePhase.done => const CatchMarker(
                    tone: CatchMarkerTone.muted,
                  ),
                  ProgramLivePhase.now => CatchMarker(
                    tone: CatchMarkerTone.format,
                    format: format,
                    live: true,
                  ),
                  ProgramLivePhase.next || ProgramLivePhase.later =>
                    const CatchMarker(variant: CatchMarkerVariant.ring),
                },
                emphasis: function.phase == ProgramLivePhase.done
                    ? CatchIndexRowEmphasis.done
                    : CatchIndexRowEmphasis.regular,
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramLiveNeedsYou,
          note: l10n.hostProgramLiveOpenCount(count: open.length),
          empty: l10n.hostStaffAlertsEmpty,
          children: [
            for (final alert in open.take(hostProgramLiveAlertLimit))
              StaffLiveAlertRow(
                key: ValueKey<String>('host-programme-alert-${alert.alertId}'),
                alert: alert,
                busy: busyAlertId == alert.alertId,
                onAction: (action) => onAction(alert, action),
              ),
          ],
        ),
        CatchButton(
          key: const ValueKey<String>('host-programme-live-all-alerts'),
          label: l10n.hostProgramLiveAllAlerts,
          variant: CatchButtonVariant.quiet,
          fullWidth: true,
          onPressed: onAllAlerts,
        ),
      ],
    );
  }
}

/// The function on now: when, its name, the door meter and three counts.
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
          CatchStack(
            direction: CatchStackDirection.row,
            justify: CatchStackJustify.between,
            gap: CatchStackGap.g8,
            children: [
              Flexible(
                child: CatchText(
                  live
                      ? l10n.hostProgramLiveNow(
                          time: AppTimeFormatters.time(at),
                        )
                      : l10n.hostProgramLiveNext(
                          time: AppTimeFormatters.time(function.startsAt),
                        ),
                  variant: CatchTextVariant.labelKicker,
                  maxLines: 1,
                ),
              ),
              if (live)
                CatchBadge(
                  label: l10n.hostProgramLiveBadge,
                  format: format,
                  dot: true,
                ),
            ],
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
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              CatchMetricTile.stat(
                label: l10n.hostProgramLiveInHall,
                value: '$inHall',
                mode: CatchMetricTileMode.tinted,
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramLiveExpected,
                value: '$expected',
                mode: CatchMetricTileMode.tinted,
              ),
              CatchMetricTile.stat(
                label: l10n.hostProgramLiveToCome,
                value: '${(expected - inHall).clamp(0, expected)}',
                mode: CatchMetricTileMode.tinted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
