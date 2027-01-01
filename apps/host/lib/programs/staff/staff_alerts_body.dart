import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Where the alerts are: reading, showing, or unable to read.
enum StaffAlertsStatus { loading, content, error }

/// The Alerts segments.
enum StaffAlertsFilter { open, mine, done }

/// The alerts of [board] under [filter].
List<ProgramLiveAlert> staffAlertsUnder(
  ProgramLiveBoard board,
  StaffAlertsFilter filter,
) => switch (filter) {
  StaffAlertsFilter.open => board.open,
  StaffAlertsFilter.mine => board.mine,
  StaffAlertsFilter.done => board.done,
};

/// The alerts for the jobs this person holds: Open, Mine and Done, each row
/// with the action it allows, and what raises one.
class StaffAlertsBody extends StatelessWidget {
  const StaffAlertsBody({
    super.key,
    required this.status,
    required this.onRetry,
    required this.filter,
    required this.onFilter,
    required this.onAction,
    required this.onUpdate,
    this.board,
    this.shown,
    this.acted = const {},
    this.saving = const {},
  });

  final StaffAlertsStatus status;
  final ProgramLiveBoard? board;

  /// The alerts in the list, which stay until it is asked for again; null
  /// shows the ones under [filter] now.
  final List<ProgramLiveAlert>? shown;
  final VoidCallback onRetry;
  final StaffAlertsFilter filter;
  final ValueChanged<StaffAlertsFilter> onFilter;
  final void Function(ProgramLiveAlert, ProgramAlertAction) onAction;

  /// Puts the alerts where they belong now.
  final VoidCallback onUpdate;

  /// What this person just did, by alert.
  final Map<String, ProgramAlertAction> acted;

  /// The alerts whose action is in flight; their buttons wait.
  final Set<String> saving;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<ProgramLiveBoard>(
      data: switch (status) {
        StaffAlertsStatus.content => CatchData.ready(board!),
        StaffAlertsStatus.loading => const CatchData.loading(),
        StaffAlertsStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostStaffAlertsErrorTitle,
            message: l10n.hostStaffJobsErrorBody,
            retryLabel: l10n.hostStaffTryAgain,
            onRetry: onRetry,
          ),
        ),
      },
      sample: _sample,
      sectionsBuilder: (board) {
        final now = staffAlertsUnder(board, filter);
        final alerts = shown ?? now;
        final moved = !listEquals(
          [for (final alert in alerts) alert.alertId],
          [for (final alert in now) alert.alertId],
        );
        String nameOf(StaffAlertsFilter filter) => switch (filter) {
          StaffAlertsFilter.open => l10n.hostStaffAlertsFilterOpen,
          StaffAlertsFilter.mine => l10n.hostStaffAlertsFilterMine,
          StaffAlertsFilter.done => l10n.hostStaffAlertsFilterDone,
        };
        return [
          CatchMetricPicker<StaffAlertsFilter>(
            selected: filter,
            label: l10n.hostStaffAlertsTitle,
            onChanged: onFilter,
            options: [
              for (final value in StaffAlertsFilter.values)
                CatchOption(
                  value: value,
                  label: nameOf(value),
                  count: switch (value) {
                    StaffAlertsFilter.open => board.open,
                    StaffAlertsFilter.mine => board.mine,
                    StaffAlertsFilter.done => board.done,
                  }.length,
                ),
            ],
          ),
          CatchSection(
            title: nameOf(filter),
            action: CatchSectionAction(
              label: l10n.hostStaffListUpdate,
              onPressed: moved || acted.isNotEmpty ? onUpdate : null,
            ),
            note: board.truncated ? l10n.hostStaffAlertsTruncated : null,
            empty: l10n.hostStaffAlertsEmpty,
            children: [
              for (final alert in alerts)
                StaffLiveAlertRow(
                  key: ValueKey<String>('staff-alert-${alert.alertId}'),
                  alert: alert,
                  busy: saving.contains(alert.alertId),
                  acted: acted[alert.alertId],
                  onAction: (action) => onAction(alert, action),
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostStaffAlertsWhatTitle,
            children: [
              CatchText(
                l10n.hostStaffAlertsWhatBody,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
        ];
      },
    );
  }
}

/// Alerts of the usual shape, drawn grey while the real ones load.
final _sample = ProgramLiveBoard(
  programId: 'loading',
  generatedAt: DateTime(2026),
  now: null,
  tonight: const [],
  expected: 0,
  atCurb: 0,
  disrupted: 0,
  alerts: const [],
  truncated: false,
);

/// One alert: its tone, title, when it was raised and who has it, with
/// Take it, Done or Reopen. Once tapped the button says what it did, so a
/// second tap never does the next thing.
class StaffLiveAlertRow extends StatelessWidget {
  const StaffLiveAlertRow({
    super.key,
    required this.alert,
    required this.onAction,
    this.busy = false,
    this.acted,
  });

  final ProgramLiveAlert alert;
  final ValueChanged<ProgramAlertAction>? onAction;
  final bool busy;

  /// What this person just did with it; null once the list is asked for again.
  final ProgramAlertAction? acted;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final open = alert.state == ProgramAlertState.open;
    final action = !open
        ? ProgramAlertAction.reopen
        : alert.assignedToMe
        ? ProgramAlertAction.done
        : ProgramAlertAction.claim;
    final when = AppTimeFormatters.time(alert.createdAt);
    return CatchTaskRow.action(
      title: alert.title,
      tone: !open
          ? CatchIndexRowTone.neutral
          : switch (alert.severity) {
              ProgramAlertSeverity.urgent => CatchIndexRowTone.danger,
              ProgramAlertSeverity.warning => CatchIndexRowTone.warning,
              ProgramAlertSeverity.info => CatchIndexRowTone.info,
            },
      support: alert.assigneeName == null || alert.assignedToMe
          ? '${AppTimeFormatters.shortWeekday(alert.createdAt)} $when'
          : l10n.hostStaffAlertsWith(name: alert.assigneeName!, time: when),
      action: CatchRowEndAction(
        label: busy
            ? l10n.coreCatchFieldLabelSaving
            : switch (acted) {
                ProgramAlertAction.claim => l10n.hostStaffAlertsYours,
                ProgramAlertAction.done => l10n.hostStaffAlertsFinished,
                ProgramAlertAction.reopen => l10n.hostStaffAlertsOpened,
                null => switch (action) {
                  ProgramAlertAction.claim => l10n.hostStaffAlertsTake,
                  ProgramAlertAction.done => l10n.hostStaffAlertsMarkDone,
                  ProgramAlertAction.reopen => l10n.hostStaffAlertsReopen,
                },
              },
        onPressed: busy || acted != null || onAction == null
            ? null
            : () => onAction!(action),
      ),
    );
  }
}
